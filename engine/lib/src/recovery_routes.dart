/// Who can still act on a payment, for each way of paying (v5.0).
///
/// Each route names its source and the day it was read. Where the source
/// gives no instruction, the route says so in [RecoveryRoute.checked] and
/// stays with "contact the provider through a number you already have".
/// No route promises money back or gives a deadline.
library;

import 'case_file.dart' show SharedThing;

const recoveryContentVersion = '2026-12-25';

enum RecoveryMethod {
  bankTransfer('Bank transfer or bank wire'),
  zelle('Zelle'),
  paymentApp('Venmo, Cash App or PayPal'),
  moneyTransfer('Western Union, MoneyGram or Ria'),
  creditCard('Credit card'),
  debitCard('Debit card'),
  giftCard('Gift cards'),
  crypto('Crypto, from an app or website'),
  cryptoAtm('Crypto machine'),
  mailedCash('Cash by U.S. mail'),
  shippedCash('Cash by FedEx or UPS'),
  handedCash('Cash or gold handed to someone'),
  check('Check'),
  unsure('I’m not sure');

  const RecoveryMethod(this.label);
  final String label;
}

class GuidanceSource {
  const GuidanceSource(this.name, this.url, this.read);

  final String name;
  final String url;

  /// The day a person or tool last read the page.
  final String read;
}

const ftcScammed = GuidanceSource(
  'FTC, What To Do if You Were Scammed',
  'https://consumer.ftc.gov/articles/what-do-if-you-were-scammed',
  '2026-12-25',
);
const ftcWire = GuidanceSource(
  'FTC, What To Know Before You Wire Money',
  'https://consumer.ftc.gov/articles/what-know-you-wire-money',
  '2026-12-25',
);
const ftcPaymentApps = GuidanceSource(
  'FTC, Mobile Payment Apps',
  'https://consumer.ftc.gov/articles/'
      'mobile-payment-apps-how-avoid-scam-when-you-use-one',
  '2026-12-25',
);
const ftcUnexpectedCalls = GuidanceSource(
  'FTC, How to handle unexpected calls',
  'https://consumer.ftc.gov/consumer-alerts/2026/01/'
      'how-handle-unexpected-calls-claim-your-money-risk',
  '2026-12-25',
);
const ftcMoveMoney = GuidanceSource(
  'FTC, Did someone tell you to move your money?',
  'https://www.consumer.ftc.gov/consumer-alerts/2024/01/'
      'did-someone-tell-you-move-or-transfer-your-money-it-could-be-scam',
  '2026-12-25',
);
const ic3WithdrawalFees = GuidanceSource(
  'FBI warning about fake investment sites',
  'https://www.ic3.gov/PSA/2023/PSA230314',
  '2026-12-25',
);
const ic3Investment = GuidanceSource(
  'FBI, Investment fraud',
  'https://www.ic3.gov/CrimeInfo/Investment',
  '2026-12-25',
);

const cfpbComplaint = GuidanceSource(
  'CFPB, Submit a complaint',
  'https://www.consumerfinance.gov/complaint/',
  '2026-12-26',
);
const cfpbUnauthorized = GuidanceSource(
  'CFPB, Electronic Fund Transfers FAQs',
  'https://www.consumerfinance.gov/compliance/compliance-resources/'
      'deposit-accounts-resources/electronic-fund-transfers/'
      'electronic-fund-transfers-faqs/',
  '2026-12-26',
);
const scamwatchTalk = GuidanceSource(
  'Scamwatch (Australia), How to talk to a loved one',
  'https://www.scamwatch.gov.au/node/1461',
  '2026-12-26',
);
const aarpDenial = GuidanceSource(
  'AARP, When a loved one refuses to see it',
  'https://www.aarp.org/money/scams-fraud/victims-in-denial/',
  '2026-12-26',
);

class RecoveryRoute {
  const RecoveryRoute({
    required this.method,
    required this.who,
    required this.find,
    required this.sent,
    required this.ask,
    required this.source,
    this.bank = false,
    this.phone,
    this.keep,
    this.checked = true,
  });

