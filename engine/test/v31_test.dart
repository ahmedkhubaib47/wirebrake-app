import 'package:test/test.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

MoneyTrack track(
  List<double> amounts, {
  bool platform = true,
  bool? met,
  bool? back,
  bool? fee,
  int daysApart = 30,
}) =>
    MoneyTrack(
      id: '1',
      name: 'X',
      isPlatform: platform,
      metInPerson: met,
      gotMoneyBack: back,
      feeToWithdraw: fee,
      payments: [
        for (var i = 0; i < amounts.length; i++)
          MoneyPayment(
              at: DateTime(2026, 1, 1).add(Duration(days: i * daysApart)),
              amount: amounts[i]),
      ],
    );

void main() {
  group('advice after the phone test', () {
    final engine = ScamEngine();

    test('a scam verdict never tells people how to send the money', () {
      for (final amount in <double?>[null, 500, 2000, 50000]) {
        final r = engine.analyze(
          'Hi grandma, I am in jail. Buy Apple gift cards for \$2,000 and '
          'read me the codes. Do not tell mom.',
          amountUsd: amount,
        );
        expect(r.level, RiskLevel.danger);
        expect(r.nextStep, isNot(contains('recipient')));
        expect(r.nextStep, isNot(contains('before you send it')));
        expect(r.nextStep.split(RegExp(r'(?<=[.!?])\s+')).length,
            lessThanOrEqualTo(4));
      }
    });

    test('without a list, a number is not reported as "no reports"', () {
      final r = const NumberChecker().check('404-555-0123');
      expect(r.headline, isNot(contains('reports')));
      expect(r.reasons.first.text, contains('does not mean it is safe'));
      const withList =
          NumberChecker(pack: SafetyPack(reportedNumbers: {'2125550100': 3}));
      expect(withList.check('404-555-0123').headline, contains('No reports'));
    });
  });

  group('whole chat', () {
    test('slow trading scam', () {
      final p = readChat('Hi, is this Anna? Sorry, wrong number.\n'
          'You are so kind. Where do you live?\n'
          'Let us talk on Telegram, it is easier.\n'
          'My uncle taught me gold trading, I can teach you to trade.\n'
          'Start with \$500, transfer \$500 to the platform.');
      expect(p.level, RiskLevel.danger);
      expect(p.signs.first.sign, ChatSign.stranger);
      expect(p.has(ChatSign.investing), isTrue);
    });

    test('romance scam with no trading', () {
      final p = readChat('I love you, my dear. I am on an oil rig and the '
          'camera is broken.\nI need some money for the doctor. Please do '
          'not tell your daughter.');
      expect(p.level, RiskLevel.danger);
    });

    test('ordinary family and friends', () {
      for (final chat in [
        'Hi mom, I love you! Can you send me \$40 for groceries? Dad knows.',
        'I miss you. When is your flight? I will pick you up at 6.',
        'Message me on WhatsApp when you land. Love you.',
        'Did you see bitcoin today? Crazy. Anyway lunch Friday?',
        'Can you Zelle me \$25 for pizza? Thanks!',
        'Who is this? Oh hi Sam, new phone. See you Sunday.',
        'The fee for the hall is \$200. I will pay the deposit tomorrow.',
      ]) {
        expect(readChat(chat).level, RiskLevel.low, reason: chat);
      }
    });

    test('quotes are exact and the level is only ever raised', () {
      const chat = 'nice to meet you. add me on whatsapp. crypto trading is '
          'easy. send \$900 now';
      final p = readChat(chat);
      for (final s in p.signs) {
        expect(chat.substring(s.start, s.start + s.quote.length), s.quote);
      }
      final low = ScamEngine().analyze('hello');
      expect(raiseForChat(low, p).level, p.level);
      expect(
          raiseForChat(low, const ChatPattern(signs: [], level: RiskLevel.low)),
          same(low));
      final danger = ScamEngine().analyze(
          'Buy gift cards and read me the codes now, do not tell anyone');
      expect(raiseForChat(danger, p).level, RiskLevel.danger);
    });

    test('long chats finish quickly', () {
      final w = Stopwatch()..start();
      readChat('withdraw send my dear talk camera ' * 600);
      expect(w.elapsedMilliseconds, lessThan(3000));
    });
  });

  group('money tracker', () {
    test('a fee to withdraw is always stop', () {
      expect(adviseOnMoney(track([50], fee: true)).level, RiskLevel.danger);
      expect(adviseOnMoney(track([], fee: true)).level, RiskLevel.danger);
    });

    test('money in, nothing back', () {
      expect(adviseOnMoney(track([200], back: false)).level,
          RiskLevel.suspicious);
      expect(adviseOnMoney(track([500, 800], back: false)).level,
          RiskLevel.danger);
    });

    test('a person never met', () {
      expect(adviseOnMoney(track([100], platform: false, met: false)).level,
          RiskLevel.suspicious);
      expect(
          adviseOnMoney(track([600, 600], platform: false, met: false)).level,
          RiskLevel.danger);
      expect(
          adviseOnMoney(track([600, 600], platform: false, met: true)).level,
          RiskLevel.low);
    });

    test('growing or fast payments', () {
      expect(adviseOnMoney(track([100, 150, 400])).level,
          RiskLevel.suspicious);
      expect(adviseOnMoney(track([100, 100, 100], daysApart: 3)).level,
          RiskLevel.suspicious);
    });

    test('getting a little back never clears a warning', () {
      final a = adviseOnMoney(track([5000], back: true));
      expect(a.reasons.join(), contains('does not prove'));
      expect(adviseOnMoney(track([5000], back: true, fee: true)).level,
          RiskLevel.danger);
    });

    test('no result claims safety', () {
      final a = adviseOnMoney(track([20], back: true, met: true));
      expect(a.reasons.join(), contains('does not prove'));
    });

    test('saves and loads, ignoring damaged entries', () {
      final t = track([10, 20], met: false);
      final back = MoneyTrack.fromJson(t.toJson())!;
      expect(back.total, 30);
      expect(back.metInPerson, isFalse);
      expect(back.gotMoneyBack, isNull);
      expect(MoneyTrack.fromJson({'id': 1}), isNull);
      expect(
          MoneyTrack.fromJson({
            'id': 'a',
            'name': 'b',
            'payments': [
              {'at': 'x', 'amount': 5},
              {'at': '2026-01-01', 'amount': -5},
              {'at': '2026-01-01', 'amount': 5},
            ],
          })!
              .total,
          5);
    });
  });
}
