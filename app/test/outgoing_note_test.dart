import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wirebrake/app/providers.dart';
import 'package:wirebrake/app/theme.dart';
import 'package:wirebrake/core/storage/storage.dart';
import 'package:wirebrake/features/trusted/second_look_screen.dart';

void main() {
  late List<String> notes;
  late List<Uri> launches;
  late Rect origin;

  Future<void> show(
    WidgetTester t, {
    List<TrustedContact> contacts = const [],
    bool fail = false,
    bool cancel = false,
    bool compact = false,
  }) async {
    notes = [];
    launches = [];
    SharedPreferences.setMockInitialValues({});
    final store = LocalStore(await SharedPreferences.getInstance());
    await store.saveContacts(contacts);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = compact
        ? const Size(360, 800)
        : const Size(800, 2900);
    addTearDown(t.view.reset);
    if (compact) {
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    }
    await t.pumpWidget(
      ProviderScope(
        overrides: [localStoreProvider.overrideWithValue(store)],
        child: MaterialApp(
          theme: buildTheme(elderMode: compact),
          home: SecondLookScreen(
            chooseApp: (note, rect) async {
              notes.add(note);
              origin = rect;
              if (fail) throw StateError('Simulated unavailable share sheet');
              return cancel
                  ? ShareResultStatus.dismissed
                  : ShareResultStatus.success;
            },
            openUri: (uri) async {
              launches.add(uri);
              return !fail;
            },
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label).first;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  const contacts = [
    TrustedContact(
      id: 'a',
      name: 'Pat',
      phone: '+12025550123',
      relationship: 'Friend',
    ),
    TrustedContact(
      id: 'b',
      name: 'Sam',
      phone: '+12025550124',
      relationship: 'Friend',
    ),
  ];

  testWidgets('No contacts needed. Only a confirmed, edited note leaves.', (
    t,
  ) async {
    await show(t);
    expect(notes, isEmpty);
    expect(launches, isEmpty);
    const note = 'Call me when you can. I need a second opinion.';
    await t.enterText(find.byType(TextField), note);
    await tap(t, 'Review and share');
    expect(
      find.descendant(of: find.byType(AlertDialog), matching: find.text(note)),
      findsOneWidget,
    );
    expect(notes, isEmpty);
    await tap(t, 'Cancel');
    expect(notes, isEmpty);
    await tap(t, 'Review and share');
    await tap(t, 'Choose app');
    expect(origin.isEmpty, isFalse);
    expect(notes, [note]);
    expect(launches, isEmpty);
    expect(find.textContaining('Did you reach someone?'), findsOneWidget);
  });

  testWidgets('An empty note never opens a chooser', (t) async {
    await show(t);
    await t.enterText(find.byType(TextField), '   ');
    await tap(t, 'Review and share');
    expect(find.text('Write a note first.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(notes, isEmpty);
    expect(launches, isEmpty);
  });

  testWidgets('Cancelling the native chooser does not imply delivery', (
    t,
  ) async {
    await show(t, cancel: true);
    await tap(t, 'Review and share');
    await tap(t, 'Choose app');
    expect(notes, ['Please call me on my usual number before I send money.']);
    expect(find.textContaining('Did you reach someone?'), findsNothing);
    expect(launches, isEmpty);
  });

  testWidgets('A share failure never starts a text or call', (t) async {
    await show(t, contacts: contacts, fail: true);
    await tap(t, 'Review and share');
    await tap(t, 'Choose app');
    expect(find.textContaining('Sharing couldn’t open'), findsOneWidget);
    expect(launches, isEmpty);
    expect(notes, hasLength(1));
  });

  testWidgets('Only selected number is revealed, SMS draft is previewed', (
    t,
  ) async {
    await show(t, contacts: contacts);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text(contacts.first.phone), findsNothing);
    await tap(t, 'Show number');
    expect(find.text(contacts.first.phone), findsOneWidget);
    expect(find.text(contacts.last.phone), findsNothing);
    const body = 'Please call me & Jo + Lee. #2';
    await t.enterText(find.byType(TextField), body);
    await tap(t, 'Ask for a call');
    expect(find.textContaining('Text Pat at'), findsOneWidget);
    expect(launches, isEmpty);
    await tap(t, 'Open Messages');
    expect(launches.single.scheme, 'sms');
    expect(launches.single.path, contacts.first.phone);
    expect(launches.single.queryParameters['body'], body);
    expect(notes, isEmpty);
  });

  testWidgets('SMS failure does not fall through to another app', (t) async {
    await show(t, contacts: contacts, fail: true);
    await tap(t, 'Ask for a call');
    await tap(t, 'Open Messages');
    expect(launches.single.scheme, 'sms');
    expect(notes, isEmpty);
    expect(find.textContaining('Couldn’t open that app'), findsOneWidget);
  });

  testWidgets('Large text on a narrow screen allows review and cancellation', (
    t,
  ) async {
    await show(t, compact: true);
    await tap(t, 'Review and share');
    await tap(t, 'Cancel');
    expect(t.takeException(), isNull);
    expect(notes, isEmpty);
  });
}
