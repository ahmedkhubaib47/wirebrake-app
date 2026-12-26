import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wirebrake/app/theme.dart';
import 'package:wirebrake/app/providers.dart';
import 'package:wirebrake/core/services/engine_service.dart';
import 'package:wirebrake/core/services/explain_service.dart';
import 'package:wirebrake/core/services/speech_service.dart';
import 'package:wirebrake/core/storage/storage.dart';
import 'package:wirebrake/features/checker/verdict_screen.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loadEngine loads the calibration asset', () async {
    final engine = await loadEngine();
    expect(
      engine.calibration,
      isNotNull,
      reason: 'assets/calibration.json should ship and parse',
    );
    final result = engine.analyze(
      'Hi Mom, Sunday lunch is at one. I will bring the salad. Love, Sarah',
    );
    expect(result.rawScore, isNotNull);
    // Score is the calibrated value of the raw score.
    expect(
      result.score,
      closeTo(engine.calibration!.apply(result.rawScore!), 1e-12),
    );
    expect(result.level, RiskLevel.low);
    expect(result.cantTell, isFalse);
  });

  test('calibrated scam still reads danger through loadEngine', () async {
    final engine = await loadEngine();
    final result = engine.analyze(
      'URGENT: your bank account is locked. Buy gift cards and send '
      'the codes now, do not tell anyone.',
      amountUsd: 2000,
    );
    expect(result.level, RiskLevel.danger);
    expect(result.cantTell, isFalse);
    expect(result.score, greaterThanOrEqualTo(0.65));
  });

  testWidgets("can't-tell verdict: word, help icon, brake available", (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = LocalStore(prefs);
    await store.saveSettings(const AppSettings());
    tester.view.physicalSize = const Size(1200, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    const result = AnalysisResult(
      score: 0.5,
      rawScore: 0.42,
      cantTell: true,
      level: RiskLevel.suspicious,
      hits: [],
      typologies: [],
      headline: "We can't tell",
      nextStep: 'Check using a number you already trust before you act.',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          vaultProvider.overrideWithValue(MemoryVault()),
          explainServiceProvider.overrideWithValue(const TemplateExplainer()),
          speechServiceProvider.overrideWithValue(
            const UnavailableSpeechService(),
          ),
        ],
        child: MaterialApp(
          theme: buildTheme(elderMode: false),
          home: const Scaffold(
            body: VerdictView(
              args: VerdictArgs(
                result: result,
                checkedText: 'some ambiguous message',
                sourceLabel: 'Message check',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Distinct word + icon as the verdict headline. (The risk meter
    // below still labels its three segments, including "Suspicious":
    // the level underneath stays suspicious by design.)
    expect(find.text("We can't tell"), findsOneWidget);
    expect(find.byIcon(Icons.help_outline), findsOneWidget);
    expect(find.textContaining('I can’t confirm who sent this.'), findsOne);
    // Honest next step, and the brake is still offered.
    expect(
      find.textContaining('Check using a number you already trust'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('Before I pay'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Before I pay'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
