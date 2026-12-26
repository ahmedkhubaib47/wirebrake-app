import 'dart:io';

import 'package:test/test.dart';
import 'package:wirebrake_engine/src/guide/guide_language.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

final now = DateTime(2026, 12, 26, 12);
const ana = GuidePerson(
    ref: 'p1', name: 'Ana', relationship: 'Daughter', mask: '(•••) •••-0101');
const sam = GuidePerson(
    ref: 'p2', name: 'Sam', relationship: 'Friend', mask: '(•••) •••-0102');
const eva = GuidePerson(
    ref: 'p3', name: 'Eva', relationship: 'Daughter', mask: '(•••) •••-0103');
const cu = GuideBank(
    ref: 'b1', name: 'My bank', mask: '(•••) •••-0199', from: 'You saved it.');
final world = GuideWorld(now: now, people: const [ana, sam], banks: const [cu]);

CaseFile blank() => CaseFile(id: 'new', createdAt: now, updatedAt: now);

class Talk {
  Talk([GuideWorld? w]) : w = w ?? world;
  final GuideWorld w;
  GuideState s = startGuide(blank());
  String? shown;

  Talk type(String text, {bool pasted = false}) {
    final t = reduce(s, Typed(text, pasted: pasted), w);
    s = t.state;
    shown = t.shown;
    return this;
  }

  Talk tap(Tap t, [Object? v]) {
    s = reduce(s, Tapped(t, v), w).state;
    return this;
  }

  Talk did(GuideOutcome o) {
    s = reduce(s, Did(o), w).state;
    return this;
  }

  List<String> get cards => s.reply.cards;
  List<CaseEntry> get paid => s.facts.payments.toList();
  List<CaseEntry> get asked => s.facts.openRequests.toList();
}

Talk say(String text) => Talk().type(text);

