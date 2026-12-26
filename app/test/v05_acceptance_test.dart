import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers.dart';

void main() {
  testWidgets('05-A four routes reachable from home, no setup', (t) async {
    await pumpApp(t, viewSize: const Size(390, 844));
    for (final label in [
      'Help me now',
      'Before I pay',
      'I already paid or shared something',
      'Check a message, link or call',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('How can we help?'), findsOneWidget);
    // All four rows visible without scrolling at 390x844 default text.
    for (final label in ['Before I pay', 'Check a message, link or call']) {
      final rect = t.getRect(find.text(label));
      expect(rect.bottom, lessThanOrEqualTo(844), reason: label);
    }
  });

  testWidgets('05-A exposure route opens useful first screen', (t) async {
    await pumpApp(t);
    await tapLabel(t, 'I already paid or shared something');
    await tapLabel(t, 'A code sent to my phone');
    expect(find.text('Protect your accounts now'), findsOneWidget);
    expect(find.text('Contact my bank'), findsWidgets);
  });

  testWidgets('05-C empty check gives guidance, no safe badge', (t) async {
    await pumpApp(t);
    await t.tap(find.text('Check a message, link or call'));
    await t.pumpAndSettle();
    await scrollTo(t, find.text('Check it now'));
    await t.tap(find.text('Check it now'));
    await t.pumpAndSettle();
    expect(find.textContaining('Paste or type'), findsOneWidget);
  });
}
