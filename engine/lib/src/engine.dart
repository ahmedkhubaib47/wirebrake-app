import 'dart:math' as math;

import 'calibration.dart';
import 'extract.dart';
import 'ml_scorer.dart';
import 'models.dart';
import 'normalize.dart';
import 'signals.dart';
import 'typologies.dart';

/// The WireBrake on-device scam detection engine.
///
/// Scoring combines three layers, all computed locally:
///
/// 1. **Fixed warning-sign rules** ([SignalType]): each type's hits are
///    combined with diminishing returns and capped, then types are
///    combined with a noisy-or, so several different warning signs
///    matter far more than repetition of one.
/// 2. **Typology matchers**: the strongest typology confidence adds
///    evidence (`1 - (1 - signals) * (1 - 0.6 * typology)`).
/// 3. **Optional ML scorer** ([MlScorer]): blended as
///    `max(rules, ml)` (v0.4; see `results/v0.4_blend.md`). Either
///    layer alone can warn and neither can veto the other — a model
///    miss must not silence quoted warning signs, and quiet rules on
///    a short raw message must not suppress a strong ML score (the
///    v0.3 weighted blend did exactly that on real SMS corpora).
///    The max also never double-counts: two moderate layers that
///    agree stay moderate instead of inflating each other.
///
/// Traffic-light thresholds: **danger >= 0.65**, **suspicious >= 0.35**.
/// They were chosen so that one or two weak cues (a family member asking
/// for money, an urgent but ordinary message) stay low/suspicious, while
/// the classic scam combination — impersonation + secrecy/urgency + an
/// unusual payment or credential request — lands in danger. See the
/// package README for the tuning rationale and limitations.
///
/// Amount-aware escalation: when a large amount is in play and the text
/// contains a money or unusual-payment signal, the score gets a boost
/// (+0.05 at $1,000+, +0.10 at $10,000+) and the level is raised to at
/// least suspicious. Bigger money movement gets a stronger brake. The
/// amount is the one passed to [analyze] when given, otherwise the
/// amount extracted from the text itself (see [PaymentExtraction]).
///
/// Calibration (v0.3): when a [CalibrationMap] is supplied, the raw
/// combined score is mapped through it and the result is
/// [AnalysisResult.score] — an estimated P(scam) — with the raw score
/// kept in [AnalysisResult.rawScore]. The traffic-light thresholds
/// then apply to the calibrated score, so "suspicious" means an
/// estimated probability in [0.35, 0.65), and the brake's expected
/// loss consumes a probability rather than a ranking score. Without a
/// map, behavior is exactly the pre-v0.3 raw-score engine. The amount
/// boost is part of the raw score before calibration (the map is
/// monotone, so bigger money still never lowers the score).
///
/// "Can't tell": when the final score sits in the calibration middle
/// band ([CalibrationMap.middleBandLo]..[CalibrationMap.middleBandHi],
/// shipped as [0.35, 0.65); the same band on the raw score when no map
/// is loaded) **and** no warning-sign rule fired, the engine admits
/// uncertainty instead of implying a verdict: [AnalysisResult.cantTell]
/// is true, the level stays suspicious, the headline is "We can't
/// tell", and the next step routes to checking through a number the
/// user already trusts. Middle-band scores *with* quoted evidence keep
/// the ordinary suspicious verdict — there, the evidence is the point.
///
/// Obfuscation: the rule and typology layers match against normalized
/// and leet copies of the text (homoglyphs, zero-width characters,
/// spaced-out and leetspeak keywords folded away), with evidence always
/// quoted from the original. The ML scorer deliberately keeps scoring
/// the original text, so its calibration against the evaluation
/// benchmark is unchanged by the de-obfuscation layer.
///
/// The engine is prompt-injection-proof by construction: the taxonomy,
/// patterns, and weights are fixed in code, and the input text is only
/// ever pattern-matched. Text telling a checker to mark it safe is
/// scored as a manipulation cue and can only raise the score.
class ScamEngine {
  ScamEngine({MlScorer? mlScorer, CalibrationMap? calibration})
      : _mlScorer = mlScorer,
        _calibration = calibration;

  final MlScorer? _mlScorer;
  final CalibrationMap? _calibration;

  /// The calibration map in use, or null for raw-score operation.
  CalibrationMap? get calibration => _calibration;

  /// Score at or above which the level is [RiskLevel.danger].
  static const double dangerThreshold = 0.65;

