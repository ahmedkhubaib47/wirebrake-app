/// Core value types for the WireBrake detection engine.
///
/// These types are the fixed contract between the engine and the app.
/// The taxonomy (signal types, risk levels) is fixed in code: text being
/// analyzed can never add, remove, or rename a category.
library;

/// Traffic-light risk level derived from [AnalysisResult.score].
enum RiskLevel { low, suspicious, danger }

/// The fixed set of warning signs the engine can report.
///
/// This taxonomy is deliberately closed. Untrusted message text cannot
/// talk the engine into a different verdict: there is no instruction
/// channel, only pattern matching over the text.
enum SignalType {
  /// Someone claiming to be a bank, agency, company, or family member.
  impersonation,

  /// A sudden crisis: hospital, arrest, accident, stranded relative.
  emergency,

  /// "Don't tell anyone", "keep this between us".
  secrecy,

  /// Time pressure: "act now", "within two hours", "expires today".
  urgency,

  /// Cutting the person off from help: "don't hang up", "don't call
  /// your bank/family", "stay on the line".
  isolation,

  /// Threats from supposed authority: arrest, legal action, penalties.
  authority,

  /// Hard-to-reverse payment rails: gift cards, crypto, wire, cash
  /// courier, check overpayment forwarding.
  unusualPayment,

  /// Requests to install or grant remote access to a device.
  remoteAccess,

  /// Requests for codes, passwords, PINs, or identity documents.
  credentialRequest,

  /// Risky links: shorteners, lookalike domains, IP URLs, punycode,
  /// urgent "click to verify/pay" context, QR-to-pay.
  linkRisk,

  /// A request to send, pay, transfer, or withdraw money.
  moneyRequest,

  /// Easy money: guaranteed returns, trading tips, paid-per-task jobs.
  investmentLure,

  /// A stranger who starts chatting after a "wrong number".
  strangerContact,
}

/// One warning sign found in the analyzed text.
///
/// Invariant: [evidence] is always the exact substring
/// `text.substring(start, end)` of the analyzed text. The engine only
/// constructs hits from match offsets, and [isValidEvidence] lets callers
/// re-check the invariant before quoting evidence in the UI.
class SignalHit {
  const SignalHit({
    required this.type,
    required this.evidence,
    required this.start,
    required this.end,
    required this.weight,
    required this.explanation,
    this.floor,
  });

  final SignalType type;

  /// The exact words that triggered this hit, quoted from the input.
  final String evidence;

  /// Inclusive start offset of [evidence] in the original text.
  final int start;

  /// Exclusive end offset of [evidence] in the original text.
  final int end;

  /// Strength of this single cue, 0..1. This is the cue's contribution
  /// weight before per-type capping and score combination; it is not a
  /// probability on its own.
  final double weight;

  /// Plain-English explanation of why this cue is a warning sign.
  final String explanation;

  /// Minimum verdict this hit justifies on its own, or null (v3).
  final RiskLevel? floor;

  @override
  String toString() =>
      'SignalHit(${type.name}, "$evidence", $start..$end, w=$weight)';
}

/// A scam typology (pattern family) the text resembles.
class TypologyMatch {
  const TypologyMatch({
    required this.id,
    required this.name,
    required this.confidence,
  });

  /// Stable machine-readable id, e.g. `bank_impersonation`.
  final String id;

  /// Human-readable name, e.g. `Bank impersonation scam`.
  final String name;

  /// How strongly the text matches this typology, 0..1.
  final double confidence;

  @override
  String toString() => 'TypologyMatch($id, ${confidence.toStringAsFixed(2)})';
}

/// How the money is being asked to move, as extracted from the text.
///
/// The hard-to-reverse rails (gift cards, crypto, wire, cash courier)
/// are the ones scammers steer people toward; [p2p] and [check] are
/// ordinary rails that still matter when the payee is new or the amount
/// is large. [other] covers named rails outside the main list (money
/// order, prepaid card, plain bank transfer).
enum PaymentRail {
  wire,
  p2p,
  giftCard,
  crypto,
  cryptoAtm,
  cashCourier,
  overnightMail,
  check,
  other,
}

/// Structured payment facts pulled out of the analyzed text: how much,
/// by what rail, to a new payee or not, and under what deadline.
///
/// Produced by `extractPayment`. Amount and rail carry the exact quoted
/// evidence and its offsets, with the same invariant as [SignalHit]:
/// `amountEvidence == text.substring(amountStart, amountEnd)` (and
/// likewise for the rail), even when the text was obfuscated.
class PaymentExtraction {
  const PaymentExtraction({
    this.amountUsd,
    this.rail,
    this.railDetail,
    this.payeeIsNew = false,
    this.deadlineWords = const [],
    this.amountEvidence,
    this.amountStart,
    this.amountEnd,
    this.railEvidence,
    this.railStart,
    this.railEnd,
    this.payeeEvidence,
    this.payeeStart,
    this.payeeEnd,
  });

