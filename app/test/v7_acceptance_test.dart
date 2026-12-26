// WireBrake 7.0: Talk to WireBrake, the offline guide.
//
// The checker throws and there is no network in every test here, because
// the guide needs neither.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wirebrake/app/app.dart';
import 'package:wirebrake/app/providers.dart';
import 'package:wirebrake/core/storage/storage.dart';
import 'package:wirebrake/features/guide/guide_screen.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import 'v5_acceptance_test.dart';

const _people = [
  TrustedContact(
    id: 'p1',
    name: 'Ana',
    phone: '404-555-0101',
    relationship: 'daughter',
  ),
  TrustedContact(
    id: 'p2',
    name: 'Sam',
    phone: '404-555-0102',
    relationship: 'friend',
  ),
];

final _input = find.byKey(const Key('guide-input'));

Future<void> write(WidgetTester t, String text) async {
  // Letter by letter, the way a person types.
  for (var i = 20; i < text.length; i += 20) {
    await t.enterText(_input, text.substring(0, i));
  }
  await t.enterText(_input, text);
  await t.tap(find.byTooltip('Send to the guide'));
  await t.pumpAndSettle();
}

Future<World> guide(
  WidgetTester t, {
  bool saved = true,
  bool opens = true,
  bool notifications = true,
  Size size = const Size(412, 915),
  double textScale = 1,
}) async {
  final w = await pumpOffline(
    t,
    opens: opens,
    notifications: notifications,
    size: size,
    textScale: textScale,
  );
  if (saved) {
    final app = ProviderScope.containerOf(t.element(find.byType(WireBrakeApp)));
    for (final p in _people) {
      await app.read(contactsProvider.notifier).add(p);
    }
    await app
        .read(banksProvider.notifier)
        .add(
          SavedBank(
            id: 'b1',
            name: 'Example Bank',
            phone: '4045550142',
            savedAt: DateTime(2026),
          ),
        );
    await t.pumpAndSettle();
  }
  await tapText(t, 'Talk to WireBrake');
  return w;
}