  /// Score at or above which the level is [RiskLevel.suspicious].
  static const double suspiciousThreshold = 0.35;

  /// Per-type contribution cap in the noisy-or combination.
  static const double _typeCap = 0.40;

  /// Longest input analyzed, in UTF-16 code units. Longer text is cut
  /// to this length before scoring so a huge paste or share cannot
  /// freeze the device; real scam messages and transcripts are far
  /// shorter. Matches the backend's MAX_TEXT_LEN.
  static const int maxInputChars = 20000;

  /// [text] cut to [maxInputChars] without splitting a surrogate pair.
  /// Evidence offsets stay valid for the original text, because the
  /// kept part is a prefix of it.
  static String clampInput(String text) {
    if (text.length <= maxInputChars) return text;
    var end = maxInputChars;
    final last = text.codeUnitAt(end - 1);
    if (last >= 0xD800 && last <= 0xDBFF) end--; // high surrogate
    return text.substring(0, end);
  }

  /// Combines the rules/typology score with the ML probability:
  /// `max(rules, ml)`. Public so tests and the evaluation harness
  /// can pin the exact shipped blend (v0.4, `results/v0.4_blend.md`).
  static double blendScore(double rules, double ml) => math.max(rules, ml);

  /// Analyzes [text] (a message, or a conversation transcript) and
  /// returns the verdict. [amountUsd], when known, is the amount of
  /// money about to move and enables amount-aware escalation; when it
  /// is null, an amount extracted from the text is used instead.
  AnalysisResult analyze(String text, {double? amountUsd}) {
    text = clampInput(text);
    final hits = detectSignals(text);
    final typologies = matchTypologies(text);
    final extraction = extractPayment(text);
    // Caller-supplied amount = money the user is about to move: always
    // escalates. An amount merely mentioned in text escalates only with
    // a hard-to-reverse rail or a new payee — otherwise every legitimate
    // large payment described in a message becomes a false alarm
    // (measured: held-out FAR 0.056 -> 0.222 without this gate).
    const riskyRails = {
      PaymentRail.giftCard,
      PaymentRail.crypto,
      PaymentRail.cryptoAtm,
      PaymentRail.cashCourier,
      PaymentRail.overnightMail,
      PaymentRail.wire,
    };
    final extractedEscalates =
        extraction.payeeIsNew || riskyRails.contains(extraction.rail);
    final effectiveAmountUsd =
        amountUsd ?? (extractedEscalates ? extraction.amountUsd : null);

    var score = _signalScore(hits);
    if (typologies.isNotEmpty) {
      score = 1.0 - (1.0 - score) * (1.0 - 0.6 * typologies.first.confidence);
    }
    final ml = _mlScorer;
    if (ml != null) {
      // Normalized text: de-obfuscation restores the words the scorer
      // was trained on; scoring raw obfuscated text collapses the ML
      // layer (measured 7.4pp detection drop). Leet copy is not used:
      // it would mangle amounts and ordinary words.
      score = blendScore(score, ml.score(normalizeText(text).text));
    }

    final hasMoneySignal = hits.any(
      (h) =>
          h.type == SignalType.moneyRequest ||
          h.type == SignalType.unusualPayment,
    );
    var amountBoost = 0.0;
    if (effectiveAmountUsd != null && hasMoneySignal) {
      if (effectiveAmountUsd >= 10000) {
        amountBoost = 0.10;
      } else if (effectiveAmountUsd >= 1000) {
        amountBoost = 0.05;
      }
    }
    final rawScore = (score + amountBoost).clamp(0.0, 0.99).toDouble();

    // Calibration: score becomes estimated P(scam); thresholds and
    // the brake then operate on a probability. No map -> raw score,
    // unchanged pre-v0.3 behavior.
    final calibration = _calibration;
    final calibratedScore =
        calibration == null ? rawScore : calibration.apply(rawScore);

    var level = _levelFor(calibratedScore);
    // A large amount about to move on a money request is never "low",
    // even if the words look calm: the brake check itself is the point.
    if (amountBoost > 0 && level == RiskLevel.low) {
      level = RiskLevel.suspicious;
    }

    // "Can't tell": middle-band probability with no quoted rule
    // evidence. Level stays suspicious; the words admit uncertainty.
    final inMiddleBand = calibration == null
        ? calibratedScore >= suspiciousThreshold &&
            calibratedScore < dangerThreshold
        : calibration.isMiddleBand(calibratedScore);
    final cantTell = inMiddleBand && hits.isEmpty;
    if (cantTell) {
      level = RiskLevel.suspicious;
    }

    return AnalysisResult(
      score: calibratedScore,
      rawScore: rawScore,
      cantTell: cantTell,
      level: level,
      hits: hits,
      typologies: typologies,
      headline: cantTell ? "We can't tell" : _headline(level),
      nextStep: cantTell
          ? _cantTellNextStep(amountUsd: effectiveAmountUsd)
          : _nextStep(level, amountUsd: effectiveAmountUsd, hits: hits),
      extraction: extraction,
    );
  }

