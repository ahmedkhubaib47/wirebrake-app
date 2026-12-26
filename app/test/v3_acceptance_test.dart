import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wirebrake/core/widgets/common.dart';

import 'helpers.dart';

const _device = MethodChannel('com.wirebrake.app/device');

void _mockDevice(WidgetTester t, Map<String, Object?> answers) {
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    _device,
    (call) async => answers[call.method],
  );
  addTearDown(
    () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      _device,
      null,
    ),
  );
}

Future<void> _open(WidgetTester t, String row) async {
  await t.tap(find.text('More'));
  await t.pumpAndSettle();
  await scrollTo(t, find.text(row));
  await t.tap(find.text(row));
  await t.pumpAndSettle();
}

Future<void> _checkAs(WidgetTester t, String kind, String text) async {
  await t.tap(find.text('Check a message, link or call'));
  await t.pumpAndSettle();
  await t.tap(find.text(kind));
  await t.pumpAndSettle();
  await t.enterText(find.byType(TextField).first, text);
  await scrollTo(t, find.text('Check it now'));
  await t.tap(find.text('Check it now'));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('a real bank link is recognized', (t) async {
    await pumpApp(t);
    await _checkAs(t, 'Link', 'https://www.chase.com');
    expect(find.text('This is a real Chase address'), findsOneWidget);
    expect(find.text('Stop and verify'), findsNothing);
  });

  testWidgets('a fake bank link is stopped', (t) async {
    await pumpApp(t);
    await _checkAs(t, 'Link', 'http://chase-account-verify.com/login');
    expect(find.text('Stop and verify'), findsOneWidget);
    expect(find.text('This is not a real Chase address'), findsOneWidget);
  });

  testWidgets('an unknown number is not called safe', (t) async {
    await pumpApp(t);
    await _checkAs(t, 'Phone', '(404) 555-0123');
    expect(find.text('Not known'), findsOneWidget);
    expect(find.text('We know nothing about this number'), findsOneWidget);
  });

  testWidgets('words in the link box get a plain error', (t) async {
    await pumpApp(t);
    await _checkAs(t, 'Link', 'hello');
    expect(find.textContaining('does not look like a web'), findsOneWidget);
  });

  testWidgets('paying to withdraw is stopped for any platform', (t) async {
    await pumpApp(t);
    await _open(t, 'Check an investment or app');
    await t.enterText(find.byType(TextField).first, 'Golden Trade');
    await t.tap(find.widgetWithText(PickChip, 'Yes').first);
    await t.pumpAndSettle();
    await scrollTo(t, find.text('Check this platform'));
    await t.tap(find.text('Check this platform'));
    await t.pumpAndSettle();
    expect(find.text('Stop. Do not pay to get your money out'), findsOneWidget);
  });

  testWidgets('official numbers warn that caller ID can be faked', (t) async {
    await pumpApp(t);
    await _open(t, 'Official numbers');
    expect(find.textContaining('(800) 772-1213'), findsOneWidget);
    expect(find.textContaining('caller ID can be faked'), findsOneWidget);
  });

  testWidgets('phone protection lists screen-control apps', (t) async {
    _mockDevice(t, {
      'callWarnings': 'off',
      'remoteControl': {
        'apps': [
          {'package': 'com.anydesk.anydeskandroid', 'label': 'AnyDesk'},
        ],
        'accessibility': <Object>[],
      },
    });
    await pumpApp(t);
    await _open(t, 'Phone protection');
    expect(find.textContaining('AnyDesk'), findsOneWidget);
    expect(find.text('Turn on call warnings'), findsOneWidget);
    // No signing key in a test build, so no update button.
    expect(find.text('Update safety lists'), findsNothing);
  });

  testWidgets('phone protection works with no native side', (t) async {
    // Every device question answers null, which is what DeviceService
    // returns when there is no native side (MissingPluginException on
    // a real phone). Without a handler the test channel never answers
    // at all, so the screen would sit on "Checking..." forever; that
    // hang is a test-environment artifact, not the phone behavior.
    _mockDevice(t, const {});
    await pumpApp(t);
    await _open(t, 'Phone protection');
    expect(
      find.text('This check is not available on this phone.'),
      findsOneWidget,
    );
    expect(
      find.text('Not available on this phone. It needs Android 10 or newer.'),
      findsOneWidget,
    );
    expect(find.text('Checking...'), findsNothing);
  });

  testWidgets('the brake says to hang up during a call', (t) async {
    _mockDevice(t, {'onCall': true});
    await pumpApp(t);
    await openBrake(t);
    expect(find.text('You are on a call right now'), findsOneWidget);
  });

  testWidgets('a Spanish message gets a Spanish answer', (t) async {
    await pumpApp(t);
    await t.tap(find.text('Check a message, link or call'));
    await t.pumpAndSettle();
    await t.enterText(
      find.byType(TextField).first,
      'Abuela, necesito dinero hoy, no le digas a mi papá',
    );
    await scrollTo(t, find.text('Check it now'));
    await t.tap(find.text('Check it now'));
    await t.pumpAndSettle();
    expect(find.text('En español'), findsOneWidget);
  });

  for (final row in [
    'Check an investment or app',
    'Official numbers',
    'Phone protection',
  ]) {
    testWidgets('$row fits a small phone with large text', (t) async {
      await pumpApp(t, viewSize: const Size(360, 720), textScale: 2);
      await _open(t, row);
      expect(t.takeException(), isNull);
    });
  }
}
