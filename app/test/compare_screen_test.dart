import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wirebrake/app/theme.dart';
import 'package:wirebrake/features/compare/compare_screen.dart';

Future<void> _open(
  WidgetTester tester, {
  String earlier = '',
  String latest = '',
  double scale = 1,
}) async {
  tester.view.physicalSize = const Size(320, 680);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: buildTheme(elderMode: true),
        home: CompareScreen(earlier: earlier, latest: latest),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _press(WidgetTester tester, String label) async {
  final button = find.text(label);
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('reads plain text only after an explicit paste', (tester) async {
    var requests = 0;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method != 'Clipboard.getData') return null;
      requests++;
      return {'text': 'Example transfer'};
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await _open(tester, latest: 'New transfer');
    expect(requests, 0);
    expect(find.text('Paste new message'), findsNothing);
    await _press(tester, 'Paste earlier message');
    expect(requests, 1);
    expect(find.text('Example transfer'), findsOneWidget);
    expect(find.text('New transfer'), findsOneWidget);
    expect(find.text('Paste earlier message'), findsNothing);
  });

  testWidgets('requires two messages before comparison', (tester) async {
    await _open(tester, latest: r'Wire $300');
    await _press(tester, 'Compare messages');
    expect(find.text('Paste or type the message here.'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
  });

  testWidgets('comparison is explicit, redacted, editable and clearable', (
    tester,
  ) async {
    await _open(
      tester,
      earlier: r'Send $400 to ****1222',
      latest: r'Send $600 to ****1444',
      scale: 2,
    );
    expect(find.text('Payment details differ'), findsNothing);
    await _press(tester, 'Compare messages');
    expect(find.text('Payment details differ'), findsOneWidget);
    expect(find.text('Dollar amount differs.'), findsOneWidget);
    expect(find.text('Account ending differs.'), findsOneWidget);
    // Old and new are shown, never more than the last four digits.
    expect(find.text('Earlier: ending in 1222'), findsOneWidget);
    expect(find.text('New: ending in 1444'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(tester.takeException(), isNull);

    await _press(tester, 'Edit messages');
    expect(find.textContaining('1444'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear both messages'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1444'), findsNothing);
    expect(find.textContaining('1222'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('matching or unsupported data cannot grant permission to pay', (
    tester,
  ) async {
    await _open(tester, earlier: 'Good morning', latest: 'Hi');
    await _press(tester, 'Compare messages');
    expect(find.text('No clear change found'), findsOneWidget);
    expect(find.text('Pause before paying.'), findsOneWidget);
    expect(find.textContaining('do not prove'), findsOneWidget);
    expect(find.text('I already sent money'), findsOneWidget);
    expect(find.text('Ask for private help'), findsOneWidget);
  });
}