  final RecoveryMethod method;

  /// The first thing to do, as a heading.
  final String who;

  /// Where a safe number or contact is found.
  final String find;

  /// Finishes "I sent ..." in the script.
  final String sent;

  /// The question to ask them.
  final String ask;

  /// The user's own bank or credit union is the one to contact.
  final bool bank;

  /// Only a number printed on [source].
  final String? phone;
  final String? keep;
  final GuidanceSource source;

  /// False when [source] has no instruction for this method.
  final bool checked;
}

const _askBank = 'Can you check its status, and whether it can be stopped or '
    'reversed?';

const recoveryRoutes = <RecoveryRoute>[
  RecoveryRoute(
    method: RecoveryMethod.bankTransfer,
    who: 'Contact your bank or credit union',
    find: 'Use the number on your card or statement, or your bank’s own app.',
    sent: 'a bank transfer',
    ask: _askBank,
    bank: true,
    source: ftcScammed,
  ),
  RecoveryRoute(
    method: RecoveryMethod.zelle,
    who: 'Contact your bank or credit union',
    find: 'Zelle payments come from your bank. Use the number on your card or '
        'statement, or your bank’s own app.',
    sent: 'a Zelle payment',
    ask: _askBank,
    bank: true,
    source: ftcScammed,
  ),
  RecoveryRoute(
    method: RecoveryMethod.paymentApp,
    who: 'Report it inside the payment app',
    find: 'Open the app you paid with and use its own help or chat. Don’t '
        'search the web for a support number.',
    sent: 'a payment in your app',
    ask: 'Can you reverse it?',
    source: ftcPaymentApps,
  ),
  RecoveryRoute(
    method: RecoveryMethod.moneyTransfer,
    who: 'Contact the money transfer company',
    find: 'Use the number on your receipt. Say the transfer was fraudulent.',
    sent: 'a money transfer',
    ask: 'Can you reverse it and return my money?',
    keep: 'Keep the receipt.',
    source: ftcWire,
  ),
  RecoveryRoute(
    method: RecoveryMethod.creditCard,
    who: 'Contact your card company',
    find: 'Use the number on the back of the card, or the card’s own app.',
    sent: 'a credit card payment',
    ask: 'Can you refund it, and do I need a new card?',
    bank: true,
    source: ftcScammed,
  ),
  RecoveryRoute(
    method: RecoveryMethod.debitCard,
    who: 'Contact your bank or credit union',
    find: 'Use the number on the back of the card, or your bank’s own app.',
    sent: 'a debit card payment',
    ask: 'Can you refund it, and do I need a new card?',
    bank: true,
    source: ftcScammed,
  ),
  RecoveryRoute(
    method: RecoveryMethod.giftCard,
    who: 'Contact the company on the gift card',
    find: 'Use the number on the back of the gift card.',
    sent: 'the numbers from a gift card',
    ask: 'Can you refund the card?',
    keep: 'Keep the card and the receipt.',
    source: ftcScammed,
  ),
  RecoveryRoute(
    method: RecoveryMethod.crypto,
    who: 'Contact the company you sent it from',
    find: 'Use the help section inside the app or website you used.',
    sent: 'crypto',
    ask: 'This was a fraudulent transaction. Can you reverse it?',
    keep: 'Save the transaction ID.',
    source: ftcScammed,
  ),
  RecoveryRoute(
    method: RecoveryMethod.cryptoAtm,
    who: 'Contact the company that runs the machine',
    find: 'The number is on the machine or your receipt.',
    sent: 'money through your machine',
    ask: 'This was a fraudulent transaction. Can you reverse it?',
    keep: 'Keep the receipt.',
    source: ftcScammed,
  ),
  RecoveryRoute(
    method: RecoveryMethod.mailedCash,
    who: 'Call the U.S. Postal Inspection Service',
    find: 'If the package hasn’t been delivered, the Postal Service may be '
        'able to intercept it for a fee.',
    sent: 'cash in the mail',
    ask: 'Can the package be stopped?',
    phone: '1-877-876-2455',
    keep: 'Have your tracking number ready.',
    source: ftcScammed,
  ),
  RecoveryRoute(
    method: RecoveryMethod.shippedCash,
    who: 'Contact the delivery company',
    find: 'Use the number on your receipt, or FedEx’s or UPS’s own app.',
    sent: 'a package with cash in it',
    ask: 'Can the package be stopped and sent back?',
    keep: 'Have your tracking number ready.',
    source: ftcScammed,
  ),
  RecoveryRoute(
    method: RecoveryMethod.handedCash,
    who: 'Call your local police',
    find: 'If someone is coming to you now, call 911 and don’t open the door.',
    sent: 'cash, which someone picked up',
    ask: 'How do I report it?',
    source: ftcScammed,
    checked: false,
  ),
  RecoveryRoute(
    method: RecoveryMethod.check,
    who: 'Contact your bank or credit union',
    find: 'Use the number on your statement or your bank’s own app.',
    sent: 'a check',
    ask: 'Has it been paid, and can you stop it?',
    bank: true,
    source: ftcScammed,
    checked: false,
  ),
  RecoveryRoute(
    method: RecoveryMethod.unsure,
    who: 'Start with your bank or credit union',
    find: 'Use the number on your card or statement. They can see how the '
        'money left your account.',
    sent: 'money',
    ask: 'Can you tell me how it was sent, and whether it can be stopped?',
    bank: true,
    source: ftcScammed,
    checked: false,
  ),
];