  String _cantTellNextStep({double? amountUsd}) {
    final amountNote = amountUsd != null && amountUsd >= 1000
        ? ' Because of the amount involved, take extra time — a real '
            'payment can wait, and a mistaken one may not come back.'
        : '';
    return 'We could not find clear warning signs, but we also cannot '
        'say this is safe. Check using a number you already trust — '
        'call the person, bank, or company on a number you already '
        'have (not one from this message), or use your family safe '
        'word — before you send money, click a link, or read out any '
        'code. If you are about to pay, start the brake below and '
        'tell a trusted contact first.$amountNote';
  }

  RiskLevel _levelFor(double score) {
    if (score >= dangerThreshold) return RiskLevel.danger;
    if (score >= suspiciousThreshold) return RiskLevel.suspicious;
    return RiskLevel.low;
  }

  /// Noisy-or over per-type contributions. Within a type, hits are
  /// sorted strongest-first and discounted (1, 0.35, 0.15, 0.05, ...)
  /// so repeating one cue cannot manufacture a danger verdict alone.
  double _signalScore(List<SignalHit> hits) {
    final byType = <SignalType, List<double>>{};
    for (final hit in hits) {
      byType.putIfAbsent(hit.type, () => []).add(hit.weight);
    }
    const discounts = [1.0, 0.35, 0.15, 0.05];
    var miss = 1.0;
    byType.forEach((_, weights) {
      weights.sort((a, b) => b.compareTo(a));
      var contribution = 0.0;
      for (var i = 0; i < weights.length; i++) {
        final discount = i < discounts.length ? discounts[i] : 0.02;
        contribution += weights[i] * discount;
      }
      miss *= 1.0 - math.min(contribution, _typeCap);
    });
    return 1.0 - miss;
  }

  String _headline(RiskLevel level) => switch (level) {
        RiskLevel.danger => 'This looks like a scam',
        RiskLevel.suspicious => 'Be careful — warning signs found',
        RiskLevel.low => 'No strong warning signs found',
      };

  String _nextStep(
    RiskLevel level, {
    double? amountUsd,
    required List<SignalHit> hits,
  }) {
    final largeAmount = amountUsd != null && amountUsd >= 10000;
    final amountNote = largeAmount
        ? ' This is a large amount of money, so take extra time — a '
            'real payment can wait a day, and a mistaken one may not '
            'come back.'
        : (amountUsd != null && amountUsd >= 1000)
            ? ' Because of the amount involved, double-check the '
                'recipient details before sending.'
            : '';
    switch (level) {
      case RiskLevel.danger:
        return 'Put a brake on this: pause, do not send money, do not '
            'click links, and do not read out any codes. Hang up or stop '
            'replying, then verify through a channel you already trust — '
            'call the person or bank on a number you know, or ask for '
            'your family safe word. Alert a trusted contact and tell '
            'them what happened before doing anything else. If money '
            'has already moved, call your bank right away.$amountNote';
      case RiskLevel.suspicious:
        return 'Pause before you act. Check who is really asking: call '
            'the person, bank, or company on a number you already have '
            '(not one from this message), or use your family safe word. '
            'Do not use links, numbers, or payment details from the '
            'message itself, and consider asking a trusted contact to '
            'look at it with you.$amountNote';
      case RiskLevel.low:
        final moneyNote = hits.any(
          (h) =>
              h.type == SignalType.moneyRequest ||
              h.type == SignalType.unusualPayment,
        )
            ? ' Money is mentioned, so still confirm the recipient and '
                'the amount through a channel you trust before sending.'
            : '';
        return 'No strong warning signs were found, but that does not '
            'prove this is safe — scams can sound calm and ordinary. '
            'If anything about it feels unexpected, verify it through a '
            'channel you already trust before acting.$moneyNote$amountNote';
    }
  }
}
