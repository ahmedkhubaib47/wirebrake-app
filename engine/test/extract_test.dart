import 'package:test/test.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

/// Every quoted span in an extraction must be the exact substring of
/// the original text at its offsets, obfuscation included.
void expectValidSpans(String text, PaymentExtraction e) {
  if (e.amountEvidence != null) {
    expect(text.substring(e.amountStart!, e.amountEnd!), e.amountEvidence,
        reason: text);
  }
  if (e.railEvidence != null) {
    expect(text.substring(e.railStart!, e.railEnd!), e.railEvidence,
        reason: text);
  }
  if (e.payeeEvidence != null) {
    expect(text.substring(e.payeeStart!, e.payeeEnd!), e.payeeEvidence,
        reason: text);
  }
}

void main() {
  group('amounts', () {
    final cases = <(String, double)>[
      ('Send \$5,000 by wire transfer', 5000),
      ('pay 5000 dollars for the repair', 5000),
      ('send 5k to him', 5000),
      ('send \$5k to him', 5000),
      ('send \$5.5k to him', 5500),
      ('wire five thousand to the account', 5000),
      ('send five thousand dollars by Zelle', 5000),
      ('pay two hundred fifty for the repair', 250),
      ('pay two hundred fifty dollars', 250),
      ('send one million two hundred thousand dollars', 1200000),
      ('send twenty-five thousand dollars', 25000),
      ('send a thousand dollars', 1000),
      ('it costs fifty dollars and twenty cents', 50.20),
      ('send 5 grand to him', 5000),
      ('send five grand to him', 5000),
      ('transfer USD 750 today', 750),
      ('transfer 750 usd today', 750),
      ('pay fifteen hundred dollars', 1500),
      ('wire three hundred thousand to the new account', 300000),
      ('send \$2 million for the house', 2000000),
      ('the fee is \$49.99', 49.99),
    ];
    for (final (text, expected) in cases) {
      test(text, () {
        final e = extractPayment(text);
        expect(e.amountUsd, closeTo(expected, 0.001));
        expectValidSpans(text, e);
      });
    }

    test('the amount being sent wins over a quoted balance', () {
      const text = 'Your balance is \$50,000. Send five thousand dollars '
          'by Zelle within 2 hours';
      final e = extractPayment(text);
      expect(e.amountUsd, 5000);
      expect(e.amountEvidence, 'five thousand dollars');
    });

    test('bare 5k is money only with payment context', () {
      expect(extractPayment('send 5k by wire').amountUsd, 5000);
      expect(extractPayment('I am training for a 5k run').amountUsd, isNull);
      expect(extractPayment('the 5k race is on Saturday').amountUsd, isNull);
      expect(extractPayment('a 5k display for the office').amountUsd, isNull);
    });

    test('number words counting other things are not amounts', () {
      expect(extractPayment('one hundred people came').amountUsd, isNull);
      expect(extractPayment('see you in three days').amountUsd, isNull);
      expect(extractPayment('two thousand twenty six was a year').amountUsd,
          isNull);
      expect(extractPayment('meet at 5, bring 5000 flyers').amountUsd, isNull);
    });

    test('obfuscated amounts are extracted with original evidence', () {
      const fullWidth = 'send ＄５，０００ by wire';
      final e1 = extractPayment(fullWidth);
      expect(e1.amountUsd, 5000);
      expectValidSpans(fullWidth, e1);

      const leetWords = 'send five th0usand dollars by zelle';
      final e2 = extractPayment(leetWords);
      expect(e2.amountUsd, 5000);
      expectValidSpans(leetWords, e2);
    });
  });

  group('rails', () {
    final cases = <(String, PaymentRail, String?)>[
      ('send it by wire transfer', PaymentRail.wire, null),
      ('wire me the money', PaymentRail.wire, null),
      ('pay through Western Union', PaymentRail.wire, 'Western Union'),
      ('send it via MoneyGram', PaymentRail.wire, 'MoneyGram'),
      ('send \$500 by Zelle', PaymentRail.p2p, 'Zelle'),
      ('pay me on Venmo', PaymentRail.p2p, 'Venmo'),
      ('send it to my Cash App', PaymentRail.p2p, 'Cash App'),
      ('buy Apple gift cards', PaymentRail.giftCard, 'Apple'),
      ('buy Steam cards and read the codes', PaymentRail.giftCard, 'Steam'),
      ('get Google Play gift cards', PaymentRail.giftCard, 'Google Play'),
      ('buy Target gift cards', PaymentRail.giftCard, 'Target'),
      ('buy Walmart gift cards', PaymentRail.giftCard, 'Walmart'),
      ('buy Amazon gift cards', PaymentRail.giftCard, 'Amazon'),
      ('buy Visa gift cards', PaymentRail.giftCard, 'Visa'),
      ('buy gift cards and read me the numbers', PaymentRail.giftCard, null),
      ('send bitcoin to this wallet', PaymentRail.crypto, 'Bitcoin'),
      ('send ethereum to the wallet address', PaymentRail.crypto, 'Ethereum'),
      ('buy USDT and send it', PaymentRail.crypto, 'USDT'),
      ('go to the bitcoin atm', PaymentRail.cryptoAtm, 'Bitcoin'),
      ('use a crypto atm near you', PaymentRail.cryptoAtm, 'Crypto'),
      ('a cash courier will collect it', PaymentRail.cashCourier, null),
      ('hand the cash to our courier', PaymentRail.cashCourier, null),
      ('put the cash in a FedEx envelope', PaymentRail.overnightMail, 'FedEx'),
      ('send it UPS overnight', PaymentRail.overnightMail, 'UPS'),
      ('mail the money overnight', PaymentRail.overnightMail, null),
      ('deposit the check and send back the rest', PaymentRail.check, null),
      ("get a cashier's check", PaymentRail.check, "Cashier's check"),
      ('mail a check for \$300', PaymentRail.check, null),
      ('pay by money order', PaymentRail.other, 'Money order'),
      ('load a prepaid debit card', PaymentRail.other, 'Prepaid debit card'),
      ('send it by bank transfer', PaymentRail.other, 'Bank transfer'),
    ];
    for (final (text, rail, detail) in cases) {
      test(text, () {
        final e = extractPayment(text);
        expect(e.rail, rail);
        expect(e.railDetail, detail);
        expectValidSpans(text, e);
      });
    }

    test('first rail mentioned wins', () {
      final e = extractPayment('buy gift cards, do not wire the money');
      expect(e.rail, PaymentRail.giftCard);
    });

    test('crypto ATM is more specific than plain crypto', () {
      final e = extractPayment('go to the bitcoin atm and buy bitcoin');
      expect(e.rail, PaymentRail.cryptoAtm);
      expect(e.railEvidence, 'bitcoin atm');
    });

    test('obfuscated rails are caught', () {
      expect(extractPayment('buy g1ft cards').rail, PaymentRail.giftCard);
      expect(extractPayment('send a w i r e transfer').rail, PaymentRail.wire);
      expect(extractPayment('go to the bitc\u043ein atm').rail,
          PaymentRail.cryptoAtm);
      expect(extractPayment('send \$500 by z3lle').railDetail, 'Zelle');
      const text = 'buy g\u200bift cards';
      final e = extractPayment(text);
      expect(e.rail, PaymentRail.giftCard);
      expectValidSpans(text, e);
    });

    test('ordinary card and check mentions are not rails', () {
      expect(extractPayment('I paid by card at the store').rail, isNull);
      expect(
          extractPayment('check the mail and check your balance').rail, isNull);
      expect(extractPayment('the FedEx package arrives tomorrow').rail, isNull);
    });
  });

  group('new payee', () {
    for (final text in [
      'send it to the new account',
      'pay the new payee today',
      'transfer to a new recipient',
      'use the account they provided',
      "send it to a name you don't recognize",
      'our updated bank details are below',
      'this is the first time sending money to them',
      'an unfamiliar account will receive it',
    ]) {
      test(text, () {
        final e = extractPayment(text);
        expect(e.payeeIsNew, isTrue);
        expectValidSpans(text, e);
      });
    }

    test('ordinary payees are not flagged', () {
      expect(extractPayment('send money to Mom for groceries').payeeIsNew,
          isFalse);
      expect(extractPayment('pay the electric bill').payeeIsNew, isFalse);
    });
  });

  group('deadlines', () {
    test('deadline phrases are found in order, de-duplicated', () {
      final e =
          extractPayment('pay today, immediately, within 2 hours, today!');
      expect(e.deadlineWords, ['today', 'immediately', 'within 2 hours']);
    });

    test('word-number and clock deadlines', () {
      expect(extractPayment('send it within two hours').deadlineWords,
          ['within two hours']);
      expect(
          extractPayment('pay by end of day').deadlineWords, ['by end of day']);
      expect(extractPayment('transfer before midnight').deadlineWords,
          ['before midnight']);
      expect(extractPayment('act right now').deadlineWords, ['right now']);
      expect(extractPayment('reply as soon as possible').deadlineWords,
          ['as soon as possible']);
      expect(extractPayment('do it tonight').deadlineWords, ['tonight']);
    });

    test('longest phrase wins over the word inside it', () {
      expect(extractPayment('your account expires today').deadlineWords,
          ['expires today']);
    });

    test('obfuscated deadline is reported in plain form', () {
      expect(extractPayment('pay t0day').deadlineWords, ['today']);
    });
  });

  group('negatives', () {
    test('ordinary text extracts nothing', () {
      final e = extractPayment(
          'Hi, lunch was great. See you at the park on Saturday, '
          'bring sandwiches and the dog.');
      expect(e.isEmpty, isTrue);
      expect(e.amountUsd, isNull);
      expect(e.rail, isNull);
      expect(e.payeeIsNew, isFalse);
      expect(e.deadlineWords, isEmpty);
    });

    test('empty text extracts nothing', () {
      expect(extractPayment('').isEmpty, isTrue);
    });
  });

  group('engine integration', () {
    final engine = ScamEngine();

    test('extraction is attached to the result', () {
      final result =
          engine.analyze('Send \$12,000 by wire transfer to the new account '
              'today');
      final e = result.extraction;
      expect(e, isNotNull);
      expect(e!.amountUsd, 12000);
      expect(e.rail, PaymentRail.wire);
      expect(e.payeeIsNew, isTrue);
      expect(e.deadlineWords, contains('today'));
    });

    test('extracted amount drives amount-aware escalation', () {
      const text = 'Please send \$12,000 by wire transfer.';
      final extracted = engine.analyze(text);
      // A caller-supplied amount of 0 overrides the extracted one, so
      // the difference isolates the escalation boost.
      final overridden = engine.analyze(text, amountUsd: 0);
      expect(extracted.score, greaterThan(overridden.score));
      expect(extracted.level, isNot(RiskLevel.low));
      expect(extracted.nextStep, contains('large amount'));
    });

    test('caller-supplied amount still wins over the extracted one', () {
      const text = 'Please send \$500 by wire transfer.';
      final result = engine.analyze(text, amountUsd: 20000);
      expect(result.extraction!.amountUsd, 500);
      expect(result.nextStep, contains('large amount'));
    });

    test('extracted amount alone, with no money signal, does not boost', () {
      final result = engine.analyze('The car is listed at \$12,000.');
      expect(result.extraction!.amountUsd, 12000);
      expect(result.level, RiskLevel.low);
    });

    test('hand-built results default to no extraction', () {
      const result = AnalysisResult(
        score: 0.1,
        level: RiskLevel.low,
        hits: [],
        typologies: [],
        headline: 'h',
        nextStep: 'n',
      );
      expect(result.extraction, isNull);
    });
  });
}
