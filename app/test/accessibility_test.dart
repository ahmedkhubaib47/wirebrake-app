import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wirebrake/app/theme.dart';
import 'package:wirebrake/core/storage/storage.dart';
import 'package:wirebrake/core/widgets/common.dart';
import 'package:wirebrake/features/home/home_screen.dart';

import 'helpers.dart';

Future<void> expectGuidelines(WidgetTester tester, String screen) async {
  await expectLater(
    tester,
    meetsGuideline(androidTapTargetGuideline),
    reason: '$screen: android tap targets',
  );
  await expectLater(
    tester,
    meetsGuideline(labeledTapTargetGuideline),
    reason: '$screen: labeled tap targets',
  );
  await expectLater(
    tester,
    meetsGuideline(textContrastGuideline),
    reason: '$screen: text contrast',
  );
}

void main() {
  testWidgets('home meets accessibility guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester);
    await expectGuidelines(tester, 'home');
    handle.dispose();
  });

  testWidgets('checker and verdict meet accessibility guidelines', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester);
    await tester.tap(find.text('Check a message'));
    await tester.pumpAndSettle();
    await expectGuidelines(tester, 'checker');
    await tester.enterText(
      find.byType(TextField).first,
      'Pay now with a gift card and do not tell anyone.',
    );
    await tester.tap(find.text('Check it now'));
    await tester.pumpAndSettle();
    await expectGuidelines(tester, 'verdict');
    handle.dispose();
  });

  testWidgets('brake meets accessibility guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester);
    await tester.tap(find.text("I'm about to pay someone"));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '5000');
    await tester.pump();
    await expectGuidelines(tester, 'brake');
    handle.dispose();
  });

  testWidgets('recovery meets accessibility guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester);
    await tester.tap(find.text('I already paid'));
    await tester.pumpAndSettle();
    await expectGuidelines(tester, 'recovery');
    handle.dispose();
  });

  testWidgets('settings meets accessibility guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await expectGuidelines(tester, 'settings');
    handle.dispose();
  });

  testWidgets('family, safe word, drills, conversation guidelines', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester);
    await scrollTo(tester, find.text('Check a whole conversation'));
    await tester.tap(find.text('Check a whole conversation'));
    await tester.pumpAndSettle();
    await expectGuidelines(tester, 'conversation');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await scrollTo(tester, find.text('Trusted contacts'));
    await tester.tap(find.text('Trusted contacts'));
    await tester.pumpAndSettle();
    await expectGuidelines(tester, 'family');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await scrollTo(tester, find.text('Practice drills'));
    await tester.tap(find.text('Practice drills'));
    await tester.pumpAndSettle();
    await expectGuidelines(tester, 'drills');
    handle.dispose();
  });

  test('elder mode theme: at least 18sp base and 56dp targets', () {
    final theme = buildTheme(elderMode: true);
    expect(theme.textTheme.bodyLarge!.fontSize, greaterThanOrEqualTo(18));
    final filledMin = theme.filledButtonTheme.style!.minimumSize!.resolve({});
    expect(filledMin!.height, greaterThanOrEqualTo(56));
    final outlinedMin = theme.outlinedButtonTheme.style!.minimumSize!.resolve(
      {},
    );
    expect(outlinedMin!.height, greaterThanOrEqualTo(56));
  });

  testWidgets('elder mode big buttons are at least 56dp tall', (tester) async {
    await pumpApp(tester, settings: const AppSettings(elderMode: true));
    final button = find.byType(BigButton).first;
    await scrollTo(tester, button);
    expect(tester.getSize(button).height, greaterThanOrEqualTo(56));
  });

  testWidgets('200% text scale: key screens do not overflow', (tester) async {
    await pumpApp(tester, textScale: 2, viewSize: const Size(420, 900));
    expect(tester.takeException(), isNull, reason: 'home at 200%');

    await scrollTo(tester, find.text('Check a message'));
    await tester.ensureVisible(find.text('Check a message'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check a message'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'checker at 200%');
    await tester.enterText(
      find.byType(TextField).first,
      'Pay now with a gift card and do not tell anyone.',
    );
    await scrollTo(tester, find.text('Check it now'));
    await tester.tap(find.text('Check it now'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'verdict at 200%');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await scrollTo(tester, find.text("I'm about to pay someone"));
    await tester.ensureVisible(find.text("I'm about to pay someone"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("I'm about to pay someone"));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'brake at 200%');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await scrollTo(tester, find.text('I already paid'));
    await tester.ensureVisible(find.text('I already paid'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I already paid'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'recovery at 200%');
  });

  testWidgets('reduced motion disables page transition animation', (
    tester,
  ) async {
    await pumpApp(tester, disableAnimations: true);
    final context = tester.element(find.byType(HomeScreen));
    final theme = Theme.of(context);
    final builders = theme.pageTransitionsTheme.builders.values;
    expect(
      builders.every((b) => b.runtimeType.toString().contains('NoAnimation')),
      isTrue,
    );
    // Navigation still works with animations disabled.
    await tester.tap(find.text('Check a message'));
    await tester.pumpAndSettle();
    expect(find.text('What would you like to check?'), findsOneWidget);
  });
}
