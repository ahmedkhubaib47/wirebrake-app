/// Case timeline: several messages from (apparently) the same sender,
/// read as one unfolding story instead of isolated texts.
///
/// A single message can look harmless. The pattern across messages —
/// first contact, trust building, a crisis or a too-good opportunity,
/// then a payment request wrapped in secrecy and urgency, and sometimes
/// a "recovery" offer afterwards — is itself a warning sign. This layer
/// labels each message with the stage it most resembles and scores the
/// whole case: the strongest single message, plus a bonus when stages
/// arrive in the canonical order within a short window, with older
/// messages counting for less. See `docs/case-timeline.md` for how the
/// bonus was tuned and what this can and cannot prove.
library;

import 'dart:math' as math;

import 'engine.dart';
import 'models.dart';
import 'normalize.dart';

/// The stages of a typical scam conversation, in canonical order.
///
/// The order is the order scams usually unfold in, not a guarantee:
/// real conversations skip, repeat, and reorder stages. [recoveryOffer]
/// comes last because it targets people who already lost money.
enum ScamStage {
  /// A stranger (or "new number") makes contact.
  firstContact,

  /// Rapport, affection, small wins, or proof meant to earn trust.
  trustBuilding,

  /// A sudden emergency, threat, or too-good opportunity appears.
  crisisOrOpportunity,

  /// Money, codes, remote access, or a payment link is requested.
  paymentRequest,

  /// Secrecy, isolation, or time pressure is applied.
  secrecyOrUrgency,

  /// Someone offers to recover money already lost (for a fee).
  recoveryOffer,
}

/// Plain-English label for each stage, safe to show as-is in the UI.
extension ScamStageLabel on ScamStage {
  String get label => switch (this) {
        ScamStage.firstContact => 'First contact',
        ScamStage.trustBuilding => 'Building trust',
        ScamStage.crisisOrOpportunity => 'Crisis or big opportunity',
        ScamStage.paymentRequest => 'Asking for payment',
        ScamStage.secrecyOrUrgency => 'Secrecy or rushing you',
        ScamStage.recoveryOffer => 'Offer to recover lost money',
      };
}

/// One message in a case.
///
/// As input, only [text] and [date] are needed; [analyzeCase] fills in
/// [score], [hits], [typologyIds], and [stage]. A message can also be
/// built directly from an existing [AnalysisResult] with
/// [CaseMessage.fromAnalysis].
class CaseMessage {
  const CaseMessage({
    required this.text,
    required this.date,
    this.score = 0,
    this.hits = const [],
    this.typologyIds = const [],
    this.stage,
  });

  factory CaseMessage.fromAnalysis(
    String text,
    DateTime date,
    AnalysisResult result,
  ) =>
      CaseMessage(
        text: text,
        date: date,
        score: result.score,
        hits: result.hits.map((h) => h.type).toList(),
        typologyIds: result.typologies.map((t) => t.id).toList(),
        stage: detectStage(text, result),
      );

  final String text;
  final DateTime date;

  /// Single-message risk score, 0..1 (0 until analyzed).
  final double score;

  /// Warning-sign types found in this message.
  final List<SignalType> hits;

  /// Typology ids matched in this message, strongest first.
  final List<String> typologyIds;

  /// The stage this message most resembles; null until analyzed.
  final ScamStage? stage;

  RiskLevel get level => score >= ScamEngine.dangerThreshold
      ? RiskLevel.danger
      : score >= ScamEngine.suspiciousThreshold
          ? RiskLevel.suspicious
          : RiskLevel.low;

  CaseMessage copyWith({
    double? score,
    List<SignalType>? hits,
    List<String>? typologyIds,
    ScamStage? stage,
  }) =>
      CaseMessage(
        text: text,
        date: date,
        score: score ?? this.score,
        hits: hits ?? this.hits,
        typologyIds: typologyIds ?? this.typologyIds,
        stage: stage ?? this.stage,
      );

