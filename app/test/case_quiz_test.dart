import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wirebrake/core/storage/storage.dart';
import 'package:wirebrake/features/case/case_store.dart';
import 'package:wirebrake/features/drills/quiz.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import 'helpers.dart';

void main() {
  group('CaseStore', () {
    test('saves, loads in date order, and deletes the whole case', () async {
      final vault = MemoryVault();
      final store = CaseStore(vault);
      final later = DateTime(2026, 12, 3);
      final earlier = DateTime(2026, 12, 1);
      await store.add(CaseMessage(text: 'second', date: later));
      await store.add(CaseMessage(text: 'first', date: earlier));

      final loaded = await store.load();
      expect(loaded.map((m) => m.text), ['first', 'second']);

      await store.deleteCase();
      expect(await store.load(), isEmpty);
    });

    test('corrupt stored data reads as an empty case', () async {
      final store = CaseStore(MemoryVault({'case_messages_v1': 'not json'}));
      expect(await store.load(), isEmpty);
    });
  });

  group('QuizStore', () {
    test('records results locally and returns the latest per phase', () async {
      final store = QuizStore(MemoryVault());
      expect(await store.latest(QuizPhase.before), isNull);
      await store.record(
        QuizResult(
          phase: QuizPhase.before,
          score: 2,
          total: 5,
          at: DateTime(2026, 12, 1),
        ),
      );
      await store.record(
        QuizResult(
          phase: QuizPhase.before,
          score: 4,
          total: 5,
          at: DateTime(2026, 12, 2),
        ),
      );
      await store.record(
        QuizResult(
          phase: QuizPhase.after,
          score: 5,
          total: 5,
          at: DateTime(2026, 12, 2),
        ),
      );
      expect((await store.latest(QuizPhase.before))?.score, 4);
      expect((await store.latest(QuizPhase.after))?.score, 5);
    });

    test('before and after quizzes have 5 parallel questions', () {
      expect(beforeQuiz.length, 5);
      expect(afterQuiz.length, 5);
      for (final question in [...beforeQuiz, ...afterQuiz]) {
        expect(question.options.length, 3);
        expect(
          question.correctIndex,
          inInclusiveRange(0, question.options.length - 1),
        );
        expect(question.explanation, isNotEmpty);
      }
    });
  });

  testWidgets('case timeline shows stages, red marker, and deletes', (
    tester,
  ) async {
    final now = DateTime.now();
    final seed = jsonEncode([
      CaseMessage(
        text: 'Hello, this is my new number.',
        date: now.subtract(const Duration(days: 2)),
      ).toJson(),
      CaseMessage(
        text: 'Pay today with gift cards and do not tell anyone.',
        date: now.subtract(const Duration(days: 1)),
      ).toJson(),
    ]);
    final vault = await pumpApp(tester, vaultSeed: {'case_messages_v1': seed});

    await scrollTo(tester, find.text('Case timeline'));
    await tester.tap(find.text('Case timeline'));
    await tester.pumpAndSettle();

    expect(find.text('Whole case: Danger: likely a scam'), findsOneWidget);
    expect(find.text('First contact'), findsWidgets);
    expect(find.text('Asking for payment'), findsWidgets);
    expect(find.textContaining('where it turned red'), findsOneWidget);

    await scrollTo(tester, find.text('Delete this case'));
    await tester.tap(find.text('Delete this case'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this case?'), findsOneWidget);
    // The confirm button in the dialog.
    await tester.tap(find.widgetWithText(FilledButton, 'Delete case'));
    await tester.pumpAndSettle();

    expect(find.text('No messages yet'), findsOneWidget);
    expect(await vault.read('case_messages_v1'), isNull);
  });

  testWidgets('adding a message puts it on the timeline', (tester) async {
    final vault = await pumpApp(tester);
    await scrollTo(tester, find.text('Case timeline'));
    await tester.tap(find.text('Case timeline'));
    await tester.pumpAndSettle();
    expect(find.text('No messages yet'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField).first,
      'Pay today with gift cards.',
    );
    await tester.tap(find.text('Add to timeline'));
    await tester.pumpAndSettle();

    expect(find.text('Pay today with gift cards.'), findsOneWidget);
    expect(find.textContaining('where it turned red'), findsOneWidget);
    expect(await vault.read('case_messages_v1'), isNotNull);
  });

  testWidgets('checker can add the checked text to the case', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Check a message'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).first,
      'Pay today with gift cards.',
    );
    await scrollTo(tester, find.text('Add to case timeline'));
    await tester.tap(find.text('Add to case timeline'));
    await tester.pumpAndSettle();

    expect(find.text('Case timeline'), findsOneWidget);
    expect(find.text('Pay today with gift cards.'), findsOneWidget);
  });

  testWidgets('before quiz gives feedback, score, and stores it locally', (
    tester,
  ) async {
    final vault = await pumpApp(tester);
    await scrollTo(tester, find.text('Practice drills'));
    await tester.tap(find.text('Practice drills'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Before the drills quiz'));
    await tester.pumpAndSettle();
    expect(find.text('Question 1 of 5'), findsOneWidget);

    // First answer wrong on purpose: feedback explains why.
    await tester.tap(find.text(beforeQuiz[0].options[0]));
    await tester.pumpAndSettle();
    expect(find.text('Not quite - here is why.'), findsOneWidget);
    expect(find.text(beforeQuiz[0].explanation), findsOneWidget);
    await tester.tap(find.text('Next question'));
    await tester.pumpAndSettle();

    for (var i = 1; i < beforeQuiz.length; i++) {
      expect(find.text('Question ${i + 1} of 5'), findsOneWidget);
      final correct = beforeQuiz[i].options[beforeQuiz[i].correctIndex];
      await scrollTo(tester, find.text(correct));
      await tester.tap(find.text(correct));
      await tester.pumpAndSettle();
      expect(find.text('Exactly right.'), findsOneWidget);
      await scrollTo(
        tester,
        find.text(i + 1 < beforeQuiz.length ? 'Next question' : 'See my score'),
      );
      await tester.tap(
        find.text(i + 1 < beforeQuiz.length ? 'Next question' : 'See my score'),
      );
      await tester.pumpAndSettle();
    }

    expect(find.text('You got 4 of 5 right.'), findsOneWidget);
    expect(await vault.read('drills_quiz_results_v1'), isNotNull);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Last score: 4 of 5'), findsOneWidget);
  });
}
