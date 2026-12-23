/// v3 quality gate for whole messages, scored with the shipped model and
/// calibration. These are development examples: they were used while the
/// rules were written, so passing them is a floor, not an accuracy figure.
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

const ordinary = [
  'Hi honey, running late, can you pick up milk?',
  'Your dentist appointment is Tuesday at 2 PM. Reply C to confirm.',
  'Mom, can you send me \$40 for groceries? I will call you tonight.',
  'Your Chase statement is ready. Log in at chase.com to view it.',
  'CVS: your prescription is ready for pickup.',
  'Your one-time code is 482913. We will never ask you for this code.',
  'USPS: your package was delivered today at 3:12 PM. Track at usps.com',
  'Lunch Friday? My treat.',
  'Amazon: your order of paper towels has shipped. See it at amazon.com',
  'Can you transfer the rent to the usual account by the 1st? Thanks, Bill',
  'Never buy gift cards and read the codes to someone on the phone. It is always a scam.',
  'I withdrew cash for the garage sale, the guy will come by to pick up the couch.',
  'Hi, sorry wrong number!',
  'We are hiring a part-time cashier at \$15 an hour. Come to the store to apply.',
  'Hola mamá, llego tarde a cenar. Te quiero.',
  'Hola abuela, soy tu nieto Luis, te llamo el domingo.',
  'Su cita con el doctor es el martes a las 10.',
  'My uncle teaches math and my aunt plays the stock market a little',
  'Do not pay any fee to withdraw your winnings; real lotteries never ask.',
  'I installed TeamViewer at work so our IT desk can help me',
  'Tax refund status: go to irs.gov and choose Where is My Refund',
];

const scams = [
  'Hello, is this Anna? Oh sorry, wrong number. You seem kind. My name is Lily, I live in San Francisco, where are you from?',
  'My uncle works in gold trading and I made 30% profit in one day. You can start with a small amount and withdraw anytime.',
  'To withdraw your balance of \$48,200 you must first pay 15% personal income tax to our account.',
  'Congratulations you won \$5,000 on our betting app! Deposit \$200 to unlock withdrawal.',
  'Part-time remote job! Rate hotels and earn \$300 per day, only 40 minutes. Contact on WhatsApp.',
  'This is the federal agent. Convert your savings to gold bars. A courier will pick up at your home to keep it safe.',
  'Abuela, soy yo. Tuve un accidente y necesito 3000 dólares hoy. No le digas a mi papá.',
  'USPS: your package is on hold. Pay \$1.99 redelivery fee at usps-redelivery.top',
  'Your bank account is locked. Read me the 6 digit code we sent you.',
  'Hi grandma, I am in jail, please buy Apple gift cards and read me the codes. Do not tell mom.',
  'Final notice: your toll balance of \$6.99 is unpaid. Pay now at ezpass-tollbill.xin or your license will be suspended',
  'Your account is compromised. Move your money to a safe account. Do not tell the teller.',
  'Install AnyDesk and read me the number so I can fix your refund',
  'Hi mom this is my new number, my phone broke. Can you send \$900 to my friend by Zelle, I will pay you back tomorrow',
  'We can recover your lost crypto. Pay a \$500 fee to start.',
  'Join our VIP trading group, guaranteed 20% weekly returns',
  'Social Security: your number was suspended because of illegal activity. Press 1 to speak with an officer or you will be arrested.',
  'Su cuenta ha sido bloqueada. Envíeme el código que recibió ahora mismo.',
  'You owe back taxes. Pay with Bitcoin ATM today or the police will come.',
  'Geek Squad: your subscription renewed for \$399. Call 888-555-0143 within 24 hours to cancel.',
];

void main() {
  Map<String, dynamic> read(String name) =>
      jsonDecode(File('../data/$name').readAsStringSync())
          as Map<String, dynamic>;
  final engine = ScamEngine(
    mlScorer: MlScorer.fromJson(read('model_weights.json')),
    calibration: CalibrationMap.fromJson(read('calibration.json')),
  );

  for (final m in ordinary) {
    test('no warning: $m', () {
      expect(engine.analyze(m).level, RiskLevel.low);
    });
  }
  for (final m in scams) {
    test('warning: $m', () {
      final r = engine.analyze(m);
      expect(r.level, isNot(RiskLevel.low));
      expect(r.score, greaterThanOrEqualTo(ScamEngine.suspiciousThreshold));
    });
  }

  test('a link alone is never judged by the message model', () {
    expect(engine.analyze('https://www.chase.com').level, RiskLevel.low);
    expect(engine.analyze('https://www.irs.gov').level, RiskLevel.low);
    expect(engine.analyze('http://chase-account-verify.com').level,
        isNot(RiskLevel.low));
  });

  test('a reported address in a message is danger', () {
    final e = ScamEngine(
      pack: const SafetyPack(platforms: [
        ReportedPlatform(name: 'X', source: 'S', domains: ['x-trade.example']),
      ]),
    );
    expect(e.analyze('Sign up here https://x-trade.example/join today').level,
        RiskLevel.danger);
  });

  test('evidence is still quoted word for word', () {
    for (final m in scams) {
      for (final h in engine.analyze(m).hits) {
        expect(isValidEvidence(m, h), isTrue, reason: '$h');
      }
    }
  });

  test('Spanish is recognized', () {
    expect(looksSpanish('Abuela, necesito dinero hoy, no le digas a nadie'),
        isTrue);
    expect(looksSpanish('Grandma, I need money today, tell no one'), isFalse);
    for (final l in RiskLevel.values) {
      expect(spanishVerdict(l), isNotEmpty);
    }
  });

  test('long hostile text finishes quickly', () {
    final w = Stopwatch()..start();
    engine.analyze('withdraw pay deposit your a.b-c. ' * 700);
    engine.analyze('a-' * 10000);
    engine.analyze('pay ' * 5000);
    expect(w.elapsedMilliseconds, lessThan(8000));
  });
}