  Map<String, dynamic> toJson() => {
        'text': text,
        'date': date.toIso8601String(),
        'score': score,
        'hits': hits.map((h) => h.name).toList(),
        'typologyIds': typologyIds,
        'stage': stage?.name,
      };

  factory CaseMessage.fromJson(Map<String, dynamic> json) => CaseMessage(
        text: json['text'] as String? ?? '',
        date:
            DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
        score: (json['score'] as num?)?.toDouble() ?? 0,
        hits: [
          for (final name in (json['hits'] as List<dynamic>? ?? const []))
            for (final type in SignalType.values)
              if (type.name == name) type,
        ],
        typologyIds: [
          for (final id in (json['typologyIds'] as List<dynamic>? ?? const []))
            id.toString(),
        ],
        stage:
            ScamStage.values.where((s) => s.name == json['stage']).firstOrNull,
      );
}

/// The verdict for a whole case.
class CaseAnalysis {
  const CaseAnalysis({
    required this.messages,
    required this.caseScore,
    required this.level,
    required this.firstRedIndex,
    required this.stageSequence,
    required this.orderedStageCount,
    required this.bonusApplied,
    required this.decayedMaxScore,
  });

  /// Messages sorted by date, each with score, hits, and stage filled in.
  final List<CaseMessage> messages;

  /// Whole-case risk score, 0..0.99. See [analyzeCase] for the formula.
  final double caseScore;

  final RiskLevel level;

  /// Index into [messages] of the first message that scored danger
  /// ("turned red") on its own, or null if none did.
  final int? firstRedIndex;

  /// Stages in message order, with consecutive repeats collapsed.
  final List<ScamStage> stageSequence;

  /// Length of the longest run of distinct stages appearing in
  /// canonical order inside one 14-day window.
  final int orderedStageCount;

  /// The ordered-stage bonus actually added (before clamping).
  final double bonusApplied;

  /// The strongest message score after age decay, before the bonus.
  final double decayedMaxScore;
}

/// Bonus per additional ordered stage beyond the first.
///
/// Tuned on the BankScamBench held-out split with
/// `engine/tool/tune_case.dart`; see `docs/case-timeline.md` for the
/// grid, the curve, and the limits of that evidence.
const double caseStageBonusPerStep = 0.03;

/// Cap on the total ordered-stage bonus, however long the sequence.
const double caseStageBonusCap = 0.25;

/// Stages only earn the bonus when they unfold within this window.
const Duration caseStageWindow = Duration(days: 14);

final _recoveryCues = RegExp(
  r'\b(recover|recovery|get (your|the) money back|money back|'
  r'lost (funds|money|savings)|funds? (were|was) lost|'
  r'compensation for (the|your) (scam|loss)|refund (your|the) losses|'
  r'we can (help you )?(recover|retrieve)|retrieve your (money|funds)|'
  r'victims? of (a )?scam|scammed before|already (lost|paid))\b',
  caseSensitive: false,
);

final _trustCues = RegExp(
  r'\b(my dear|dear friend|sweetheart|darling|i love you|love you|'
  r'trust me|you can trust|between (you and me|us)|our (secret|future)|'
  r'small (test|amount) (first|to start)|test (it|with) a small|'
  r'screenshot(s)? of (my|the|their) (profits?|earnings|returns)|'
  r'profit(s)? (every|each) (day|week|month)|'
  r'i (have been|am) (thinking|praying) (of|for) you|'
  r'god bless you|you are (a )?(kind|good|special) (person|woman|man)|'
  r'widow(er)?|deployed (overseas|abroad)|oil rig)\b',
  caseSensitive: false,
);

final _opportunityCues = RegExp(
  r'\b(guaranteed (returns?|profits?|income)|double your money|'
  r'investment opportunity|trading (signal|platform|app)|'
  r'you (have )?won|winner|prize|lottery|inheritance|'
  r'job offer|work from home|easy money|'
  r'(earn|make) \$?[\d,]+ (a|per) (day|week)|'
  r'risk[- ]free|no risk|limited (spots|places|offer))\b',
  caseSensitive: false,
);

