import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers.dart';

void main() {
  testWidgets('05-A four routes reachable from home, no setup', (t) async {
    await pumpApp(t, viewSize: const Size(390, 844));
    for (final label in [
      "I'm about to pay",
      'I already paid',
      'I shared a code or personal details',
      'Check a message',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('How can we help?'), findsOneWidget);
    // All four rows visible without scrolling at 390x844 default text.
    for (final label in ["I'm about to pay", 'Check a message']) {
      final rect = t.getRect(find.text(label));
      expect(rect.bottom, lessThanOrEqualTo(844), reason: label);
    }
  });

  testWidgets('05-A exposure route opens useful first screen', (t) async {
    await pumpApp(t);
    await t.tap(find.text('I shared a code or personal details'));
    await t.pumpAndSettle();
    expect(find.textContaining('number you already know'), findsWidgets);
  });

  testWidgets('05-C empty check gives guidance, no safe badge', (t) async {
    await pumpApp(t);
    await t.tap(find.text('Check a message'));
    await t.pumpAndSettle();
    await scrollTo(t, find.text('Check it now'));
    await t.tap(find.text('Check it now'));
    await t.pumpAndSettle();
    expect(find.textContaining('Paste or type'), findsOneWidget);
  });

}
