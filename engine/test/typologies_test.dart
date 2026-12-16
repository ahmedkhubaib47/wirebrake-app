import 'package:test/test.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

void main() {
  final engine = ScamEngine();

  bool hasTypology(String text, String id) =>
      engine.analyze(text).typologies.any((t) => t.id == id);

  final examples = <String, String>{
    'grandparent_distress':
        'Hi Grandma, it is me, I lost my phone. I have been arrested, '
            'please send bail money and do not tell Mom.',
    'bank_impersonation':
        'Someone from the fraud department said there is a suspicious '
            'transaction and told me to move my money to a safe account.',
    'government_impersonation':
        'The IRS says I owe back taxes and there is a warrant for my '
            'arrest unless I pay the penalty now.',
    'tech_support':
        'A pop-up said my computer is infected. Microsoft support told '
            'me to install AnyDesk so they could connect to my computer.',
    'toll_fee':
        'Final notice: you have an unpaid toll balance on your E-ZPass. '
            'Pay your toll now to avoid a late fee.',
    'delivery': 'USPS: your package could not be delivered. Confirm your '
        'delivery address and pay a small fee to redeliver it.',
    'investment_crypto':
        'Guaranteed returns of 8 percent a month. Join our token '
            'presale and send money to the wallet address.',
    'romance': 'My online partner is overseas and his account is restricted. '
        'He says couples help each other and asked me to send money.',
    'employment_task':
        'I was recruited online as a mystery shopper. Deposit the check '
            'for my first assignment and send the rest on.',
    'recovery_scam':
        'A recovery agent says they can get your money back. Pay an '
            'upfront fee to release your funds.',
  };

  examples.forEach((id, text) {
    test('detects $id', () {
      expect(hasTypology(text, id), isTrue, reason: text);
    });
  });

  test('typologies are sorted by confidence, strongest first', () {
    final result = engine.analyze(
        'The IRS fraud department says your account is locked, you owe '
        'back taxes, move your money to a safe account right now.');
    final confidences = result.typologies.map((t) => t.confidence).toList();
    final sorted = [...confidences]..sort((a, b) => b.compareTo(a));
    expect(confidences, sorted);
    for (final t in result.typologies) {
      expect(t.confidence, inInclusiveRange(0.3, 1.0));
      expect(t.name, isNotEmpty);
    }
  });

  test('benign text matches no typology', () {
    final result = engine.analyze(
        'Hi Sarah, thanks for lunch yesterday. The garden tomatoes are '
        'finally ripe, come by this weekend and take some home.');
    expect(result.typologies, isEmpty);
  });

  test('a single weak mention stays below threshold', () {
    // Merely mentioning a bank or a package is not a typology match.
    expect(
        hasTypology('I went to the bank this morning.', 'bank_impersonation'),
        isFalse);
    expect(hasTypology('The package arrived on Tuesday, thanks!', 'delivery'),
        isFalse);
  });
}