final _firstContactCues = RegExp(
  r'\b(hello|hi there|good (morning|afternoon|evening)|'
  r'new (number|phone)|lost my phone|this is (your|me)|it is me|'
  r'wrong number|sorry to bother|may i (ask|know)|'
  r'i (found|saw) your (profile|number)|'
  r'we (have not|haven.t) (spoken|talked) in)\b',
  caseSensitive: false,
);

/// Labels one message with the stage it most resembles.
///
/// Later, more dangerous stages win ties: a message that both builds
/// trust and asks for payment is a payment request. Recovery offers are
/// checked first because they often also mention payment ("pay a fee
/// and we recover your money") but mean something different.
ScamStage detectStage(String text, AnalysisResult result) {
  final hits = result.hits.map((h) => h.type).toSet();
  final typologies = result.typologies.map((t) => t.id).toSet();
  // Match cues on normalized text too, so simple obfuscation
  // (homoglyphs, zero-width characters) does not hide a stage.
  final normalized = normalizeText(text).text;

  bool cue(RegExp pattern) =>
      pattern.hasMatch(text) || pattern.hasMatch(normalized);

  if (typologies.contains('recovery_scam') || cue(_recoveryCues)) {
    return ScamStage.recoveryOffer;
  }
  final extraction = result.extraction;
  if (hits.contains(SignalType.moneyRequest) ||
      hits.contains(SignalType.unusualPayment) ||
      hits.contains(SignalType.credentialRequest) ||
      hits.contains(SignalType.remoteAccess) ||
      (hits.contains(SignalType.linkRisk) &&
          (extraction?.hasAmount ?? false))) {
    return ScamStage.paymentRequest;
  }
  if (hits.contains(SignalType.secrecy) ||
      hits.contains(SignalType.urgency) ||
      hits.contains(SignalType.isolation)) {
    return ScamStage.secrecyOrUrgency;
  }
  if (hits.contains(SignalType.emergency) ||
      hits.contains(SignalType.authority) ||
      typologies.contains('investment_crypto') ||
      typologies.contains('employment_task') ||
      cue(_opportunityCues)) {
    return ScamStage.crisisOrOpportunity;
  }
  if (typologies.contains('romance') || cue(_trustCues)) {
    return ScamStage.trustBuilding;
  }
  if (hits.contains(SignalType.impersonation) || cue(_firstContactCues)) {
    return ScamStage.firstContact;
  }
  return ScamStage.firstContact;
}

/// Age decay for one message score: fresh messages count in full,
/// old ones fade toward half weight but never to zero — an old scam
/// message is still evidence, just weaker evidence about *now*.
///
/// factor = 0.5 + 0.5 * exp(-ageDays / 60): 1.0 today, ~0.90 at two
/// weeks, ~0.68 at two months, ~0.53 at six months.
double caseDecayFactor(DateTime date, DateTime now) {
  final ageDays = now.difference(date).inMinutes / (60 * 24);
  if (ageDays <= 0) return 1;
  return 0.5 + 0.5 * math.exp(-ageDays / 60);
}