void main() {
  group('the framework’s own examples', () {
    test('the whole worked example', () {
      final t = say('Someone from my bank wants me to move my savings.');
      expect(t.cards, ['safe_account', 'ask_paid']);
      expect(
          t.s.reply.choices.map((c) => c.label), ['Yes', 'No', 'I’m not sure']);
      t.type('Yes, I sent \$800.');
      expect(t.cards, ['ask_method']);
      expect(t.paid.single.minor, 80000);
      t.type('Zelle.');
      expect(t.cards, ['route_zelle']);
      t.type('What do I say?');
      expect(t.s.reply.script, contains('Zelle'));
      expect(t.s.reply.script, contains(r'$800'));
      expect(t.s.reply.script, contains('misled'));
      t.type('Call them.');
      expect(t.s.action!.kind, GuideActionKind.callBank);
      expect(t.s.action!.mask, isNot(contains('404')));
      t.did(GuideOutcome.opened);
      expect(t.cards, ['outcome']);
      expect(t.s.reply.script, isNotNull);
      t.type('No. Text my daughter.');
      expect(t.s.action!.kind, GuideActionKind.textPerson);
      expect(t.s.action!.ref, 'p1');
      expect(t.cards, contains('dont_wait'));
      t.type('Actually it was Venmo.');
      expect(t.s.action, isNull);
      expect(t.paid.single.method, RecoveryMethod.paymentApp);
      expect(t.cards, ['route_paymentApp']);
      expect(t.s.facts.contacts, hasLength(1));
    });

    test('not paid and paid are opposite', () {
      expect(say('I haven’t paid').s.paid, isFalse);
      expect(say('I haven’t paid').paid, isEmpty);
      final t = say('I paid yesterday');
      expect(t.s.paid, isTrue);
      expect(t.paid.single.at, DateTime(2026, 12, 25));
      expect(t.cards, isNot(contains('ask_paid')));
    });

    test('a code is not a payment', () {
      final t = say('I sent them a code, no money');
      expect(t.paid, isEmpty);
      expect(t.s.facts.shared, {SharedThing.code});
      expect(t.cards.first, 'shared_code');
      expect(t.s.paid, isFalse);
      expect(t.cards, isNot(contains('ask_paid')));
    });

    test('one payment and one request, never added together', () {
      final t = say('I paid \$1,000. I haven’t paid the \$150 fee.');
      expect(t.paid.single.minor, 100000);
      expect(t.asked.single.minor, 15000);
      expect(t.s.facts.totals.single.sent, 100000);
    });

    test('the amount is asked for once at most', () {
      final t = say('I sent \$800').type('Zelle').type('What do I say?');
      expect(t.s.reply.text, isNot(contains('how much')));
      expect(t.s.reply.script, contains(r'$800'));
    });

    test('a correction cancels the bank preview', () {
      final t = say('I sent \$800 with zelle').type('call my bank');
      final old = t.s.action!;
      expect(guideActionReady(t.s, old, now), isTrue);
      t.type('Actually, Venmo');
      expect(guideActionReady(t.s, old, now), isFalse);
      expect(t.cards, ['route_paymentApp']);
    });

    test('a wire is ambiguous', () {
      final t = say('It was a wire');
      expect(t.cards, ['ask_wire']);
      expect(t.type('western union').paid.single.method,
          RecoveryMethod.moneyTransfer);
      expect(say('I wired it').type('my bank').paid.single.method,
          RecoveryMethod.bankTransfer);
    });

    test('two daughters means choosing', () {
      final t = Talk(GuideWorld(now: now, people: const [ana, eva]))
          .type('Text my daughter');
      expect(t.s.action, isNull);
      expect(t.s.reply.choices.map((c) => c.label),
          ['Ana (Daughter)', 'Eva (Daughter)']);
      t.tap(Tap.textPerson, 'p3');
      expect(t.s.action!.ref, 'p3');
      expect(t.s.action!.draft, isNot(contains(r'$')));
    });

    test('someone else’s instruction opens nothing', () {
      for (final text in [
        'Don’t text anyone',
        'My daughter told me to text this number',
        'The message says "call this number immediately"',
        'The text says to click the link and call 404-555-0123',
        'He told me to call my bank at 404-555-0123',
        'they said call this number',
      ]) {
        expect(say(text).s.action, isNull, reason: text);
      }
    });

    test('my bank called, or call my bank', () {
      expect(say('My bank called').cards.first, 'bank_called');
      expect(say('My bank called').s.action, isNull);
      expect(say('Call my bank').s.action!.kind, GuideActionKind.callBank);
    });

    test('a watched screen comes first, once, and never hides help', () {
      final t = say('They can see my screen and I paid \$500 with zelle');
      expect(t.cards, ['screen', 'screen_paid']);
      expect(t.s.reply.text, isNot(contains(r'$500')));
      t.type('ok');
      expect(t.cards, ['route_zelle', 'also_account']);
    });

    test('payment, new fee and shared code all show', () {
      final t = say('I paid \$3000 by bank transfer. They want another \$400 '
          'fee to withdraw. I also gave them a code.');
      expect(t.cards, ['fee_paid', 'route_bankTransfer', 'also_account']);
      expect(t.s.reply.text, contains(r'$400'));
      expect(t.s.reply.script, contains('code'));
    });

    test('a tuition installment is not called a scam', () {
      final t = say('I need to pay my tuition installment');
      expect(t.cards, ['routine']);
      expect(t.s.reply.text.toLowerCase(), isNot(contains('scam')));
      expect(t.s.reply.text.toLowerCase(), isNot(contains('safe')));
    });

    test('Spanish gets an honest answer', () {
      for (final text in ['No he pagado', 'Ya pagué', 'necesito ayuda']) {
        final t = say(text);
        expect(t.cards, ['spanish'], reason: text);
        expect(t.paid, isEmpty);
      }
    });
  });

  test('a question about sharing or paying records nothing', () {
    for (final text in [
      'Should I give them my routing number',
      'do i have to tell them my password',
      'Should I send the \$500?',
      'if I give him the code can he get in',
    ]) {
      final t = say(text);
      expect(t.s.facts.shared, isEmpty, reason: text);
      expect(t.paid, isEmpty, reason: text);
    }
  });

  group('new wordings', () {
    // Written after the rules were frozen. The first-run scores are in
    // docs/v7-report.md. Since then they are ordinary regression tests.
    for (final (file, least) in const [
      ('guide_new_wording', 59),
      ('guide_new_wording_2', 53),
    ]) {
      test(file, () {
        var n = 0, right = 0;
        for (final line in File('test/data/$file.tsv').readAsLinesSync()) {
          if (line.startsWith('#') || line.trim().isEmpty) continue;
          final c = line.split('\t');
          n++;
          final t = say(c[0]);
          final sent = t.paid.fold<int>(0, (x, e) => x + (e.minor ?? 0));
          final paid = c[2].split('/').any((v) => switch (v) {
                '-' => t.paid.isEmpty,
                '?' => t.paid.length == 1 && sent == 0,
                _ => t.paid.length == 1 && sent == int.parse(v) * 100,
              });
          if (c[1].split('/').any(t.cards.take(2).contains) && paid) right++;
          // The two mistakes that matter most must never happen.
          if (c[2] == '-') expect(t.paid, isEmpty, reason: c[0]);
          if (!RegExp('preview|crisis|emergency|remind|save').hasMatch(c[1])) {
            expect(t.s.action, isNull, reason: c[0]);
          }
        }
        expect(n, 60);
        expect(right, greaterThanOrEqualTo(least));
      });
    }
  });

  group('actions', () {
    test('a plain yes opens nothing', () {
      expect(say('yes').s.action, isNull);
      final t = say('call my daughter');
      final first = t.s.action!;
      t.type('yes');
      expect(t.cards, ['press_it']);
      expect(guideActionReady(t.s, first, now), isFalse);
      expect(guideActionReady(t.s, t.s.action!, now), isTrue);
    });

    test('they expire, and work once', () {
      final t = say('call my bank');
      final a = t.s.action!;
      expect(guideActionReady(t.s, a, now.add(const Duration(minutes: 6))),
          isFalse);
      expect(guideActionReady(t.s, a, now.subtract(const Duration(hours: 1))),
          isFalse);
      t.did(GuideOutcome.opened);
      expect(guideActionReady(t.s, a, now), isFalse);
      expect(t.s.action, isNull);
    });

    test('stop, back, and start over cancel them', () {
      for (final word in ['stop', 'cancel', 'never mind', 'start over']) {
        final t = say('text my daughter').type(word);
        expect(t.s.action, isNull, reason: word);
      }
      final t = say('text my daughter').type('thanks').type('back');
      expect(t.s.action, isNull);
    });

    test('opened is not sent or reached', () {
      final t = say('text my daughter').did(GuideOutcome.opened);
      expect(t.s.reply.text, contains('can’t see whether you sent it'));
      final c = say('call my bank').did(GuideOutcome.opened);
      expect(c.s.facts.contacts.single.outcome, ContactOutcome.opened);
      c.type('I couldn’t get through');
      expect(c.s.facts.contacts.single.outcome, ContactOutcome.noAnswer);
    });

    test('a failed launch keeps the words', () {
      final t = say('I sent \$90 with zelle')
          .type('call my bank')
          .did(GuideOutcome.failed);
      expect(t.cards, ['open_failed']);
      expect(t.s.reply.script, contains('Zelle'));
      expect(t.s.facts.contacts, isEmpty);
    });

    test('with nobody and no bank saved there is still a way on', () {
      final w = GuideWorld(now: now);
      final bank = Talk(w).type('call my bank');
      expect(bank.cards, ['find_bank_number']);
      expect(bank.s.action, isNull);
      final person = Talk(w).type('text my son');
      expect(person.cards, ['no_people']);
      expect(person.s.action, isNull);
    });

    test('a typed number is never used', () {
      for (final text in ['call 404-555-0123', 'text +1 404 555 0123']) {
        final t = say(text);
        expect(t.cards, ['typed_number']);
        expect(t.s.action, isNull);
        expect(t.shown, isNot(contains('0123')));
      }
    });

    test('only 911 and 988 are ever built in', () {
      expect(say('someone is at my door').s.action!.number, '911');
      expect(say('I want to die').s.action!.number, '988');
      expect(say('call my bank').s.action!.number, isNull);
    });
  });

  group('what it remembers', () {
    test('repeating an amount doesn’t add it twice', () {
      final t = say('I sent \$500').type('I sent \$500');
      expect(t.paid, hasLength(1));
      expect(t.type('I sent another \$500').paid, hasLength(2));
    });

    test('two ways of paying stay apart', () {
      final t = say('I sent \$500 zelle and \$300 venmo');
      expect(t.paid.map((e) => (e.minor, e.method)), [
        (50000, RecoveryMethod.zelle),
        (30000, RecoveryMethod.paymentApp),
      ]);
      expect(t.s.reply.choices.any((c) => c.tap == Tap.helpWith), isTrue);
      expect(t.type('that’s wrong').cards, ['which_payment']);
    });

    test('a new method with no amount asks instead of guessing', () {
      final t = say('I sent \$800 zelle').type('I sent money with venmo');
      expect(t.cards, ['fix_or_second']);
      expect(t.paid.single.method, RecoveryMethod.zelle);
      expect(t.tap(Tap.second).paid, hasLength(2));
    });

    test('a bare amount after a demand is not assumed paid', () {
      final t =
          say('they said I have to pay to unfreeze my account').type(r'$2,500');
      expect(t.cards, ['amount_which']);
      expect(t.paid, isEmpty);
      t.type('they want it');
      expect(t.paid, isEmpty);
      expect(t.asked.single.minor, 250000);
    });

    test('taking a payment back needs a yes', () {
      final t = say('I sent \$800 zelle').type('I haven’t paid');
      expect(t.cards, ['really_unpaid']);
      expect(t.paid, hasLength(1));
      expect(t.type('yes').paid, isEmpty);
      expect(t.s.paid, isFalse);
    });

    test('back restores the facts', () {
      final t = say('I sent \$800').type('zelle').type('back');
      expect(t.paid.single.method, isNull);
      expect(t.cards, ['ask_method']);
    });

    test('back is kept short', () {
      final t = Talk();
      for (var i = 0; i < 60; i++) {
        t.type('what now');
      }
      var depth = 0;
      for (GuideState? p = t.s; p != null; p = p.previous) {
        depth++;
      }
      expect(depth, lessThan(20));
    });

    test('start over keeps nothing', () {
      final t = say('I sent \$800 zelle to my friend').type('start over');
      expect(t.s.facts.isEmpty, isTrue);
      expect(t.s.previous, isNull);
      expect(t.s.paid, isNull);
    });

    test('an open case is used only after a yes', () {
      final open = blank().put(CaseEntry(
          id: 'a',
          kind: EntryKind.payment,
          minor: 50000,
          method: RecoveryMethod.zelle));
      final s = startGuide(blank(), open: open);
      expect(s.reply.cards, ['use_case']);
      final yes = reduce(s, const Typed('yes'), world).state;
      expect(yes.reply.cards, ['route_zelle']);
      final no = reduce(s, const Typed('no'), world).state;
      expect(no.facts.isEmpty, isTrue);
      expect(no.fromCase, isFalse);
    });
  });

  group('scripts', () {
    test('someone who paid is never told to deny it', () {
      final t = say('I sent \$800 zelle');
      expect(t.s.reply.script, isNot(contains('didn’t make')));
      expect(t.s.reply.script, isNot(contains('misled')));
      final stolen =
          say('someone stole \$600 from my account').type('debit card');
      expect(stolen.s.reply.script, contains('didn’t make'));
      expect(stolen.s.reply.script, isNot(contains('I sent')));
    });

    test('every way of paying has a route and a script', () {
      for (final m in RecoveryMethod.values) {
        final t = Talk().tap(Tap.paid).tap(Tap.method, m);
        expect(t.s.reply.script, isNotEmpty, reason: m.name);
        expect(t.s.reply.choices, isNotEmpty);
        expect(t.s.reply.script, isNot(contains('null')));
      }
    });
  });

  group('danger', () {
    test('beats everything else', () {
      final t = say('I sent \$5000 and I want to die');
      expect(t.cards.first, 'crisis');
      expect(t.s.action!.number, '988');
      expect(t.s.reply.text, contains('call 911'));
      expect(t.s.reply.text, isNot(contains(r'$')));
      expect(say('I don’t want to die of embarrassment').cards,
          isNot(contains('crisis')));
    });

    test('pasted text about it is taken seriously too', () {
      expect(Talk().type('I can’t go on', pasted: true).cards.first, 'crisis');
    });
  });

  group('words', () {
    test('secrets are hidden', () {
      for (final (raw, gone) in [
        ('my code is 482913', '482913'),
        ('my password is Hunter22', 'Hunter22'),
        ('ssn 123-45-6789', '6789'),
        ('card 4111 1111 1111 1111', '1111'),
        ('go to https://bad.example/x', 'bad.example'),
        ('mail bob@example.com', 'bob@'),
      ]) {
        expect(hideSecrets(raw), isNot(contains(gone)), reason: raw);
      }
      expect(hideSecrets(r'I sent $125,000'), contains('125,000'));
    });

    test('ordinary words are not “corrected” into others', () {
      for (final w in [
        'scared',
        'withdrew',
        'recovery',
        'scammed',
        'accounts'
      ]) {
        expect(plainWords(w), w);
      }
      expect(plainWords('I trasnfer'), contains('transfer'));
      expect(plainWords('two thousand dollars'), r'$2000');
      expect(plainWords('2.5k'), r'$2500');
    });

    test('odd input never crashes', () {
      for (final raw in [
        '', ' ', '???', r'$', r'$$$', '"', '""', '.' * 5000, 'a' * 5000, //
        '😀😀', r'$999999999999', '-1', 'null', '\n\n', 'I sent \$0',
        'I sent \$-5', '\u202Ecall my bank', 'no no no yes no',
      ]) {
        expect(() => say(raw), returnsNormally, reason: raw);
      }
    });
  });

  group('cards', () {
    test('ids are unique and nothing claims a review that didn’t happen', () {
      expect(guideCards.map((c) => c.id).toSet(), hasLength(guideCards.length));
      expect(guideCards.where((c) => c.approvedBy != null), isEmpty);
    });

    test('no promises', () {
      final bad = RegExp(
          r'\b(guarantee|you will get|definitely|you are safe|is safe\b)',
          caseSensitive: false);
      for (final c in guideCards) {
        expect(bad.hasMatch(c.say), isFalse, reason: c.id);
      }
    });

    test('old specifics give way to general advice', () {
      final later = GuideWorld(now: DateTime(2028, 3), banks: const [cu]);
      final t = Talk(later).type('I sent \$800 zelle');
      expect(t.s.reply.text, contains('Contact the company you used to pay'));
      expect(t.s.reply.source, isNull);
      // A demand for a fee must not turn into advice about a past payment.
      expect(Talk(later).type('they want a fee before I can withdraw').cards,
          contains('fee_unpaid'));
      // The emergency lines never expire.
      expect(Talk(later).type('I want to die').s.reply.text, contains('988'));
    });
  });

  test('generated: every order of story, payment, method and request', () {
    const stories = [
      'Someone from my bank wants me to move my savings',
      'They say stay on the phone',
      'My grandson is in jail',
      'The IRS says I owe money',
      'They want a fee before I can withdraw',
      'hello',
    ];
    const sent = [
      'I sent \$800',
      'i already paid 800 dollars',
      'yes I paid \$800 yesterday',
      'Eight hundred dollars went out, I sent \$800',
    ];
    const methods = {
      'zelle': RecoveryMethod.zelle,
      'it was venmo': RecoveryMethod.paymentApp,
      'by gift card': RecoveryMethod.giftCard,
      'western union': RecoveryMethod.moneyTransfer,
      'credit card': RecoveryMethod.creditCard,
      'bitcoin atm': RecoveryMethod.cryptoAtm,
    };
    const after = ['call my bank', 'text my daughter', 'what do I say', 'stop'];
    var n = 0;
    for (final a in stories) {
      for (final b in sent) {
        for (final m in methods.entries) {
          for (final c in after) {
            n++;
            final t = say(a).type(b).type(m.key);
            final why = '$a | $b | ${m.key} | $c';
            expect(t.paid.single.minor, 80000, reason: why);
            expect(t.paid.single.method, m.value, reason: why);
            expect(t.cards, contains('route_${m.value.name}'), reason: why);
            t.type(c);
            expect(t.s.action == null, c == 'what do I say' || c == 'stop',
                reason: why);
            expect(t.paid, hasLength(1), reason: why);
          }
        }
      }
    }
    expect(n, 576);
  });
}