  /// The amount of money mentioned, in US dollars, if one was found.
  final double? amountUsd;

  /// The payment rail mentioned, if any. When several rails are named,
  /// this is the first one mentioned (see `extractPayment`).
  final PaymentRail? rail;

  /// Brand or app for the rail when named, e.g. `Zelle`, `Apple`,
  /// `FedEx`, `Western Union`, `Bitcoin`. Null when the rail is named
  /// generically ("gift cards", "wire transfer").
  final String? railDetail;

  /// True when the text says the payee/account is new, provided by the
  /// requester, or unrecognized — a hallmark of redirected payments.
  final bool payeeIsNew;

  /// Deadline phrases found, in order, de-duplicated and in plain form
  /// (e.g. `today`, `within 2 hours`), even if the original was
  /// obfuscated (`t0day` is reported as `today`).
  final List<String> deadlineWords;

  /// Exact quote of the amount as written, with its offsets.
  final String? amountEvidence;
  final int? amountStart;
  final int? amountEnd;

  /// Exact quote of the rail mention as written, with its offsets.
  final String? railEvidence;
  final int? railStart;
  final int? railEnd;

  /// Exact quote of the new-payee phrase, with its offsets.
  final String? payeeEvidence;
  final int? payeeStart;
  final int? payeeEnd;

  bool get hasAmount => amountUsd != null;
  bool get hasRail => rail != null;

  /// True when nothing payment-related was found at all.
  bool get isEmpty =>
      amountUsd == null && rail == null && !payeeIsNew && deadlineWords.isEmpty;

  @override
  String toString() => 'PaymentExtraction(amountUsd: $amountUsd, '
      'rail: ${rail?.name}, railDetail: $railDetail, '
      'payeeIsNew: $payeeIsNew, deadlineWords: $deadlineWords)';
}

/// The full verdict for one piece of text.
class AnalysisResult {
  const AnalysisResult({
    required this.score,
    required this.level,
    required this.hits,
    required this.typologies,
    required this.headline,
    required this.nextStep,
    this.extraction,
    this.rawScore,
    this.cantTell = false,
  });

  /// Risk score, 0..1. Higher means more warning signs.
  ///
  /// When the engine has a calibration map (the shipped app loads
  /// `assets/calibration.json`), this is the **calibrated** estimate
  /// of P(scam) and the traffic-light [level] thresholds apply to it;
  /// [rawScore] keeps the pre-calibration ranking score. Without a
  /// calibration map, [score] is the raw ranking score itself. Either
  /// way, a low score never proves a message is safe.
  final double score;

  /// The engine's raw ranking score before calibration, 0..1. Always
  /// set by the engine (equal to [score] when no calibration map is
  /// loaded); null only in hand-built results.
  final double? rawScore;

  /// True when the engine honestly cannot tell: the (calibrated)
  /// score sits in the middle band and there is no quoted rule
  /// evidence either way. The level stays suspicious, the headline
  /// says "We can't tell", and the next step routes to independent
  /// verification instead of implying a verdict the evidence does not
  /// support. See `CalibrationMap` and `ScamEngine`.
  final bool cantTell;

  /// Traffic-light level: danger >= 0.65, suspicious >= 0.35, else low
  /// (amount-aware escalation can raise the level; see engine docs).
  final RiskLevel level;

  /// Every warning sign found, ordered by position in the text.
  final List<SignalHit> hits;

  /// Typologies matched above threshold, strongest first.
  final List<TypologyMatch> typologies;

  /// Short plain-English headline, e.g. "This looks like a scam".
  final String headline;

  /// One calm, concrete next step (pause, verify, alert a trusted
  /// contact). Always present, including for low scores.
  final String nextStep;

  /// Payment facts extracted from the text (amount, rail, new payee,
  /// deadlines). Always set by the engine; null only in hand-built
  /// results. When the caller did not supply an amount, an extracted
  /// amount is what amount-aware escalation used.
  final PaymentExtraction? extraction;

  @override
  String toString() => 'AnalysisResult(score=${score.toStringAsFixed(2)}, '
      'rawScore=${rawScore?.toStringAsFixed(2)}, level=${level.name}, '
      'cantTell=$cantTell, hits=${hits.length}, typologies=$typologies)';
}

/// Checks the evidence invariant: [hit]'s quoted evidence must be exactly
/// `text.substring(hit.start, hit.end)` with in-range offsets.
///
/// The UI should run this before highlighting or quoting evidence, so a
/// bug (or tampered result) can never put words in the message's mouth.
bool isValidEvidence(String text, SignalHit hit) {
  if (hit.start < 0 || hit.end > text.length || hit.start > hit.end) {
    return false;
  }
  return text.substring(hit.start, hit.end) == hit.evidence;
}
