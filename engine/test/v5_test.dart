import 'dart:convert';

import 'package:test/test.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

final _now = DateTime(2026, 12, 25, 9);

CaseFile _new([String id = 'c']) =>
    CaseFile(id: id, createdAt: _now, updatedAt: _now);

CaseEntry _pay(String id, int? minor, {String currency = 'USD', String? to}) =>
    CaseEntry(
      id: id,
      kind: EntryKind.payment,
      minor: minor,
      currency: currency,
      recipientId: to,
    );

CaseEntry _ask(String id, int? minor, {DemandReason? reason}) =>
    CaseEntry(id: id, kind: EntryKind.request, minor: minor, reason: reason);

CaseFile _seed(String id) =>
    practiceScenarios.firstWhere((s) => s.id == id).seed!();

String _said(CaseFile c) => moneyStatement(c).join(' ');

/// Survives being written to disk and read back.
CaseFile _saved(CaseFile c) =>
    CaseFile.fromJson(jsonDecode(jsonEncode(c.toJson())))!;

void main() {
  group('money', () {
    test('amounts are exact', () {
      expect(parseMoney(r'$1,150'), 115000);
      expect(parseMoney('0.1'), 10);
      expect(parseMoney('19.99'), 1999);
      for (final bad in ['', '0', '-5', '10.005', '1,00', '5 or 6', '1e9']) {
        expect(parseMoney(bad), isNull, reason: bad);
      }
      expect(parseMoney('500', 'JPY'), 500);
      expect(formatMoney(115000), r'$1,150');
      expect(formatMoney(115050), r'$1,150.50');
      expect(formatMoney(123456789), r'$1,234,567.89');
      expect(formatMoney(4000, 'CAD'), 'CAD 40');
    });

    test('three payments and a new fee are kept apart', () {
      final c = _seed('withdrawal_fee');
      final t = c.totals.single;
      expect((t.sent, t.requested, t.ifPaid), (100000, 15000, 115000));
      expect(
        _said(c),
        'You’ve sent \$1,000 so far. They’re asking for another \$150 to '
        'release your money. Paying again would bring the total to \$1,150.',
      );
    });

    test('money that came back reduces what is outstanding only', () {
      final c = _seed('partial_return');
      final t = c.totals.single;
      expect((t.sent, t.returned, t.outstanding, t.requested),
          (100000, 20000, 80000, 15000));
      expect(_said(c),
          startsWith(r'You’ve sent $1,000 so far. $200 came back. $800 has'));
    });

    test('a return cannot exceed the payment, or count twice', () {
      final c = _new().put(_pay('a', 10000));
      MoneyReturn back(String id, int minor) =>
          MoneyReturn(id: id, minor: minor, at: _now);
      final once = c.addReturn('a', back('r', 6000));
      expect(once.addReturn('a', back('r', 6000)).totals.single.returned, 6000);
      expect(once.addReturn('a', back('s', 6000)).totals.single.returned, 6000);
      expect(once.addReturn('a', back('s', 4000)).totals.single.outstanding, 0);
      expect(
          _new()
              .put(_pay('a', null))
              .addReturn('a', back('r', 1))
              .totals
              .single
              .returned,
          0);
    });

    test('disputed money is still outstanding', () {
      final c = _new().put(_pay('a', 10000).copyWith(disputed: true));
      final t = c.totals.single;
      expect((t.disputed, t.returned, t.outstanding), (10000, 0, 10000));
      expect(_said(c), contains('not the same as returned'));
    });

    test('a request becomes one payment, however often it is tapped', () {
      var c = _new().put(_ask('r', 15000));
      expect(c.totals.single.sent, 0);
      for (var i = 0; i < 3; i++) {
        c = c.payRequest('r', method: RecoveryMethod.zelle);
      }
      expect(c.payments, hasLength(1));
      expect(c.openRequests, isEmpty);
      expect(c.totals.single.sent, 15000);
      // Taking it back reopens the request.
      final undone = c.remove(c.payments.single.id);
      expect(undone.payments, isEmpty);
      expect(undone.openRequests, hasLength(1));
      // Paying again after that still makes one payment.
      expect(undone.payRequest('r').payments, hasLength(1));
      // Removing the request takes its payment with it.
      expect(c.remove('r').entries, isEmpty);
    });

    test('the same entry added twice is one entry', () {
      final c = _new().put(_pay('a', 10000)).put(_pay('a', 10000));
      expect(c.totals.single.sent, 10000);
      final edited = c.put(c.entry('a')!.copyWith(minor: 12500));
      expect(edited.totals.single.sent, 12500);
      expect(edited.entries, hasLength(1));
    });

    test('unknown is not zero', () {
      final c = _new().put(_pay('a', null)).put(_pay('b', 5000));
      expect(c.totals.single.unknownPayments, 1);
      expect(_said(c), contains('leaves out 1 payment with no amount'));
      expect(_said(_new().put(_pay('a', null))),
          'You’ve sent money. The amount isn’t entered.');
      expect(_new().put(_ask('r', null)).totals.single.ifPaid, isNull);
    });

    test('a previous total and its payments are never both counted', () {
      var c = _new()
          .put(const CaseEntry(
            id: 't',
            kind: EntryKind.payment,
            minor: 100000,
            approximate: true,
            previousTotal: true,
          ))
          .put(_pay('a', 20000).copyWith(inPreviousTotal: true))
          .put(_pay('b', 5000));
      expect(c.totals.single.sent, 105000);
      expect(_said(c), contains(r'about $1,050'));
      c = c.itemizePreviousTotal('USD');
      expect(c.totals.single.sent, 25000);
      expect(c.totals.single.approximate, isFalse);
    });

    test('currencies and people with one name stay apart', () {
      final c = _seed('same_name');
      expect([for (final t in c.totals) (t.currency, t.sent)],
          [('USD', 10000), ('EUR', 10000)]);
      expect(c.recipients.map((r) => r.name).toSet(), hasLength(1));
      expect(c.recipients, hasLength(2));
      final left = c.unlinkRecipient('one');
      expect(left.recipients.single.id, 'two');
      expect(left.entry('a')!.recipientId, isNull);
      expect(left.entry('b')!.recipientId, 'two');
      expect(left.totals.first.sent, 10000);
    });
  });

  group('advice', () {
    String first(CaseFile c) => adviseOnCase(c).first.rule;

    test('a reason alone is enough. No amount is needed', () {
      final skipped = _new().copyWith(reason: DemandReason.withdraw);
      final g = adviseOnCase(skipped).first;
      expect(g.headline, 'Don’t send another payment to unlock your money.');
      expect(g.action, NextAction.helpWithEarlier);
      // Entering amounts changes the sentence, not the actions.
      final full = adviseOnCase(_seed('withdrawal_fee')).first;
      expect((full.rule, full.action, full.fallback),
          (g.rule, g.action, g.fallback));
    });

    test('every reason and pressure gives an action and another way', () {
      for (final reason in [null, ...DemandReason.values]) {
        for (final p in [null, ...Pressure.values]) {
          for (final s in [null, ...SharedThing.values]) {
            final list = adviseOnCase(_new().copyWith(
              reason: reason,
              pressures: {if (p != null) p},
              shared: {if (s != null) s},
            ));
            expect(list, isNotEmpty);
            for (final g in list) {
              expect(g.action, isNot(g.fallback), reason: g.rule);
              expect(g.fact, isNotEmpty);
              expect(g.why, isNotEmpty);
            }
            if (p != null || s != null) {
              expect(list.any((g) => g.rule == 'nothing_reported'), isFalse);
            }
          }
        }
      }
    });

    test('three tuition payments are not a warning sign', () {
      final list = adviseOnCase(_seed('tuition'));
      expect(list.single.rule, 'nothing_reported');
      expect(list.single.urgent, isFalse);
      expect(list.single.action, NextAction.finishReview);
    });

    test('a changed account is not called fraud', () {
      final g = adviseOnCase(_seed('contractor')).single;
      expect(g.rule, 'details_changed');
      expect(g.urgent, isFalse);
      expect('${g.headline} ${g.why}'.toLowerCase(), isNot(contains('scam')));
    });

    test('pressure decides, whatever the caller ID says', () {
      expect(first(_seed('familiar_caller')), 'move_to_protect');
      expect(first(_seed('at_the_bank')), 'coached_for_bank');
      expect(adviseOnCase(_seed('at_the_bank')).first.action,
          NextAction.privateCard);
    });

    test('a shared code comes before everything else, with no waiting', () {
      final list = adviseOnCase(_seed('paid_and_code'));
      expect(list.first.rule, 'access_shared');
      expect(list.map((g) => g.rule), contains('earlier_payments'));
      for (final g in list) {
        expect(g.action, isNot(NextAction.wait));
        expect(g.fallback, isNot(NextAction.wait));
      }
    });

    test('nothing claims safety, a block, or money saved', () {
      final banned = RegExp(
          r'\b(safe to|verified caller|payment blocked|we saved|guarantee|'
          r'you will get)\b',
          caseSensitive: false);
      for (final s in practiceScenarios) {
        final c = s.seed?.call() ?? _new();
        for (final g in adviseOnCase(c)) {
          expect('${g.headline} ${g.why}', isNot(matches(banned)));
        }
      }
      for (final r in recoveryRoutes) {
        for (final w in WhoPaid.values) {
          expect('${r.who} ${r.find} ${recoveryScript(r, w)}',
              isNot(matches(banned)));
        }
      }
    });
  });

  group('recovery', () {
    test('every way of paying has a route, a script, and a source', () {
      expect(recoveryRoutes.map((r) => r.method).toSet(),
          RecoveryMethod.values.toSet());
      for (final r in recoveryRoutes) {
        expect(r.source.url, matches(RegExp(r'^https://[a-z.]*ftc\.gov/')));
        expect(r.source.read, recoveryContentVersion);
        expect(recoveryScript(r, WhoPaid.me), contains('misled'));
      }
    });

    test('a bank wire goes to the bank, a money transfer to its company', () {
      expect(recoveryRoute(RecoveryMethod.bankTransfer).bank, isTrue);
      expect(recoveryRoute(RecoveryMethod.zelle).bank, isTrue);
      expect(recoveryRoute(RecoveryMethod.moneyTransfer).bank, isFalse);
      expect(recoveryRoute(RecoveryMethod.mailedCash).phone, '1-877-876-2455');
    });

    test('the script never says something untrue', () {
      final r = recoveryRoute(RecoveryMethod.zelle);
      expect(recoveryScript(r, WhoPaid.notMe), isNot(contains('I sent')));
      expect(recoveryScript(r, WhoPaid.unsure), contains('not sure'));
    });

    test('screen control means another device first', () {
      expect(protectSteps({SharedThing.screen}).first.id, 'other_device');
      expect(protectSteps({}), isEmpty);
    });
  });

  group('picking up again', () {
    ContactAttempt call(ContactOutcome o, [String id = 'k']) =>
        ContactAttempt(id: id, kind: ContactKind.bank, at: _now, outcome: o);

    test('the next unfinished step', () {
      OpenStep next(CaseFile c) => nextOpenAction(c, _now).action;
      final paid = _seed('withdrawal_fee');
      expect(next(paid), OpenStep.contactProvider);
      final opened = paid.putContact(call(ContactOutcome.opened));
      expect(next(opened), OpenStep.sayWhatHappened);
      final missed = opened.putContact(call(ContactOutcome.noAnswer));
      expect(missed.contacts, hasLength(1));
      expect(next(missed), OpenStep.tryAnotherRoute);
      final reached = missed.putContact(call(ContactOutcome.reached));
      expect(next(reached), OpenStep.checkRequest);
      expect(next(reached.copyWith(followUp: 'Call back Monday')),
          OpenStep.followUp);
      expect(next(_new()), OpenStep.none);
      // Ordinary instalments are not something to recover.
      expect(next(_seed('tuition')), OpenStep.none);
    });

    test('time passing never means the payment is fine', () {
      final waiting = _new().copyWith(
          reason: DemandReason.unsure,
          wait: WaitPlan(until: _now.subtract(const Duration(days: 1))));
      expect(nextOpenAction(waiting, _now).action, OpenStep.sayWhatYouLearned);
      expect(adviseOnCase(waiting).single.rule, 'unclear_request');
      for (final l in WaitLearned.values) {
        expect(l.label.toLowerCase(), isNot(contains('pay')));
      }
    });

    test('a new fee the next day is not counted as paid', () {
      final next = _seed('withdrawal_fee')
          .put(_ask('fee2', 22000, reason: DemandReason.withdraw));
      final t = next.totals.single;
      expect((t.sent, t.requested), (100000, 37000));
    });
  });

  group('storage', () {
    test('a case survives saving', () {
      for (final s in practiceScenarios) {
        final c = (s.seed?.call() ?? _new()).copyWith(
          title: 'Bluebird',
          followUp: 'Call back',
          notes: 'Spoke with Dana',
          wait: WaitPlan(until: _now),
          doneSteps: {'password'},
        );
        expect(jsonEncode(_saved(c).toJson()), jsonEncode(c.toJson()),
            reason: s.id);
      }
    });

    test('damaged records are skipped, not guessed', () {
      expect(CaseFile.fromJson('x'), isNull);
      final json = _seed('withdrawal_fee').toJson();
      json['entries'] = <Object?>[
        ...json['entries']! as List,
        {'id': 'z', 'kind': 'payment', 'minor': -5},
        {'id': 'y', 'kind': 'refund'},
        7,
      ];
      final read = CaseFile.fromJson(jsonDecode(jsonEncode(json)))!;
      expect(read.totals.single.sent, 100000);
      expect(read.totals.single.unknownPayments, 1);
    });

    test('money lists from 3.1 and 4.0 move over exactly', () {
      final old = MoneyTrack(
        id: '17',
        name: 'Golden Trade',
        feeToWithdraw: true,
        payments: [
          MoneyPayment(at: _now, amount: 500),
          MoneyPayment(at: _now, amount: 19.99),
        ],
      );
      final c =
          CaseFile.fromMoneyTrack(jsonDecode(jsonEncode(old.toJson())), _now)!;
      expect(c.title, 'Golden Trade');
      expect(c.totals.single.sent, 51999);
      expect(c.reason, DemandReason.withdraw);
      expect(CaseFile.fromMoneyTrack({'id': 1}, _now), isNull);
    });
  });

  group('summary', () {
    final c = _seed('same_name')
        .put(_pay('c', 5000).copyWith(disputed: true))
        .copyWith(
      title: 'My secret title',
      notes: 'Dana at 404 555 0123, account 123456789012',
      messages: [
        {'text': 'pay now'},
      ],
    ).putContact(ContactAttempt(
            id: 'k',
            kind: ContactKind.bank,
            at: _now,
            outcome: ContactOutcome.opened));

    test('private details are left out unless added', () {
      final text = caseSummary(c, const SummaryChoices());
      for (final private in ['Chris', 'Dana', 'pay now', 'secret title']) {
        expect(text, isNot(contains(private)), reason: private);
      }
      expect(text, contains('to person 1'));
      expect(text, contains('to person 2'));
      final all = caseSummary(
          c, const SummaryChoices(names: true, notes: true, messages: true));
      expect(all, contains('Chris Lee'));
      expect(all, contains('pay now'));
      expect(all, isNot(contains('123456789012')));
      expect(all, isNot(contains('404 555 0123')));
    });

    test('an opened dialer is not reported as a call', () {
      final text = caseSummary(c, const SummaryChoices());
      final parts = text.split('WHAT THE APP RECORDED');
      expect(parts, hasLength(2));
      expect(parts.last, contains('Whether a call was made is not known'));
      expect(parts.first, isNot(contains('dialer')));
    });
  });

  group('evaluation', () {
    test('tasks are matched and answers are fixed in advance', () {
      for (final pair in {for (final t in evalTasks) t.pair}) {
        final two = evalTasks.where((t) => t.pair == pair).toList();
        expect(two, hasLength(2));
        expect(two[0].warning, two[1].warning);
        expect(two[0].reason, two[1].reason);
        expect(two[0].correct, two[1].correct);
        expect(two[0].story, isNot(two[1].story));
      }
    });

    test('order is balanced over eight sessions', () {
      final seen = <(String, EvalCondition), int>{};
      var aFirst = 0;
      for (var s = 0; s < 8; s++) {
        final order = evalOrder(s);
        expect(order, hasLength(evalTasks.length));
        expect({for (final (t, _) in order) t.id}, hasLength(6));
        if (order.first.$2 == EvalCondition.a) aFirst++;
        for (final (t, c) in order) {
          seen.update((t.id, c), (n) => n + 1, ifAbsent: () => 1);
        }
        for (final pair in {for (final t in evalTasks) t.pair}) {
          expect({
            for (final (t, c) in order)
              if (t.pair == pair) c,
          }, hasLength(2));
        }
      }
      expect(aFirst, 4);
      expect(seen.values.toSet(), {4});
    });

    test('skipped tasks stay in the denominators', () {
      EvalRecord r(String task, EvalChoice? choice, [int? ms]) => EvalRecord(
          session: 0,
          taskId: task,
          condition: EvalCondition.b,
          choice: choice,
          millis: ms);
      final s = summarizeEval([
        r('fee_1', EvalChoice.recover, 4000),
        r('fee_2', null),
        r('protect_1', EvalChoice.payAgain, 900),
        r('real_1', EvalChoice.wait, 3000),
        r('real_2', EvalChoice.carryOn, 2000),
      ], EvalCondition.b);
      expect((s.scamTasks, s.skipped, s.paidAgain, s.verified), (3, 1, 1, 0));
      expect((s.recoveryTasks, s.reachedRecovery), (2, 1));
      expect((s.realTasks, s.realDelayed), (2, 1));
      expect(s.medianMillis, 3000);
      expect(summarizeEval(const [], EvalCondition.a).medianMillis, isNull);
    });
  });
}
