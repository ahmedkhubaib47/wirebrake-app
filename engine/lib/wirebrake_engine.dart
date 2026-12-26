/// WireBrake detection engine: on-device scam detection for message and
/// conversation text.
///
/// Put a brake on the scam before the money moves.
///
/// ```dart
/// import 'package:wirebrake_engine/wirebrake_engine.dart';
///
/// final engine = ScamEngine();
/// final result = engine.analyze(
///   'Hi Grandma, it is me, I lost my phone. Please send \$2,000 by '
///   'wire transfer for bail and do not tell Mom.',
///   amountUsd: 2000,
/// );
/// print(result.level);    // RiskLevel.danger
/// print(result.headline); // This looks like a scam
/// for (final hit in result.hits) {
///   print('${hit.type.name}: "${hit.evidence}"');
/// }
/// ```
///
/// Layers: fixed warning-sign rules with quoted evidence, scam typology
/// matchers, and an optional TF-IDF + logistic regression [MlScorer]
/// (word unigrams/bigrams stacked with character n-grams). The
/// [BrakePolicy] turns a score, an amount, and a payment rail into
/// loss-weighted advisory friction; it never blocks a payment.
/// Pure Dart, no runtime dependencies, no network access.
library;

export 'src/after_report.dart';
export 'src/case_file.dart';
export 'src/case_summary.dart';
export 'src/doubt.dart';
export 'src/evaluation.dart';
export 'src/guidance.dart';
export 'src/guide/guide.dart';
export 'src/guide/guide_cards.dart';
export 'src/guide/guide_language.dart' show hideSecrets;
export 'src/helper_guide.dart';
export 'src/recovery_routes.dart';
export 'src/report_page.dart';
export 'src/chat_pattern.dart'
    show ChatPattern, ChatSign, ChatSignHit, raiseForChat, readChat;
export 'src/check.dart' show CheckReason, CheckResult, CheckStatus;
export 'src/directory.dart' show OfficialOrg, officialOrgs;
export 'src/link_checker.dart'
    show LinkChecker, linkPattern, officialOrgForHost, registrableDomain;
export 'src/number_checker.dart'
    show
        NumberChecker,
        formatUsNumber,
        normalizeUsNumber,
        officialOrgForNumber,
        phonePattern;
export 'src/money_track.dart'
    show MoneyPayment, MoneyTrack, MoneyTrackAdvice, adviseOnMoney;
export 'src/platform_checker.dart' show PlatformAnswers, PlatformChecker;
export 'src/safety_pack.dart' show ReportedPlatform, SafetyPack;
export 'src/scam_scripts.dart' show looksSpanish, spanishVerdict;
export 'src/context_policy.dart'
    show
        ContextAnswers,
        ContextDecision,
        PaymentStatus,
        StoryKind,
        combineLevels,
        evaluateContext;
export 'src/repeat_demand.dart' show NewDemand, SavedFacts, compareRepeatDemand;
export 'src/qr_preview.dart' show QrPreview, previewQrContent;
export 'src/brake.dart' show BrakeDecision, BrakePolicy, BrakeRail;
export 'src/calibration.dart' show CalibrationMap;
export 'src/engine.dart' show ScamEngine;
export 'src/extract.dart' show extractPayment;
export 'src/ml_scorer.dart' show MlScorer;
export 'src/models.dart'
    show
        AnalysisResult,
        PaymentExtraction,
        PaymentRail,
        RiskLevel,
        SignalHit,
        SignalType,
        TypologyMatch,
        isValidEvidence;
export 'src/normalize.dart' show NormalizedText, normalizeText;
export 'src/case.dart'
    show
        CaseAnalysis,
        CaseMessage,
        ScamStage,
        ScamStageLabel,
        analyzeCase,
        caseDecayFactor,
        caseStageBonusCap,
        caseStageBonusPerStep,
        caseStageWindow,
        detectStage;