RecoveryRoute recoveryRoute(RecoveryMethod method) =>
    recoveryRoutes.firstWhere((r) => r.method == method);

/// Whether the user made the payment. The script must match the truth.
enum WhoPaid {
  me('I made it, because I was misled'),
  notMe('I didn’t make it'),
  unsure('I’m not sure');

  const WhoPaid(this.label);
  final String label;
}

/// Words to say. They never coach anyone to claim something untrue.
String recoveryScript(RecoveryRoute route, WhoPaid who) => switch (who) {
      WhoPaid.me => 'I sent ${route.sent} because someone misled me. '
          '${route.ask} What should I do next?',
      WhoPaid.notMe => 'There is a payment I didn’t make. Can you check it, '
          'and tell me how to report it? What should I do next?',
      WhoPaid.unsure => 'There is a payment I’m not sure about. Can you tell '
          'me when and how it was made? What should I do next?',
    };

/// Steps to protect accounts after something was shared.
class ProtectStep {
  const ProtectStep(this.id, this.title, this.detail, this.source);

  final String id;
  final String title;
  final String detail;
  final GuidanceSource source;
}

List<ProtectStep> protectSteps(Set<SharedThing> shared) => [
      if (shared.contains(SharedThing.screen))
        const ProtectStep(
          'other_device',
          'Use a different phone or computer',
          'Someone may still see this one. Turn off its Wi-Fi, and make your '
              'calls from another phone if you can.',
          ftcScammed,
        ),
      if (shared.isNotEmpty)
        const ProtectStep(
          'tell_bank',
          'Tell your bank what was shared',
          'Use the number on your card or statement. Ask them to check your '
              'accounts.',
          ftcMoveMoney,
        ),
      if (shared.contains(SharedThing.code) ||
          shared.contains(SharedThing.password) ||
          shared.contains(SharedThing.screen))
        const ProtectStep(
          'password',
          'Change your passwords',
          'Start with your bank and email. Change it anywhere else you used '
              'the same one, and turn on two-step sign-in.',
          ftcScammed,
        ),
      if (shared.contains(SharedThing.screen))
        const ProtectStep(
          'scan',
          'Get the device checked',
          'Update its security software and run a scan. Someone you know, or '
              'the device’s maker, can help.',
          ftcScammed,
        ),
      if (shared.contains(SharedThing.identity))
        const ProtectStep(
          'identity',
          'Go to IdentityTheft.gov',
          'Type the address yourself. It gives you a plan for a shared Social '
              'Security number.',
          ftcScammed,
        ),
    ];
