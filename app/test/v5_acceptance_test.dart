// WireBrake 5.0: the financial scam journey, end to end.
//
// Every test here runs with a checker that throws and no network, because
// the journey must not need either.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wirebrake/app/app.dart';
import 'package:wirebrake/app/providers.dart';
import 'package:wirebrake/core/services/device_service.dart';
import 'package:wirebrake/core/services/outside.dart';
import 'package:wirebrake/core/storage/storage.dart';
import 'package:wirebrake/features/cases/case_book.dart';
import 'package:wirebrake/features/practice/practice_screen.dart';
import 'package:wirebrake/features/practice/practice_world.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import 'helpers.dart';

class FakeOutside extends Outside {
  FakeOutside({this.opens = true});

  final bool opens;
  final opened = <Uri>[];
  final copied = <String>[];
  final shared = <String>[];

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return opens;
  }

  @override
  Future<void> copy(String text) async => copied.add(text);

  @override
  Future<void> shareText(String text, {String? subject}) async =>
      shared.add(text);
}

/// Records what the phone was asked to do.
class FakePhone extends MethodChannel {
  FakePhone({this.notifications = true, this.call = false})
    : super('test.wirebrake/phone');

  final bool notifications;
  final bool call;
  final calls = <MethodCall>[];

  @override
  Future<T?> invokeMethod<T>(String method, [Object? arguments]) async {
    calls.add(MethodCall(method, arguments));
    return switch (method) {
          'setReminder' => notifications,
          'onCall' => call,
          _ => null,
        }
        as T?;
  }

  Iterable<Object?> asked(String method) =>
      calls.where((c) => c.method == method).map((c) => c.arguments);
}

typedef World = ({MemoryVault vault, FakeOutside outside, FakePhone phone});

Future<World> pumpOffline(
  WidgetTester tester, {
  Map<String, String> vaultSeed = const {},
  Size size = const Size(1200, 3600),
  double textScale = 1,
  bool notifications = true,
  bool opens = true,
}) async {
  final outside = FakeOutside(opens: opens);
  final phone = FakePhone(notifications: notifications);
  final vault = await pumpApp(
    tester,
    vaultSeed: vaultSeed,
    viewSize: size,
    textScale: textScale,
    overrides: [
      engineProvider.overrideWithValue(NoEngine()),
      outsideProvider.overrideWithValue(outside),
      deviceServiceProvider.overrideWithValue(DeviceService(phone)),
    ],
  );
  return (vault: vault, outside: outside, phone: phone);
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await scrollTo(tester, finder);
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) =>
    tap(tester, find.text(text));

Future<void> type(WidgetTester tester, String label, String text) async {
  final field = find.widgetWithText(TextField, label);
  await scrollTo(tester, field);
  await tester.enterText(field, text);
  await tester.pumpAndSettle();
}

Future<void> back(WidgetTester tester) async {
  await tester.pageBack();
  await tester.pumpAndSettle();
}

CaseBook book(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(WireBrakeApp)),
).read(caseBookProvider.notifier);

CaseBookState bookState(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(WireBrakeApp)),
).read(caseBookProvider);

