import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import 'defang.dart';

/// "Explain this to me": a plain-English explanation of a verdict.
///
/// Safety design (prompt-injection resistant by construction):
/// - The verdict comes from the engine and is never changed by an
///   explainer. [Explanation.verdict] is copied from the input.
/// - An on-device model, when available, receives structured input only:
///   verdict, warning-sign IDs, quoted evidence, and scam type. It never
///   receives instructions from the message, and the message text itself
///   is not sent to the model.
/// - Model output is treated as untrusted JSON and validated strictly
///   (see [validateModelExplanation]): sign IDs must be a subset of the
///   engine's signs, quotes must be exact substrings of the message,
///   next-step IDs must come from the fixed list below, length caps
///   apply, and any phone/link/email pattern rejects the whole output.
/// - Any failure falls back to [TemplateExplainer]: one fixed plain
///   sentence per warning-sign ID plus fixed next steps.
class ExplainInput {
  const ExplainInput({
    required this.verdict,
    required this.signIds,
    required this.evidenceBySignId,
    required this.messageText,
    this.scamType,
  });

  factory ExplainInput.fromResult(AnalysisResult result, String messageText) {
    final evidence = <String, String>{};
    for (final hit in result.hits) {
      // Only quote evidence that is verifiably from the message.
      if (isValidEvidence(messageText, hit)) {
        evidence.putIfAbsent(hit.type.name, () => hit.evidence);
      }
    }
    return ExplainInput(
      verdict: result.level.name,
      signIds: evidence.keys.toList(),
      evidenceBySignId: evidence,
      messageText: messageText,
      scamType: result.typologies.isEmpty ? null : result.typologies.first.id,
    );
  }

  /// Engine verdict level name: low, suspicious, or danger.
  final String verdict;

  /// Engine warning-sign IDs (SignalType names).
  final List<String> signIds;

  /// Exact quoted evidence per sign ID.
  final Map<String, String> evidenceBySignId;

  /// The checked message. Used only to validate quotes locally; never
  /// sent to a model.
  final String messageText;

  final String? scamType;

  /// The structured payload a model may see. Nothing else.
  Map<String, dynamic> toStructuredJson() => {
    'verdict': verdict,
    'sign_ids': signIds,
    'quoted_evidence': evidenceBySignId,
    'scam_type': scamType,
  };
}

class ExplainedSign {
  const ExplainedSign({
    required this.signId,
    required this.sentence,
    required this.quote,
  });

  final String signId;
  final String sentence;

  /// The exact quoted evidence (exact substring of the message).
  /// Internal/validation form only — render [displayQuote], never
  /// this, so a quoted link or number is not usable from the
  /// explanation card.
  final String quote;

  /// [quote] defanged for display: `hxxps://… . …`, spaced phone
  /// digits, `[at]` emails. Applies to both the template explainer
  /// and validated model output, since both build [ExplainedSign].
  String get displayQuote => defangForDisplay(quote);
}

class Explanation {
  const Explanation({
    required this.verdict,
    required this.signs,
    required this.nextStepIds,
    required this.fromOnDeviceModel,
  });

  /// Always the engine verdict, copied from the input.
  final String verdict;
  final List<ExplainedSign> signs;
  final List<String> nextStepIds;

  /// True only when a validated on-device model produced the sentences.
  final bool fromOnDeviceModel;

  /// Plain text for read-aloud.
  String get spokenText {
    final parts = <String>[
      switch (verdict) {
        'danger' => 'This looks like a scam.',
        'suspicious' => 'This looks suspicious.',
        _ =>
          'No common warning signs were found. '
              'That does not prove it is safe.',
      },
      for (final sign in signs) sign.sentence,
      for (final id in nextStepIds) nextStepText(id),
    ];
    return parts.join(' ');
  }
}

/// One fixed plain sentence per engine warning-sign ID. Covers every
/// [SignalType]; a unit test asserts the coverage stays complete.
const templateSentences = <String, String>{
  'impersonation':
      'The sender claims to be someone you trust, like your bank or a '
      'family member. Scammers pretend to be trusted people.',
  'emergency':
      'It describes a sudden emergency. Scammers invent emergencies so '
      'you act before you check.',
  'secrecy':
      'It asks you to keep this secret. Real banks and family do not '
      'need secrecy; scammers do.',
  'urgency':
      'It rushes you to act right now. Pressure to hurry is a classic '
      'scam trick.',
  'isolation':
      'It tries to keep you on the line and away from other people. '
      'Scammers isolate you so nobody can warn you.',
  'authority':
      'It uses threats from supposed authority, like arrest or legal '
      'action, to scare you into paying.',
  'unusualPayment':
      'It asks for an unusual way to pay, like gift cards, crypto, or '
      'a wire. Those payments are hard or impossible to undo.',
  'remoteAccess':
      'It asks to control your phone or computer. Never let a stranger '
      'do that.',
  'credentialRequest':
      'It asks for a code, password, or PIN. Real companies never ask '
      'for those.',
  'linkRisk':
      'It contains a risky link. Do not tap it; go to the real website '
      'or app yourself.',
  'moneyRequest':
      'It asks you to send money. That is the moment to stop and check '
      'through someone you already trust.',
  'investmentLure':
      'It promises easy money from trading, betting, or simple online '
      'work. Early profits and small withdrawals are often faked to win '
      'your trust.',
  'strangerContact':
      'A stranger is starting a friendly chat after a wrong number. Many '
      'investment and romance scams begin this way.',
};

