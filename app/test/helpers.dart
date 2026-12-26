import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wirebrake/app/app.dart';
import 'package:wirebrake/app/providers.dart';
import 'package:wirebrake/core/services/explain_service.dart';
import 'package:wirebrake/core/services/speech_service.dart';
import 'package:wirebrake/core/storage/storage.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

/// Deterministic fake engine: anything mentioning gift cards is danger,
/// everything else is low risk.
class FakeEngine extends ScamEngine {
  @override
  AnalysisResult analyze(String text, {double? amountUsd}) {
    if (text.toLowerCase().contains('gift card')) {
      final start = text.toLowerCase().indexOf('gift card');
      return AnalysisResult(
        score: 0.92,
        level: RiskLevel.danger,
        hits: [
          SignalHit(
            type: SignalType.unusualPayment,
            evidence: text.substring(start, start + 9),
            start: start,
            end: start + 9,
            weight: 0.9,
            explanation: 'Real companies never ask for gift cards.',
          ),
        ],
        typologies: const [
          TypologyMatch(
            id: 'government_impersonation',
            name: 'Government impersonation scam',
            confidence: 0.88,
          ),
        ],
        headline: 'This looks like a scam.',
        nextStep:
            'Do not pay. Hang up and call your bank on the number '
            'on your card.',
      );
    }
    return const AnalysisResult(
      score: 0.05,
      level: RiskLevel.low,
      hits: [],
      typologies: [],
      headline: 'No common warning signs found.',
      nextStep: 'Stay alert. A low score does not prove safety.',
    );
  }
}

/// Pumps the real app with in-memory storage and the fake engine.
Future<MemoryVault> pumpApp(
  WidgetTester tester, {
  AppSettings settings = const AppSettings(),
  Map<String, String> vaultSeed = const {},
  double textScale = 1,
  Size viewSize = const Size(1200, 3200),
  bool disableAnimations = false,
  List<Override> overrides = const [],
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final store = LocalStore(prefs);
  await store.saveSettings(settings);
  final vault = MemoryVault(vaultSeed);
  tester.view.physicalSize = viewSize;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  if (disableAnimations) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        vaultProvider.overrideWithValue(vault),
        engineProvider.overrideWithValue(FakeEngine()),
        explainServiceProvider.overrideWithValue(const TemplateExplainer()),
        speechServiceProvider.overrideWithValue(
          const UnavailableSpeechService(),
        ),
        ...overrides,
      ],
      child: const WireBrakeApp(),
    ),
  );
  await tester.pumpAndSettle();
  return vault;
}

/// Scrolls the page ListView (not a TextField's inner scrollable) until
/// [finder] is visible.
Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  // Down first, then back up past where the page was.
  for (final step in const [-400.0, 400.0]) {
    for (var i = 0; i < 30 && finder.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).first, Offset(0, step));
      await tester.pumpAndSettle();
    }
  }
  if (finder.evaluate().isNotEmpty) {
    await tester.ensureVisible(finder.first);
    await tester.pumpAndSettle();
    final view = tester.view.physicalSize / tester.view.devicePixelRatio;
    if (tester.getCenter(finder.first).dy > view.height - 80) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await tester.pumpAndSettle();
    }
  }
}

/// Taps [label], scrolling to it first.
Future<void> tapLabel(WidgetTester tester, String label) async {
  await scrollTo(tester, find.text(label));
  await tester.tap(find.text(label).first);
  await tester.pumpAndSettle();
}

/// Home, then Before I pay, then the review.
Future<void> openBrake(WidgetTester tester) async {
  await tapLabel(tester, 'Before I pay');
  await tapLabel(tester, 'Review a payment');
}

/// Home, then I already paid, then the step-by-step plan.
Future<void> openRecovery(WidgetTester tester) async {
  await tapLabel(tester, 'I already paid or shared something');
  await tapLabel(tester, 'Step-by-step recovery plan');
}