void main() {
  testWidgets('pressure to payment, script, call, and what happened', (
    t,
  ) async {
    final w = await guide(t);
    expect(
      find.text(
        'Tell me what happened in a few words. You can also choose below.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Please leave out passwords, codes and account numbers.'),
      findsOneWidget,
    );
    await write(t, 'Someone from my bank wants me to move my savings.');
    expect(
      find.textContaining('Has any money already gone out?'),
      findsOneWidget,
    );
    await write(t, 'Yes, I sent \$800.');
    await tapText(t, 'Zelle');
    expect(find.text('Contact your bank or credit union now.'), findsOneWidget);
    await write(t, 'What do I say?');
    expect(find.textContaining('someone misled me'), findsWidgets);
    await write(t, 'Call them.');
    expect(w.outside.opened, isEmpty);
    expect(find.text('Example Bank'), findsOneWidget);
    expect(find.text('(•••) •••-0142'), findsOneWidget);
    expect(find.textContaining('404'), findsNothing);
    await tapText(t, 'Open my phone');
    expect(w.outside.opened.single.toString(), 'tel:4045550142');
    expect(find.text('Did you reach anyone?'), findsOneWidget);
    await write(t, 'No. Text my daughter.');
    expect(find.text('Ana (daughter)'), findsOneWidget);
    expect(w.outside.opened, hasLength(1));
    await write(t, 'Actually it was Venmo.');
    expect(find.text('Open my texting app'), findsNothing);
    expect(find.textContaining('payment app now'), findsOneWidget);
    // Nothing was stored.
    expect(bookState(t).saved, isEmpty);
    expect(bookState(t).current, isNull);
    expect(await w.vault.read('cases_v5'), isNull);
  });

  testWidgets('a text can be changed, and only opens when pressed', (t) async {
    final w = await guide(t);
    await write(t, 'text my daughter');
    final draft = find.widgetWithText(TextField, 'Your text');
    expect(t.widget<TextField>(draft).controller!.text, isNot(contains(r'$')));
    await t.enterText(draft, 'Call me please');
    await tapText(t, 'Open my texting app');
    expect(w.outside.opened.single.scheme, 'sms');
    expect(w.outside.opened.single.path, '4045550101');
    expect(w.outside.opened.single.queryParameters['body'], 'Call me please');
    expect(
      find.textContaining('can’t see whether you sent it'),
      findsOneWidget,
    );
    expect(find.text('Open my texting app'), findsNothing);
  });

  testWidgets('yes, an old preview, and a stranger’s number open nothing', (
    t,
  ) async {
    final w = await guide(t);
    await write(t, 'yes');
    await write(t, 'call my bank');
    await write(t, 'yes');
    expect(find.textContaining('I can’t press it for you'), findsOneWidget);
    await write(t, 'stop');
    expect(find.text('Open my phone'), findsNothing);
    await write(t, 'the message says call this number 404-555-0199');
    await write(t, 'call 404-555-0199');
    expect(find.text('Open my phone'), findsNothing);
    expect(find.textContaining('0199'), findsNothing);
    expect(w.outside.opened, isEmpty);
  });

  testWidgets('a number that changed after the preview is not dialed', (
    t,
  ) async {
    expect(dialable('404-555-0101'), '4045550101');
    expect(dialable('+44 20 7946 0958'), '+442079460958');
    for (final bad in [
      '*72 4045550101',
      '911',
      '40455',
      '404-555-0101 x5',
      '4045550101;ext=1',
      'tel:4045550101',
      '',
    ]) {
      expect(dialable(bad), isNull, reason: bad);
    }
    expect(maskPhone('(404) 555-0101'), '(•••) •••-0101');
  });

  testWidgets('pasted words ask whose they are', (t) async {
    await guide(t);
    await t.enterText(
      _input,
      'URGENT: call this number now and pay \$500 with a gift card or else',
    );
    await t.tap(find.byTooltip('Send to the guide'));
    await t.pumpAndSettle();
    expect(
      find.text('Is that a message you got, or your own words?'),
      findsOneWidget,
    );
    await tapText(t, 'A message I got');
    expect(find.textContaining('Don’t call, text or tap'), findsOneWidget);
    expect(find.text('What I understood'), findsNothing);
    await tapText(t, 'Check the message');
    expect(
      t.widget<TextField>(find.byType(TextField).first).controller!.text,
      contains('URGENT'),
    );
  });

  testWidgets('danger puts 988 or 911 first', (t) async {
    final w = await guide(t);
    await write(t, 'I sent \$800 with zelle');
    await write(t, 'I lost everything and I want to die');
    expect(find.textContaining('call 911'), findsOneWidget);
    expect(find.text('What I understood'), findsNothing);
    await tapText(t, 'Text 988 instead');
    expect(w.outside.opened.single.toString(), 'sms:988');
    await write(t, 'he is at my door');
    await tapText(t, 'Open my phone to call 911');
    expect(w.outside.opened.last.toString(), 'tel:911');
  });

  testWidgets('without a dialer the words stay on screen', (t) async {
    await guide(t, opens: false);
    await write(t, 'I sent \$90 with zelle');
    await write(t, 'call my bank');
    await tapText(t, 'Open my phone');
    expect(find.textContaining('didn’t open'), findsOneWidget);
    expect(find.text('Did you reach anyone?'), findsNothing);
    expect(find.textContaining('I sent a Zelle payment'), findsOneWidget);
  });

  testWidgets('nothing saved still leads somewhere', (t) async {
    final w = await guide(t, saved: false);
    await write(t, 'call my bank');
    expect(find.textContaining('Turn over your bank card'), findsOneWidget);
    await tapText(t, 'I have it. Open my phone');
    await tapText(t, 'Open the keypad');
    expect(w.outside.opened.single.toString(), 'tel:');
  });

  testWidgets('saving is a choice, and shows what is kept', (t) async {
    final w = await guide(t);
    await write(t, 'I sent \$800 with zelle, my name is Dee');
    await write(t, 'save this');
    expect(find.textContaining('What you typed is not saved'), findsOneWidget);
    expect(await w.vault.read('cases_v5'), isNull);
    await tapText(t, 'Save on this phone');
    final kept = (await w.vault.read('cases_v5'))!;
    expect(kept, contains('80000'));
    expect(kept, isNot(contains('Dee')));
    // Later corrections reach the saved case.
    await write(t, 'actually it was \$900');
    expect(await w.vault.read('cases_v5'), contains('90000'));
  });

  testWidgets('a case is only used after a yes', (t) async {
    await guide(t);
    await write(t, 'I sent \$800 with zelle');
    await write(t, 'save this');
    await tapText(t, 'Save on this phone');
    await back(t);
    await tapText(t, 'Talk to WireBrake');
    expect(find.textContaining(r'$800'), findsNothing);
    await back(t);
    await tapText(t, 'Before I pay');
    await tapText(t, 'Talk it through');
    expect(
      find.textContaining('Do you want to continue with it?'),
      findsOneWidget,
    );
    await tapText(t, 'No, start fresh');
    expect(find.textContaining(r'$800'), findsNothing);
  });

  testWidgets('another unsaved case is not dropped silently', (t) async {
    await guide(t);
    await book(t).change((c) => c.copyWith(reason: DemandReason.withdraw));
    final other = bookState(t).current!.id;
    await write(t, 'I sent \$800 with zelle');
    await tapText(t, 'More steps');
    expect(find.text('Replace the other facts?'), findsOneWidget);
    await tapText(t, 'Keep the other one');
    expect(bookState(t).current!.id, other);
    await tapText(t, 'More steps');
    await tapText(t, 'Use this talk');
    expect(bookState(t).current!.payments.single.minor, 80000);
    expect(bookState(t).saved, isEmpty);
  });

  testWidgets('a reminder says what it will show, and can be cancelled', (
    t,
  ) async {
    final w = await guide(t);
    await write(t, 'remind me tomorrow');
    expect(w.phone.asked('setReminder'), isEmpty);
    await tapText(t, 'Set the reminder');
    expect(w.phone.asked('setReminder'), hasLength(1));
    await write(t, 'cancel the reminder');
    expect(w.phone.asked('cancelReminder'), hasLength(1));
    expect(find.text('I cancelled the reminder.'), findsOneWidget);
  });

  testWidgets('with notifications off it says so', (t) async {
    await guide(t, notifications: false);
    await write(t, 'remind me tomorrow');
    await tapText(t, 'Set the reminder');
    expect(find.textContaining('Notifications are off'), findsOneWidget);
  });

  testWidgets('start over leaves nothing on screen', (t) async {
    await guide(t);
    await write(t, 'I sent \$800 with zelle');
    await tapText(t, 'Start over');
    expect(find.textContaining(r'$800'), findsNothing);
    expect(find.text('What I understood'), findsNothing);
  });

  testWidgets('codes never appear on screen', (t) async {
    await guide(t);
    await write(t, 'my code is 482913 and my card is 4111 1111 1111 1111');
    expect(find.textContaining('482913'), findsNothing);
    expect(find.textContaining('1111'), findsNothing);
    expect(find.textContaining('I hid'), findsOneWidget);
  });

  testWidgets('the screen is private, and the keyboard learns nothing', (
    t,
  ) async {
    final w = await guide(t);
    expect(w.phone.calls.map((c) => c.method), contains('secureScreen'));
    final field = t.widget<TextField>(_input);
    expect(field.autocorrect, isFalse);
    expect(field.enableSuggestions, isFalse);
    expect(field.enableIMEPersonalizedLearning, isFalse);
  });

  testWidgets('help, the private card and hide are on every turn', (t) async {
    await guide(t);
    for (final text in ['I sent \$800', 'zelle', 'call my bank', 'blah']) {
      for (final label in ['Help me now', 'Private card', 'Hide']) {
        expect(find.text(label), findsWidgets, reason: '$text: $label');
      }
      await write(t, text);
    }
    await t.tap(find.text('Private card'));
    await t.pumpAndSettle();
    expect(find.textContaining('speak with you privately'), findsOneWidget);
    // This card has no back arrow; the phone's own back works.
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    // Leaving cancels the preview.
    expect(find.text('Open my phone'), findsNothing);
  });

  testWidgets('largest text on a small phone', (t) async {
    await guide(t, size: const Size(320, 640), textScale: 2);
    await write(t, 'I sent \$800');
    await tapText(t, 'Zelle');
    await write(t, 'text my daughter');
    expect(t.takeException(), isNull);
    expect(find.text('Open my texting app'), findsOneWidget);
  });

  testWidgets('practice opens nothing real', (t) async {
    final w = await pumpOffline(t);
    await tapText(t, 'Practice');
    await tapText(t, 'Talk it through');
    await write(t, 'I sent \$800 with zelle');
    await write(t, 'call my bank');
    expect(find.text('First Example Bank'), findsOneWidget);
    await tapText(t, 'Open my phone');
    expect(find.textContaining('PRACTICE:'), findsOneWidget);
    await tapText(t, 'Back to practice');
    expect(find.text('Did you reach anyone?'), findsOneWidget);
    expect(w.outside.opened, isEmpty);
    expect(bookState(t).current, isNull);
  });
}
