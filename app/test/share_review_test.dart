import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wirebrake/features/checker/checker_screen.dart';
import 'helpers.dart';

void main() {
  testWidgets('Uncertainty is visible and a supplied number triggers a pause', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text("I'm about to pay"));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text('A few quick questions'));
    final unsure = find.widgetWithText(ChoiceChip, 'Unsure').first;
    await tester.tap(unsure);
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(unsure).selected, isTrue);
    final yes = find.widgetWithText(ChoiceChip, 'Yes').at(4);
    await tester.ensureVisible(yes);
    await tester.tap(yes);
    await tester.pumpAndSettle();
    expect(find.textContaining('Pause. A number or link'), findsOneWidget);
    await scrollTo(tester, find.textContaining('Level 2'));
    expect(find.textContaining('Level 2: cooling-off time'), findsOneWidget);
  });
  const channel = MethodChannel('com.wirebrake.app/share');
  const secret = 'Buy gift cards for Alice 7842';
  testWidgets(
    'Cold share stays out of URLs, resists replacement and can be discarded',
    (tester) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async => secret);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await pumpApp(tester);
      expect(find.text(secret), findsOneWidget);
      final context = tester.element(find.byType(CheckerScreen));
      expect(GoRouterState.of(context).uri.toString(), '/checker');
      await incoming(tester, 'replacement');
      expect(find.text(secret), findsOneWidget);
      expect(find.text('replacement'), findsNothing);
      await tester.tap(find.text('Discard shared text'));
      await tester.pumpAndSettle();
      expect(find.text('How can we help?'), findsOneWidget);
      expect(find.text(secret), findsNothing);
    },
  );
  testWidgets('A neutral follow-up cannot erase an earlier warning', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (_) async => null,
    );
    await pumpApp(tester);
    await incoming(tester, '   ');
    expect(find.byType(CheckerScreen), findsNothing);
    await incoming(tester, secret);
    await tester.tap(find.text('Check it now'));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text('Check a follow-up'));
    await tester.tap(find.text('Check a follow-up'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).first,
      'Thanks for your help',
    );
    await tester.tap(find.text('Check it now'));
    await tester.pumpAndSettle();
    expect(find.text('Keep the earlier warning in mind'), findsOneWidget);
  });
}

Future<void> incoming(WidgetTester tester, String text) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'com.wirebrake.app/share',
    const StandardMethodCodec().encodeMethodCall(
      MethodCall('onSharedText', text),
    ),
    (_) {},
  );
  await tester.pumpAndSettle();
}