void main() {
  const stop = 'Don’t send another payment to unlock your money.';

  group('home', () {
    testWidgets('has four actions and no case until one is saved', (t) async {
      await pumpOffline(t);
      for (final label in [
        'Help me now',
        'Before I pay',
        'I already paid or shared something',
        'Check a message, link or call',
        'People I trust',
        'Practice',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('Continue a saved case'), findsNothing);
    });

    testWidgets('one tap to instructions, two to the private card', (t) async {
      await pumpOffline(t);
      await tapText(t, 'Help me now');
      expect(
        find.textContaining('Keep your money where it is.'),
        findsOneWidget,
      );
      expect(find.text('I already paid'), findsOneWidget);
      await tapText(t, 'Show bank staff');
      expect(
        find.text(
          'Could I speak with you privately before I make this payment?',
        ),
        findsOneWidget,
      );
    });

    testWidgets('the most urgent choices show on a small phone, large text', (
      t,
    ) async {
      await pumpOffline(t, size: const Size(360, 720), textScale: 2);
      for (final label in ['Help me now', 'Before I pay']) {
        final box = t.getRect(find.text(label));
        expect(box.bottom, lessThan(720), reason: label);
      }
      expect(t.takeException(), isNull);
    });
  });

  testWidgets('the whole demo journey, with every checker off', (t) async {
    final w = await pumpOffline(t);
    await tapText(t, 'Help me now');
    await tapText(t, 'They want more money');
    for (final reason in DemandReason.values) {
      expect(find.text(reason.label), findsOneWidget);
    }
    // Help comes from one tap, before any amount.
    await tapText(t, 'To get my money out');
    expect(find.text(stop), findsOneWidget);
    expect(find.text('Get help with money already sent'), findsOneWidget);

    await tapText(t, 'Add amounts (optional)');
    await type(t, 'They want now', '150');
    await type(t, 'You sent before, in total', '1,000');
    await tapText(t, 'Show the total');
    expect(
      find.text(
        'You’ve sent \$1,000 so far. They’re asking for another \$150 to '
        'release your money. Paying again would bring the total to \$1,150.',
      ),
      findsOneWidget,
    );

    // No number saved: how to find it, and what to say.
    await tapText(t, 'Contact my bank');
    expect(find.textContaining('Turn over your bank card.'), findsOneWidget);
    expect(find.textContaining('before I can take my money out'), findsNothing);
    await type(t, 'Type the number you found', '404 555 0142');
    await tapText(t, 'Open the dialer with this');
    expect(w.outside.opened.single.toString(), 'tel:4045550142');

    // Opening the dialer is not a call.
    expect(find.text('What happened?'), findsOneWidget);
    await tapText(t, 'I couldn’t get through');
    expect(find.text('What happened?'), findsNothing);
    expect(find.text('Another way'), findsOneWidget);
    expect(
      bookState(t).current!.contacts.single.outcome,
      ContactOutcome.noAnswer,
    );

    // Nothing was stored on the way.
    expect(await w.vault.read('cases_v5'), isNull);
    await tapText(t, 'Save this case');
    expect(await w.vault.read('cases_v5'), contains('100000'));
    await back(t);
    await back(t);
    await back(t);

    // Home says a case exists and nothing about it.
    expect(find.textContaining('1,000'), findsNothing);
    await tapText(t, 'Continue a saved case');
    expect(find.text('Try another way to reach them'), findsOneWidget);
    await tapText(t, 'Continue');

    // A new fee is a request. It is not counted as paid.
    await tapText(t, 'Add a new request');
    await t.enterText(find.widgetWithText(TextField, 'Amount'), '75');
    await tapText(t, 'Save');
    expect(find.textContaining('You’ve sent \$1,000 so far.'), findsOneWidget);
    expect(find.textContaining('another \$225'), findsOneWidget);
  });

  group('release test: four things with everything off', () {
    testWidgets('interrupt a payment decision', (t) async {
      final w = await pumpOffline(t);
      await tapText(t, 'Before I pay');
      await tapText(t, 'I’ll wait');
      await tapText(t, 'Tomorrow at 10 AM');
      expect(find.textContaining('Waiting until'), findsOneWidget);
      final asked = w.phone.asked('setReminder').single! as Map;
      final at = DateTime.fromMillisecondsSinceEpoch(asked['at'] as int);
      expect(at.hour, 10);
      expect(at.isAfter(DateTime.now()), isTrue);
      await tapText(t, 'Cancel the wait');
      expect(w.phone.asked('cancelReminder'), isNotEmpty);
      expect(find.text('Tomorrow at 10 AM'), findsOneWidget);
    });

    testWidgets('check with someone independently', (t) async {
      final w = await pumpOffline(t);
      await tapText(t, 'Help me now');
      await tapText(t, 'Contact my bank');
      expect(
        find.textContaining('Someone claiming to be from your bank'),
        findsOneWidget,
      );
      // A number that can't be a bank is not dialed.
      await type(t, 'Type the number you found', '123');
      await tapText(t, 'Open the dialer with this');
      expect(w.outside.opened, isEmpty);
    });

    testWidgets('ask privately for help, then hide', (t) async {
      final w = await pumpOffline(t);
      await tapText(t, 'Help me now');
      await tapText(t, 'Show bank staff');
      expect(find.text('Please don’t read this aloud.'), findsOneWidget);
      expect(w.phone.asked('secureScreen').last, {'on': true});
      await tapText(t, 'For bank or store staff');
      expect(
        find.textContaining('Is anyone telling you what to say today?'),
        findsOneWidget,
      );
      await back(t);
      await tapText(t, 'Hide');
      expect(find.textContaining('payment'), findsNothing);
      expect(find.textContaining('WireBrake'), findsNothing);
      await tapText(t, 'Go back');
      expect(find.text('Help me now'), findsWidgets);
    });

    testWidgets('start the right recovery action', (t) async {
      await pumpOffline(t);
      await tapText(t, 'I already paid or shared something');
      await tapText(t, 'Gift cards');
      expect(
        find.text(recoveryRoute(RecoveryMethod.giftCard).who),
        findsWidgets,
      );
      // More than one method, and something shared.
      await tapText(t, 'Zelle');
      expect(find.text('Contact my bank'), findsWidgets);
      await tapText(t, SharedThing.code.label);
      expect(find.text('Protect your accounts now'), findsOneWidget);
      expect(find.text('Don’t pay to get money back'), findsOneWidget);
    });
  });

  testWidgets('a message check that fails still leads somewhere', (t) async {
    await pumpOffline(t);
    await tapText(t, 'Check a message, link or call');
    await type(t, 'Paste it here', 'Pay the release fee');
    await tapText(t, 'Check it now');
    expect(find.text('This check didn’t work.'), findsOneWidget);
    expect(
      find.text(
        'I can’t confirm who sent this. If money is involved, check another '
        'way.',
      ),
      findsOneWidget,
    );
    expect(find.text('Low risk'), findsNothing);
  });

  testWidgets('a family text keeps the details out unless asked', (t) async {
    final w = await pumpOffline(t);
    ProviderScope.containerOf(t.element(find.byType(WireBrakeApp)))
        .read(contactsProvider.notifier)
        .add(
          const TrustedContact(
            id: '1',
            name: 'Maria',
            relationship: 'daughter',
            phone: '404-555-0101',
          ),
        );
    await t.pumpAndSettle();
    await tapText(t, 'Help me now');
    await tapText(t, 'Ask someone I trust');
    await tapText(t, 'Text Maria');
    expect(
      w.outside.opened.single.queryParameters['body'],
      'Someone is asking me to send money. Please call me on the number you '
      'already have for me.',
    );
    // An answer from family is never permission.
    await tapText(t, 'We talked');
    expect(
      find.textContaining('doesn’t show that the request is real'),
      findsOneWidget,
    );
  });

  testWidgets('waiting never becomes a yes, and works without notices', (
    t,
  ) async {
    await pumpOffline(t, notifications: false);
    await tapText(t, 'Before I pay');
    await tapText(t, 'I’ll wait');
    await tapText(t, 'In 3 hours');
    expect(find.textContaining('Notifications are off'), findsOneWidget);
    expect(find.text('Get help with money already sent'), findsOneWidget);
    await book(t).change(
      (c) => c.copyWith(
        wait: WaitPlan(
          until: DateTime.now().subtract(const Duration(minutes: 1)),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('What did you learn?'), findsOneWidget);
    expect(find.textContaining('doesn’t show'), findsOneWidget);
  });

  testWidgets('an expected payment finishes without a warning', (t) async {
    await pumpOffline(t);
    await tapText(t, 'Before I pay');
    await tapText(t, 'Review a payment');
    await tapText(t, 'None of these is happening');
    await type(t, 'Amount in dollars', '900');
    expect(find.text('Level 0: a note'), findsOneWidget);
    expect(find.text('Ten-minute cooling-off'), findsNothing);
  });

  group('the case', () {
    Future<void> openCase(WidgetTester t, CaseFile c) async {
      await book(t).change((_) => c);
      await tapText(t, 'Before I pay');
      await tapText(t, 'See what I’ve sent');
    }

    CaseFile seed(String id) =>
        practiceScenarios.firstWhere((s) => s.id == id).seed!();

    testWidgets('keeps returned and disputed money apart', (t) async {
      await pumpOffline(t);
      await openCase(t, seed('partial_return'));
      expect(find.textContaining('\$800 has not.'), findsOneWidget);
      await tapText(t, 'I disputed this');
      expect(
        find.textContaining('That is not the same as returned.'),
        findsOneWidget,
      );
      expect(find.textContaining('\$800 has not.'), findsOneWidget);
    });

    testWidgets('paying a request moves it once, and can be undone', (t) async {
      await pumpOffline(t);
      await openCase(t, seed('withdrawal_fee'));
      await tapText(t, 'I paid this');
      expect(
        find.textContaining('You’ve sent \$1,150 so far.'),
        findsOneWidget,
      );
      await tapText(t, 'Undo');
      expect(
        find.textContaining('You’ve sent \$1,000 so far.'),
        findsOneWidget,
      );
    });

    testWidgets('people with one name stay two people', (t) async {
      await pumpOffline(t);
      await openCase(t, seed('same_name'));
      expect(find.text('1. Chris Lee'), findsOneWidget);
      expect(find.text('2. Chris Lee'), findsOneWidget);
      expect(find.textContaining('You’ve sent €100 so far.'), findsOneWidget);
    });

    testWidgets('a new person needs the user to link them', (t) async {
      await pumpOffline(t);
      await openCase(t, seed('withdrawal_fee'));
      await tapText(t, 'Add a person or company');
      expect(
        find.text('Did the same person send you to them?'),
        findsOneWidget,
      );
      await tapText(t, 'No, or not sure');
      expect(bookState(t).current!.recipients, isEmpty);
    });

    testWidgets('a summary shows itself first and hides names', (t) async {
      final w = await pumpOffline(t);
      await openCase(t, seed('same_name'));
      await tapText(t, 'Make a summary to share');
      expect(find.textContaining('Chris Lee'), findsNothing);
      await tapText(t, 'Copy this');
      expect(w.outside.copied.single, isNot(contains('Chris Lee')));
      await tapText(t, 'Add names');
      expect(find.textContaining('Chris Lee'), findsWidgets);
    });

    testWidgets('deleting removes it and its reminder', (t) async {
      final w = await pumpOffline(t);
      await openCase(t, seed('withdrawal_fee'));
      await tapText(t, 'Save this case');
      await tapText(t, 'Delete this case');
      await tapText(t, 'Delete');
      expect(await w.vault.read('cases_v5'), isNot(contains('practice-')));
      expect(w.phone.asked('cancelReminder').single, {
        'id': 'practice-withdrawal_fee',
      });
      // PDFs made for sharing go too.
      expect(w.phone.asked('clearShared'), isNotEmpty);
      expect(find.text('Continue a saved case'), findsNothing);
    });

    testWidgets('leaving unsaved keeps nothing', (t) async {
      final w = await pumpOffline(t);
      await openCase(t, seed('withdrawal_fee'));
      await tapText(t, 'Leave without saving');
      await tapText(t, 'Leave');
      expect(await w.vault.read('cases_v5'), isNull);
      expect(bookState(t).current, isNull);
    });
  });

  group('storage', () {
    Future<(ProviderContainer, MemoryVault)> open(
      Map<String, String> seed, {
      Map<String, Object> prefs = const {},
    }) async {
      SharedPreferences.setMockInitialValues(prefs);
      final vault = MemoryVault(seed);
      final container = ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(
            LocalStore(await SharedPreferences.getInstance()),
          ),
          vaultProvider.overrideWithValue(vault),
          deviceServiceProvider.overrideWithValue(DeviceService(FakePhone())),
        ],
      );
      addTearDown(container.dispose);
      await container.read(caseBookProvider.notifier).start();
      return (container, vault);
    }

    test(
      'money lists, messages and recovery steps from 4.0 move over once',
      () async {
        final track = {
          'id': 't1',
          'name': 'Bluebird',
          'payments': [
            {'amount': 200.0, 'at': '2026-12-01T10:00:00.000', 'rail': 'wire'},
            {'amount': 300.0, 'at': '2026-12-08T10:00:00.000'},
          ],
        };
        final (c, vault) = await open(
          {
            'money_tracks_v1': jsonEncode([track]),
            'case_messages_v1': jsonEncode([
              {'text': 'Pay now', 'date': '2026-12-01T10:00:00.000'},
            ]),
          },
          prefs: {
            'recovery_progress': jsonEncode({
              'rail': 'wire',
              'done': ['wire_recall'],
            }),
          },
        );
        final saved = c.read(caseBookProvider).saved;
        expect(saved, hasLength(3));
        final money = saved.firstWhere((s) => s.payments.isNotEmpty);
        expect(money.totals.single.sent, 50000);
        expect(await vault.read('money_tracks_v1'), isNull);
        expect(await vault.read('case_messages_v1'), isNull);
        final stored = (await vault.read('cases_v5'))!;
        final (again, _) = await open({'cases_v5': stored});
        expect(again.read(caseBookProvider).saved, hasLength(3));
      },
    );

    test('unreadable cases are left alone, not written over', () async {
      final (c, vault) = await open({'cases_v5': '{broken'});
      expect(c.read(caseBookProvider).saveFailed, isTrue);
      expect(await vault.read('cases_v5'), '{broken');
    });

    test('a saved case survives a restart', () async {
      final (c, vault) = await open({});
      final book = c.read(caseBookProvider.notifier);
      await book.change((c) => c.copyWith(reason: DemandReason.withdraw));
      expect(await vault.read('cases_v5'), isNull);
      expect(await book.save(), isTrue);
      final (again, _) = await open({
        'cases_v5': (await vault.read('cases_v5'))!,
      });
      expect(
        again.read(caseBookProvider).saved.single.reason,
        DemandReason.withdraw,
      );
    });
  });

  group('practice', () {
    for (final story in practiceScenarios) {
      testWidgets('${story.id} shows what it should', (t) async {
        final w = await pumpOffline(t);
        await tapText(t, 'Practice');
        await tapText(t, 'Turn off every checker');
        await tapText(t, story.title);
        expect(find.text('PRACTICE'), findsOneWidget);
        switch (story.id) {
          case 'contractor':
            await type(t, 'Earlier message', 'Pay account ending in 1234');
            await type(t, 'New message', 'Pay account ending in 9876');
            await tapText(t, 'Compare messages');
            expect(find.text('Earlier: ending in 1234'), findsOneWidget);
            expect(find.text('New: ending in 9876'), findsOneWidget);
          case 'familiar_caller':
            await tapText(t, 'They want more money');
          case 'at_the_bank':
            await tapText(t, 'Show bank staff');
          case 'no_records':
            await tapText(t, 'To get my money out');
          case 'paid_and_code':
            break;
        }
        if (story.id != 'contractor') {
          final words = story.expect.replaceAll('.', '');
          expect(
            find.textContaining(words.split(' ').take(4).join(' ')),
            findsWidgets,
            reason: story.expect,
          );
        }
        await tap(t, find.byTooltip('Leave practice'));
        // Nothing reached the real app or the phone.
        expect(w.outside.opened, isEmpty);
        expect(w.outside.copied, isEmpty);
        expect(await w.vault.read('cases_v5'), isNull);
        expect(bookState(t).current, isNull);
        expect(w.phone.asked('setReminder'), isEmpty);
      });
    }

    testWidgets('a pretend call says so and calls no one', (t) async {
      final w = await pumpOffline(t);
      await tapText(t, 'Practice');
      await tapText(t, 'The withdrawal fee');
      await tapText(t, 'Contact my bank');
      expect(find.text('First Example Bank'), findsOneWidget);
      await tapText(t, 'Open the dialer');
      expect(
        find.text('PRACTICE: Your phone’s dialer would open'),
        findsOneWidget,
      );
      await tapText(t, 'Back to practice');
      expect(find.text('What happened?'), findsOneWidget);
      expect(w.outside.opened, isEmpty);
      // Starting again forgets it.
      await tap(t, find.byTooltip('Start this story again'));
      expect(find.text('What happened?'), findsNothing);
    });

    testWidgets('the phone’s back button moves inside the story first', (
      t,
    ) async {
      await pumpOffline(t);
      await tapText(t, 'Practice');
      await tapText(t, 'At the teller window');
      await tapText(t, 'Contact my bank');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('Show bank staff'), findsOneWidget);
      expect(find.text('PRACTICE'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('PRACTICE'), findsNothing);
      expect(find.text('At the teller window'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('How can we help?'), findsOneWidget);
    });

    testWidgets('turning the phone keeps what was typed', (t) async {
      await pumpOffline(t, size: const Size(412, 915));
      await tapText(t, 'Help me now');
      await tapText(t, 'They want more money');
      await tapText(t, 'To get my money out');
      await tapText(t, 'Add amounts (optional)');
      await type(t, 'They want now', '150');
      t.view.physicalSize = const Size(915, 412);
      await t.pumpAndSettle();
      await scrollTo(t, find.text('150'));
      expect(find.text('150'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    test('screens that could reach a server or real data are closed', () {
      for (final route in [
        '/family-live',
        '/settings',
        '/protection',
        '/cases',
        '/family',
        '/second-look',
      ]) {
        expect(practiceRoutes, isNot(contains(route)));
      }
    });

    testWidgets('the comparison counts choices and can be deleted', (t) async {
      final w = await pumpOffline(t);
      await tapText(t, 'Practice');
      await tapText(t, 'Compare two warnings (testing)');
      await tapText(t, 'Start');
      for (var i = 0; i < evalTasks.length; i++) {
        expect(find.textContaining('None of this is real.'), findsOneWidget);
        await tapText(t, i == 0 ? 'Skip this one' : EvalChoice.verify.label);
      }
      expect(find.textContaining('Skipped: 1 of 3'), findsOneWidget);
      expect(await w.vault.read('practice_eval_v1'), contains('verify'));
      await tapText(t, 'Delete these results');
      expect(await w.vault.read('practice_eval_v1'), isNull);
    });
  });

  group('small phone, large text, and turning', () {
    for (final (path, open) in <(String, Future<void> Function(WidgetTester))>[
      ('help', (t) => tapText(t, 'Help me now')),
      ('before', (t) => tapText(t, 'Before I pay')),
      ('paid', (t) => tapText(t, 'I already paid or shared something')),
      (
        'more money',
        (t) async {
          await tapText(t, 'Help me now');
          await tapText(t, 'They want more money');
          await tapText(t, 'To get my money out');
          await tapText(t, 'Add amounts (optional)');
        },
      ),
      (
        'contact',
        (t) async {
          await tapText(t, 'Help me now');
          await tapText(t, 'Contact my bank');
        },
      ),
      (
        'card',
        (t) async {
          await tapText(t, 'Help me now');
          await tapText(t, 'Show bank staff');
        },
      ),
      (
        'case',
        (t) async {
          await book(t).change(
            (_) => practiceScenarios
                .firstWhere((s) => s.id == 'partial_return')
                .seed!(),
          );
          await tapText(t, 'Before I pay');
          await tapText(t, 'See what I’ve sent');
        },
      ),
    ]) {
      testWidgets(path, (t) async {
        final handle = t.ensureSemantics();
        await pumpOffline(t, size: const Size(360, 720), textScale: 2);
        await open(t);
        expect(t.takeException(), isNull);
        await expectLater(t, meetsGuideline(textContrastGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        t.view.physicalSize = const Size(720, 360);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        handle.dispose();
      });
    }
  });
}
