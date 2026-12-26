// WireBrake 6.0: an honest checker, help for a worried relative, and the
// weeks after a report.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wirebrake/core/widgets/common.dart';
import 'package:wirebrake/features/cases/report_page_screen.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import 'helpers.dart';
import 'v5_acceptance_test.dart';

Future<void> story(WidgetTester t, String title) async {
  await pumpOffline(t);
  await tapText(t, 'Practice');
  await tapText(t, title);
}

void main() {
  group('checker', () {
    testWidgets('finding nothing never reads as low or safe', (t) async {
      await pumpApp(t);
      await tapText(t, 'Check a message, link or call');
      await t.enterText(find.byType(TextField).first, 'Hello, how are you?');
      await tapText(t, 'Check it now');
      expect(find.text('I can’t tell'), findsOneWidget);
      expect(find.textContaining('out of 100'), findsNothing);
      expect(find.text('Low'), findsNothing);
      expect(find.byType(RiskMeter), findsNothing);
      expect(find.text('Is any of this true?'), findsOneWidget);

      await tapText(t, DoubtSign.money.label);
      expect(find.text('Check before you pay.'), findsOneWidget);
      await tapText(t, DoubtSign.newContact.label);
      expect(find.text('Don’t send money yet.'), findsOneWidget);
      await tapText(t, 'None of these');
      expect(find.text('I still can’t confirm who sent it.'), findsOneWidget);
      await tapText(t, 'Call a number I already had');
      expect(find.text('Check another way'), findsOneWidget);
    });

    testWidgets('a real warning still shows its score', (t) async {
      await pumpApp(t);
      await tapText(t, 'Check a message, link or call');
      await t.enterText(find.byType(TextField).first, 'Buy a gift card');
      await tapText(t, 'Check it now');
      expect(find.text('Risk score: 92 out of 100'), findsOneWidget);
      expect(find.text('Is any of this true?'), findsNothing);
    });
  });

  testWidgets('choosing how money went moves nothing above it', (t) async {
    await pumpOffline(t, size: const Size(412, 915));
    await tapText(t, 'I already paid or shared something');
    final chip = find.widgetWithText(PickChip, 'Gift cards');
    await scrollTo(t, chip);
    final before = t.getTopLeft(chip).dy;
    await t.tap(chip);
    await t.pumpAndSettle();
    expect(t.getTopLeft(chip).dy, before);

    await t.tap(find.text('See who to contact'));
    await t.pumpAndSettle();
    final route = find.text('Contact the company on the gift card');
    expect(route, findsOneWidget);
    expect(t.getTopLeft(route).dy, lessThan(915));
  });

  group('worried about someone', () {
    testWidgets('gives words for each kind and saves nothing', (t) async {
      final w = await pumpOffline(t);
      await tapText(t, 'I’m worried about someone');
      for (final kind in Worry.values) {
        await tapText(t, kind.label);
        expect(find.text('“${helperGuide(kind).open.first}”'), findsOneWidget);
        expect(find.text('“${helperGuide(kind).step.first}”'), findsOneWidget);
      }
      await tapText(t, WorryTime.paying.label);
      expect(find.text('Right now'), findsOneWidget);
      await tapText(t, 'Copy this text');
      expect(w.outside.copied.single, helperText(Worry.unsure));
      expect(w.outside.opened, isEmpty);
      expect(bookState(t).saved, isEmpty);
      expect(await w.vault.read('cases_v5'), isNull);
    });

    testWidgets('leads to help when they already paid', (t) async {
      await pumpOffline(t);
      await tapText(t, 'I’m worried about someone');
      await tapText(t, WorryTime.paid.label);
      await tapText(t, 'Who they should contact');
      expect(find.text('Get help now'), findsOneWidget);
    });
  });

  group('after the report', () {
    testWidgets('a bank report, a no, a review and the CFPB', (t) async {
      final w = await pumpOffline(t);
      await tapText(t, 'I already paid or shared something');
      await tapText(t, 'Zelle');
      await tapText(t, 'I didn’t make it');
      await tapText(t, 'A code sent to my phone');
      await tapText(t, 'After the report');
      await tapText(t, 'I told them');
      await t.enterText(
        find.widgetWithText(TextField, 'Reference number'),
        'A-17',
      );
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(find.text('Ask when you’ll hear back.'), findsOneWidget);

      await tapText(t, 'They answered');
      await t.tap(find.text('They said no'));
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(find.text('You can ask them to look again.'), findsOneWidget);
      expect(find.textContaining('treat it as unauthorized'), findsOneWidget);

      await tapText(t, 'Open consumerfinance.gov');
      expect(w.outside.opened.single.host, 'www.consumerfinance.gov');

      final c = bookState(t).current!;
      expect(c.reports.single.reference, 'A-17');
      expect(c.reports.single.answer, ReportAnswer.saidNo);
    });

    testWidgets('a follow-up day sets one private reminder', (t) async {
      final w = await pumpOffline(t);
      await tapText(t, 'I already paid or shared something');
      await tapText(t, 'After the report');
      await tapText(t, 'I told them');
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      await tapText(t, 'Choose a day to follow up');
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      final id = bookState(t).current!.reports.single.id;
      final asked = w.phone.asked('setReminder').single! as Map;
      expect(asked['id'], id);
      expect('$asked', isNot(contains('bank')));

      await tapText(t, 'Remove');
      expect(
        w.phone.asked('cancelReminder').map((a) => (a! as Map)['id']),
        contains(id),
      );
    });

    testWidgets('the page for a form is copied only when asked', (t) async {
      final w = await pumpOffline(t);
      await book(t).change(
        (c) => c
            .putRecipient(
              const CaseRecipient(
                id: 'p',
                name: 'Bluebird',
                details: 'bluebird.example',
              ),
            )
            .put(
              const CaseEntry(
                id: 'a',
                kind: EntryKind.payment,
                minor: 50000,
                method: RecoveryMethod.zelle,
                recipientId: 'p',
              ),
            ),
      );
      await tapText(t, 'I already paid or shared something');
      await tapText(t, 'After the report');
      await tapText(t, 'Facts for a report form');
      expect(find.textContaining('Bluebird: bluebird.example'), findsOneWidget);
      expect(find.textContaining('STILL MISSING'), findsOneWidget);
      expect(w.outside.copied, isEmpty);
      await tapText(t, 'Copy this');
      expect(w.outside.copied.single, contains(r'Total sent: $500.'));
    });

    test('the PDF text has only letters the PDF can print', () {
      expect(pdfSafe('Bank’s “no” – 5€…'), 'Bank\'s "no" - 5?...');
    });
  });

  group('practice', () {
    testWidgets('the bank said no', (t) async {
      await story(t, 'The bank said no');
      expect(find.text('You can ask them to look again.'), findsOneWidget);
      expect(find.textContaining('treat it as unauthorized'), findsOneWidget);
    });

    testWidgets('the story can be read again by name', (t) async {
      await story(t, 'The withdrawal fee');
      await t.tap(find.text('Read the story: The withdrawal fee'));
      await t.pumpAndSettle();
      expect(find.textContaining('Pat sent'), findsOneWidget);
    });

    testWidgets('official numbers open, and only pretend to dial', (t) async {
      final w = await pumpOffline(t);
      await tapText(t, 'Practice');
      await tapText(t, 'Nothing set up');
      await tapText(t, 'Official numbers');
      expect(find.text('Not in practice'), findsNothing);
      await tap(t, find.textContaining('Social Security'));
      expect(find.textContaining('PRACTICE:'), findsOneWidget);
      expect(w.outside.opened, isEmpty);
    });
  });

  testWidgets('settings keep server boxes folded away', (t) async {
    await pumpOffline(t);
    await t.tap(find.byTooltip('Settings'));
    await t.pumpAndSettle();
    await scrollTo(t, find.text('For developers'));
    expect(
      find.text('Save second-opinion settings').hitTestable(),
      findsNothing,
    );
    await tapText(t, 'For developers');
    await scrollTo(t, find.text('Save second-opinion settings'));
    expect(
      find.text('Save second-opinion settings').hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('the new screens fit a small phone with large text', (t) async {
    for (final path in [
      ['I’m worried about someone', 'An investment or trading app'],
      ['I already paid or shared something', 'After the report'],
    ]) {
      await pumpOffline(t, size: const Size(360, 640), textScale: 2);
      for (final label in path) {
        await tapText(t, label);
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    }
  });
}