/// Scores a whole case from its messages.
///
/// ```
/// caseScore = clamp(decayedMax + bonus, 0, 0.99)
/// decayedMax = max over messages of score * caseDecayFactor(date, now)
/// bonus = min(cap, perStep * (orderedStageCount - 1))
/// ```
///
/// [orderedStageCount] is the longest run of *distinct* stages that
/// appear in canonical order (first contact before trust building
/// before crisis/opportunity before payment before secrecy/urgency
/// before recovery) inside a single 14-day window. Out-of-order or
/// spread-out stages earn nothing: an ordinary long conversation with
/// a family member touches several of these themes over months without
/// being a scam unfolding.
///
/// Messages are re-analyzed with [engine] (rules-only by default), so
/// stored scores can never drift from what the engine would say today.
/// [now] defaults to the current time; tests and tuning pass it
/// explicitly. [bonusPerStep] exists for tuning and tests; production
/// callers should leave the tuned default.
CaseAnalysis analyzeCase(
  List<CaseMessage> inputs, {
  ScamEngine? engine,
  DateTime? now,
  double bonusPerStep = caseStageBonusPerStep,
}) {
  final scamEngine = engine ?? ScamEngine();
  final at = now ?? DateTime.now();

  // Stable sort by date (Dart's sort is not stable, so carry the index).
  final indexed = [for (var i = 0; i < inputs.length; i++) (i, inputs[i])]
    ..sort((a, b) {
      final byDate = a.$2.date.compareTo(b.$2.date);
      return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
    });
  final messages = [
    for (final (_, input) in indexed)
      CaseMessage.fromAnalysis(
        input.text,
        input.date,
        scamEngine.analyze(input.text),
      ),
  ];

  if (messages.isEmpty) {
    return const CaseAnalysis(
      messages: [],
      caseScore: 0,
      level: RiskLevel.low,
      firstRedIndex: null,
      stageSequence: [],
      orderedStageCount: 0,
      bonusApplied: 0,
      decayedMaxScore: 0,
    );
  }

  var decayedMax = 0.0;
  int? firstRedIndex;
  for (var i = 0; i < messages.length; i++) {
    final decayed = messages[i].score * caseDecayFactor(messages[i].date, at);
    if (decayed > decayedMax) decayedMax = decayed;
    if (firstRedIndex == null &&
        messages[i].score >= ScamEngine.dangerThreshold) {
      firstRedIndex = i;
    }
  }

  final ordered = _longestOrderedStageRun(messages);
  final bonus = math.min(
    caseStageBonusCap,
    bonusPerStep * math.max(0, ordered - 1),
  );
  final caseScore = (decayedMax + bonus).clamp(0.0, 0.99).toDouble();
  final level = caseScore >= ScamEngine.dangerThreshold
      ? RiskLevel.danger
      : caseScore >= ScamEngine.suspiciousThreshold
          ? RiskLevel.suspicious
          : RiskLevel.low;

  final sequence = <ScamStage>[];
  for (final message in messages) {
    final stage = message.stage!;
    if (sequence.isEmpty || sequence.last != stage) sequence.add(stage);
  }

  return CaseAnalysis(
    messages: messages,
    caseScore: caseScore,
    level: level,
    firstRedIndex: firstRedIndex,
    stageSequence: sequence,
    orderedStageCount: ordered,
    bonusApplied: bonus,
    decayedMaxScore: decayedMax,
  );
}

/// Longest strictly-increasing (canonical order) subsequence of stages
/// whose first and last messages fall inside one [caseStageWindow].
///
/// Cases are small (a person pasting messages), so trying every window
/// anchored at a message and running a simple longest-increasing-
/// subsequence over the stages inside it is plenty fast and exact.
int _longestOrderedStageRun(List<CaseMessage> messages) {
  var best = 0;
  for (var start = 0; start < messages.length; start++) {
    final windowEnd = messages[start].date.add(caseStageWindow);
    // bestEndingAt[stageIndex] = longest ordered run ending at that stage.
    final bestEndingAt = List<int>.filled(ScamStage.values.length, 0);
    for (var i = start; i < messages.length; i++) {
      if (messages[i].date.isAfter(windowEnd)) break;
      final stageIndex = messages[i].stage!.index;
      var longest = 1;
      for (var earlier = 0; earlier < stageIndex; earlier++) {
        longest = math.max(longest, bestEndingAt[earlier] + 1);
      }
      if (longest > bestEndingAt[stageIndex]) {
        bestEndingAt[stageIndex] = longest;
      }
    }
    for (final length in bestEndingAt) {
      best = math.max(best, length);
    }
  }
  return best;
}