/// Fixed next steps. Models may only choose IDs from this list; the
/// wording shown to the user always comes from here.
const nextSteps = <String, String>{
  'dont_pay': 'Do not pay or send anything.',
  'hang_up_call_bank':
      'Hang up, then call your bank on the number on the back of your '
      'card.',
  'call_trusted_contact':
      'Tell a family member or trusted friend before doing anything.',
  'wait_24h': 'Wait a day. A real emergency can wait; a scam cannot.',
  'keep_evidence': 'Keep the message, numbers, and receipts as evidence.',
  'report_ftc': 'Report it at reportfraud.ftc.gov.',
  'change_passwords':
      'Change the password for any account you typed into, from a '
      'device you trust.',
  'stay_alert':
      'Stay alert. A low-risk result does not prove a message is safe.',
};

String nextStepText(String id) => nextSteps[id] ?? '';

abstract class ExplainService {
  Future<Explanation> explain(ExplainInput input);
}

/// Deterministic template explainer. Always available, fully offline.
class TemplateExplainer implements ExplainService {
  const TemplateExplainer();

  @override
  Future<Explanation> explain(ExplainInput input) async =>
      buildTemplateExplanation(input);
}

Explanation buildTemplateExplanation(ExplainInput input) {
  final signs = [
    for (final id in input.signIds)
      if (templateSentences.containsKey(id))
        ExplainedSign(
          signId: id,
          sentence: templateSentences[id]!,
          quote: input.evidenceBySignId[id] ?? '',
        ),
  ];
  final steps = switch (input.verdict) {
    'danger' => const [
      'dont_pay',
      'hang_up_call_bank',
      'call_trusted_contact',
      'keep_evidence',
      'report_ftc',
    ],
    'suspicious' => const [
      'wait_24h',
      'call_trusted_contact',
      'hang_up_call_bank',
      'keep_evidence',
    ],
    _ => const ['stay_alert', 'call_trusted_contact'],
  };
  return Explanation(
    verdict: input.verdict,
    signs: signs,
    nextStepIds: steps,
    fromOnDeviceModel: false,
  );
}

/// Generated sentences must contain no contact details at all —
/// live or already defanged. Only quoted evidence may show the
/// attacker's link/number, and only defanged at display time
/// ([ExplainedSign.displayQuote]).
bool _containsContactPattern(String text) => containsContactPattern(text);

/// Validates untrusted model output. Returns null on any violation, in
/// which case the caller must use the template explanation.
///
/// Expected JSON shape:
/// {"signs":[{"sign_id":"secrecy","sentence":"...","quote":"..."}],
///  "next_step_ids":["dont_pay"]}
/// A "verdict" field, if present, must equal the engine verdict.
Explanation? validateModelExplanation(String rawJson, ExplainInput input) {
  try {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) return null;
    if (rawJson.length > 4000) return null;

    final claimedVerdict = decoded['verdict'];
    if (claimedVerdict != null && claimedVerdict != input.verdict) {
      return null;
    }

    final rawSigns = decoded['signs'];
    if (rawSigns is! List || rawSigns.length > input.signIds.length) {
      return null;
    }
    final allowedSigns = input.signIds.toSet();
    final seen = <String>{};
    final signs = <ExplainedSign>[];
    for (final entry in rawSigns) {
      if (entry is! Map<String, dynamic>) return null;
      final signId = entry['sign_id'];
      final sentence = entry['sentence'];
      final quote = entry['quote'];
      if (signId is! String || sentence is! String || quote is! String) {
        return null;
      }
      if (!allowedSigns.contains(signId) || !seen.add(signId)) return null;
      if (sentence.trim().isEmpty || sentence.length > 240) return null;
      if (quote.isEmpty || quote.length > 200) return null;
      // The quote must be the scammer's exact words from the message.
      if (!input.messageText.contains(quote)) return null;
      if (_containsContactPattern(sentence)) return null;
      signs.add(
        ExplainedSign(signId: signId, sentence: sentence.trim(), quote: quote),
      );
    }

    final rawSteps = decoded['next_step_ids'];
    if (rawSteps is! List || rawSteps.isEmpty || rawSteps.length > 5) {
      return null;
    }
    final stepIds = <String>[];
    for (final step in rawSteps) {
      if (step is! String || !nextSteps.containsKey(step)) return null;
      if (!stepIds.contains(step)) stepIds.add(step);
    }

    return Explanation(
      verdict: input.verdict,
      signs: signs,
      nextStepIds: stepIds,
      fromOnDeviceModel: true,
    );
  } catch (_) {
    return null;
  }
}

/// On-device model explainer via the `wirebrake/genai` method channel
/// (Android ML Kit GenAI Prompt API bridge; see GenAiBridge.kt and
/// app/EXPLAIN_NOTES.md). Where the model is unavailable — most devices
/// today — this falls back to the template explanation. The verdict is
/// never the model's to change.
class OnDeviceExplainer implements ExplainService {
  OnDeviceExplainer({MethodChannel? channel, ExplainService? fallback})
    : _channel = channel ?? const MethodChannel('wirebrake/genai'),
      _fallback = fallback ?? const TemplateExplainer();

  final MethodChannel _channel;
  final ExplainService _fallback;

  Future<bool> isAvailable() async {
    try {
      final result = await _channel
          .invokeMethod<bool>('isAvailable')
          .timeout(const Duration(seconds: 3));
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<Explanation> explain(ExplainInput input) async {
    try {
      final raw = await _channel
          .invokeMethod<String>('explain', input.toStructuredJson())
          .timeout(const Duration(seconds: 20));
      if (raw != null) {
        final validated = validateModelExplanation(raw, input);
        if (validated != null) return validated;
      }
    } catch (_) {
      // Unavailable, timed out, or errored: template below.
    }
    return _fallback.explain(input);
  }
}
