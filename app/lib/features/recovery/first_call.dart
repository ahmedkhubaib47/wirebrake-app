import 'package:intl/intl.dart';

import '../brake/brake_screen.dart';
import 'incident_report.dart';

/// How a payment is said in a sentence, for example "with gift cards".
String? paymentWords(PaymentType? type) => switch (type) {
  PaymentType.wire => 'by wire transfer',
  PaymentType.p2p => 'with a payment app',
  PaymentType.giftCard => 'with gift cards',
  PaymentType.crypto => 'in crypto',
  PaymentType.cryptoAtm => 'at a crypto machine',
  PaymentType.cashCourier => 'in cash, handed to a courier',
  PaymentType.overnightMail => 'in cash, sent by mail',
  PaymentType.creditCard => 'with my card',
  PaymentType.check => 'by check',
  PaymentType.other || null => null,
};

/// Who can still stop the money for each way of paying. The detailed,
/// sourced steps follow this on the screen.
class FirstCall {
  const FirstCall(this.who, this.where, {this.bank = false});

  final String who;

  /// Where to find a number that is safe to use.
  final String where;

  /// The user's own bank is the one to call.
  final bool bank;
}

FirstCall firstCall(PaymentType type) => switch (type) {
  PaymentType.wire => const FirstCall(
    'Call your bank first',
    'Say "wire recall". If you used a wire service, call that company '
        'using the number on your receipt.',
    bank: true,
  ),
  PaymentType.p2p => const FirstCall(
    'Call your bank first',
    'Then report the payment inside the app you used. Do not search the '
        'web for a support number.',
    bank: true,
  ),
  PaymentType.creditCard => const FirstCall(
    'Call the number on your card first',
    'Ask them to dispute the charge and send you a new card.',
    bank: true,
  ),
  PaymentType.check => const FirstCall(
    'Call your bank first',
    'Ask for a stop payment on the check.',
    bank: true,
  ),
  PaymentType.giftCard => const FirstCall(
    'Call the gift card company first',
    'The number is on the back of the card. Keep the card and the receipt '
        'in your hand.',
  ),
  PaymentType.crypto => const FirstCall(
    'Contact the crypto exchange first',
    'Use the help section inside the app you sent from. Have the '
        'transaction ID ready.',
  ),
  PaymentType.cryptoAtm => const FirstCall(
    'Call the machine\'s company first',
    'The number is on your receipt or on the machine. Have the receipt '
        'ready.',
  ),
  PaymentType.cashCourier => const FirstCall(
    'Call your local police first',
    'If a courier is still coming, call 911 and do not open the door.',
  ),
  PaymentType.overnightMail => const FirstCall(
    'Call the delivery company first',
    'Use the number on your receipt and ask them to stop the package.',
  ),
  PaymentType.other => const FirstCall(
    'Call your bank first',
    'Ask them to stop the payment and watch your account.',
    bank: true,
  ),
};

/// Words to read out on that call. Leaves a gap where the user has not
/// filled something in.
String callScript({
  required PaymentType type,
  DateTime? paidAt,
  String? amount,
}) {
  final value = amount?.trim() ?? '';
  final way = paymentWords(type);
  return [
    'I was tricked into sending money.',
    'I sent ${value.isEmpty ? 'a payment' : _money(value)}'
        '${way == null ? '' : ' $way'}'
        '${paidAt == null ? '' : ' on ${DateFormat('MMMM d, h:mm a').format(paidAt)}'}.',
    'Please stop it or get it back, and mark it as fraud.',
    'Please give me a reference number.',
  ].join(' ');
}

String _money(String value) =>
    RegExp(r'^[0-9]').hasMatch(value) ? '\$$value' : value;

/// The incident report as plain text, to paste into a bank message, an
/// online report form, or an email. Empty answers are left out.
String incidentReportText(IncidentReportData data) {
  final lines = <String>['Fraud report', ''];
  void add(String label, String value) {
    if (value.trim().isNotEmpty) lines.add('$label: ${value.trim()}');
  }

  add('How I paid', data.railLabel);
  final at = data.paidAt;
  if (at != null) add('When', DateFormat('MMMM d, y, h:mm a').format(at));
  add('Amount', data.amount.trim().isEmpty ? '' : _money(data.amount.trim()));
  add('Who received it', data.payee);
  add('Transaction IDs', data.transactionIds);
  add('Call reference numbers', data.callReferenceNumbers);
  if (data.timeline.trim().isNotEmpty) {
    lines
      ..add('')
      ..add('What happened:')
      ..add(data.timeline.trim());
  }
  return lines.join('\n');
}
