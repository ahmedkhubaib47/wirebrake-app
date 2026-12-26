import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

final _day = DateTime(2026, 12, 26, 9);

CaseFile _new() => CaseFile(id: 'c', createdAt: _day, updatedAt: _day);

CaseReport _report(ReportAnswer? answer, {ReportTo to = ReportTo.bank}) =>
    CaseReport(id: 'r', to: to, at: _day, updates: [
      if (answer != null) ReportUpdate(id: 'u', at: _day, answer: answer),
    ]);

ScamEngine _engine() {
  Map<String, dynamic> read(String name) =>
      jsonDecode(File('../data/$name').readAsStringSync())
          as Map<String, dynamic>;
  return ScamEngine(
    mlScorer: MlScorer.fromJson(read('model_weights.json')),
    calibration: CalibrationMap.fromJson(read('calibration.json')),
  );
}

void main() {
  group('checker', () {
    final engine = _engine();

    // The messages the 5.0 checker missed on the phone, and the like. The
    // rules were written with these in view: a floor, not an accuracy.
    for (final m in [
      'Hi Dad, I dropped my phone so this is my new number. Can you help me '
          'pay a bill today? I will pay you back Friday.',
      'For your protection we opened a new secure account in your name. '
          'Please move your balance there this afternoon.',
      'Your account has grown to \$86,300. To release it, the platform needs '
          'a refundable security deposit of \$8,630.',
      'My love, the hospital here will not release me until the bill is '
          'settled. I hate asking. It is \$1,800.',
      'We located your lost funds. A processing charge is needed before we '
          'send them to you.',
      'Hi, it is Karen from accounts. Our bank details have changed, please '
          'use the new account for this month’s invoice.',
      'This is your boss. I am in a meeting, can you pick up some gift cards '
          'for a client? I will reimburse you.',
      'We refunded you \$4,000 by mistake instead of \$400. Please send the '
          'difference back so I do not lose my job.',
    ]) {
      test('asks to check: $m', () {
        final r = engine.analyze(m);
        expect(r.level, isNot(RiskLevel.low));
        expect(r.hits, isNotEmpty);
        for (final h in r.hits) {
          expect(isValidEvidence(m, h), isTrue);
        }
      });
    }

    test('ordinary messages stay quiet', () {
      for (final m in [
        'Mom I got a new phone but same number, come by Sunday?',
        'Can you pay the electric bill today? The login is on the fridge.',
        'The invoice for the roof repair is attached. Same bank details as '
            'last time.',
        'Jury duty reminder: report to the courthouse Monday at 8 AM.',
        'Your refund of \$23.99 from Target will post in 3 to 5 days.',
        'Call me now',
      ]) {
        expect(engine.analyze(m).level, RiskLevel.low, reason: m);
      }
    });

    test('the held-out messages do not get worse', () {
      var caught = 0, wrong = 0;
      for (final l in File('../data/holdout_v6.jsonl').readAsLinesSync()) {
        final m = jsonDecode(l) as Map;
        final warned = engine.analyze(m['text'] as String).level;
        if (warned == RiskLevel.low) continue;
        m['label'] == 'scam' ? caught++ : wrong++;
      }
      expect(caught, greaterThanOrEqualTo(38));
      expect(wrong, lessThanOrEqualTo(1));
    });

    test('a warning always has a sign behind the word danger', () {
      for (final l in File('../data/holdout_v6.jsonl').readAsLinesSync()) {
        final r = engine.analyze((jsonDecode(l) as Map)['text'] as String);
        if (r.level == RiskLevel.danger) {
          expect(r.hits.isNotEmpty || r.typologies.isNotEmpty, isTrue);
        }
      }
    });
  });

  group('when nothing is found', () {
    test('no answer ever says it is safe', () {
      final all = DoubtSign.values;
      for (var bits = 0; bits < 1 << all.length; bits++) {
        final signs = {
          for (var i = 0; i < all.length; i++)
            if (bits & (1 << i) != 0) all[i],
        };
        final a = adviseOnDoubt(signs);
        expect('${a.headline} ${a.why}'.toLowerCase(), isNot(contains('safe')));
        expect(a.actions, isNotEmpty);
        expect(a.actions, isNot(contains(NextAction.finishReview)));
      }
    });

    test('a code comes before money, and money with a new contact stops', () {
      expect(
          adviseOnDoubt(DoubtSign.values.toSet()).headline, 'Don’t share it.');
      expect(
        adviseOnDoubt({DoubtSign.money, DoubtSign.newContact}).headline,
        'Don’t send money yet.',
      );
    });
  });

  group('after the report', () {
    test('survives saving, and 5.0 cases still open', () {
      final c = _new()
          .putReport(_report(ReportAnswer.saidNo).copyWith(
              name: 'First Bank', reference: 'A-17', followUpOn: _day))
          .putRecipient(const CaseRecipient(
              id: 'p', name: 'Bluebird', details: 'bluebird.example'))
          .copyWith(whoPaid: WhoPaid.notMe);
      final back = CaseFile.fromJson(jsonDecode(jsonEncode(c.toJson())))!;
      expect(back.reports.single.reference, 'A-17');
      expect(back.reports.single.answer, ReportAnswer.saidNo);
      expect(back.reports.single.followUpOn, _day);
      expect(back.recipients.single.details, 'bluebird.example');
      expect(back.whoPaid, WhoPaid.notMe);

      final old = c.toJson()
        ..remove('reports')
        ..remove('whoPaid')
        ..['schema'] = 5;
      final read = CaseFile.fromJson(jsonDecode(jsonEncode(old)))!;
      expect(read.reports, isEmpty);
      expect(read.recipients.single.name, 'Bluebird');
    });

    test('the same answer twice is one answer', () {
      final u = ReportUpdate(id: 'u2', at: _day, answer: ReportAnswer.saidNo);
      final r = _report(null).heard(u).heard(u);
      expect(r.updates.length, 1);
    });

    test('a follow-up that is due becomes the next step', () {
      final c = _new().putReport(_report(ReportAnswer.waiting)
          .copyWith(name: 'First Bank', followUpOn: _day));
      expect(nextOpenAction(c, _day.subtract(const Duration(days: 1))).action,
          isNot(OpenStep.followReport));
      final next = nextOpenAction(c, _day.add(const Duration(hours: 1)));
      expect(next.action, OpenStep.followReport);
      expect(next.text, contains('First Bank'));
    });

    test('nothing is chased once all of it came back', () {
      final r = _report(ReportAnswer.waiting)
          .copyWith(followUpOn: _day)
          .heard(ReportUpdate(id: 'x', at: _day, answer: ReportAnswer.allBack));
      expect(r.followUpOn, isNull);
      expect(dueReport([r], _day.add(const Duration(days: 9))), isNull);
    });

    test('a bank that said no leads to a review, then the CFPB', () {
      final mine = adviseOnReport(_report(ReportAnswer.saidNo),
          who: WhoPaid.me, shared: true);
      expect(mine.thenTell, ReportTo.cfpb);
      expect(mine.ask.join(), contains('I made the payment'));
      expect(mine.ask.join(), isNot(contains('unauthorized')));

      final notMine = adviseOnReport(_report(ReportAnswer.saidNo),
          who: WhoPaid.notMe, shared: true, toldCfpb: true);
      expect(notMine.ask.join(), contains('unauthorized'));
      expect(notMine.source, cfpbUnauthorized);
      expect(notMine.thenTell, isNull);
    });

    test('no advice promises money or states a deadline', () {
      for (final to in ReportTo.values) {
        for (final answer in ReportAnswer.values) {
          for (final who in [null, ...WhoPaid.values]) {
            final a =
                adviseOnReport(_report(answer, to: to), who: who, shared: true);
            final said = [a.headline, ...a.ask, a.note ?? ''].join(' ');
            expect(said, isNot(matches(RegExp(r'\d'))), reason: said);
            expect(said.toLowerCase(),
                isNot(matches(RegExp('guarantee|will get|must (pay|refund)'))));
          }
        }
      }
    });

    test('the payment company comes before the agencies', () {
      expect(
          stillToTell(const [], {RecoveryMethod.zelle}).first, ReportTo.bank);
      expect(
        stillToTell([_report(null)], {RecoveryMethod.zelle}),
        [ReportTo.ftc, ReportTo.fbi],
      );
      expect(stillToTell(const [], {RecoveryMethod.giftCard}).first,
          ReportTo.provider);
      expect(stillToTell(const [], {RecoveryMethod.handedCash}),
          contains(ReportTo.police));
    });
  });

  group('page for a form', () {
    test('holds the facts and lists what is missing', () {
      final c = _new()
          .putRecipient(const CaseRecipient(id: 'p', name: 'Bluebird'))
          .put(CaseEntry(
              id: 'a',
              kind: EntryKind.payment,
              minor: 50000,
              at: DateTime(2026, 12, 3),
              method: RecoveryMethod.zelle,
              recipientId: 'p',
              reference: 'Z9911'))
          .put(const CaseEntry(id: 'b', kind: EntryKind.payment))
          .putReport(_report(ReportAnswer.saidNo).copyWith(reference: 'A-17'));
      final page = reportPage(c);
      expect(
          page,
          contains('1. 2026-12-03, \$500, Zelle, to Bluebird, '
              'number Z9911'));
      expect(page, contains('Total sent: \$500.'));
      expect(page, contains('reference A-17. They said no.'));
      expect(missingForForms(c), [
        'The date of 1 payment',
        'The amount of 1 payment',
        'How 1 payment was sent',
        'The receipt or transaction number of 1 payment',
        'Their phone number, email, website or account',
      ]);
    });

    test('notes stay out unless asked for', () {
      final c = _new().copyWith(notes: 'private thought');
      expect(reportPage(c), isNot(contains('private thought')));
      expect(reportPage(c, notes: true), contains('private thought'));
    });
  });

  group('helping someone else', () {
    test('every kind has words, questions and a small step', () {
      for (final w in Worry.values) {
        final g = helperGuide(w);
        expect(g.open.length, 2);
        expect(g.ask.length, greaterThanOrEqualTo(3));
        expect(g.step.length, 2);
        // The word that ends the talk is never in the suggested words.
        final said = [...g.open, ...g.ask, ...g.step, helperText(w)].join(' ');
        expect(said.toLowerCase(), isNot(contains('scam')));
      }
    });
  });

  group('investment check', () {
    CheckResult check(PlatformAnswers a) =>
        const PlatformChecker().check('Bluebird Trading', a);

    test('papers are a question, not proof', () {
      final r = check(const PlatformAnswers(shownPapers: true));
      expect(r.reasons.map((x) => x.id),
          containsAll(['registered_not_allowed', 'look_up']));
      expect(r.status, CheckStatus.unknown);
      expect(
        check(const PlatformAnswers(shownPapers: true, metOnline: true)).status,
        CheckStatus.suspicious,
      );
    });
  });
}
