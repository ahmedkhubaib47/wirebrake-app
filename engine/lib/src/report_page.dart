/// One page of facts to copy into a bank, FTC, or FBI form (v6).
///
/// It holds only what the user entered, in the order forms ask for it, and
/// ends with what is still missing. Nothing is filled in or guessed.
library;

import 'case_file.dart';

String _day(DateTime at) => '${at.year}-${'${at.month}'.padLeft(2, '0')}-'
    '${'${at.day}'.padLeft(2, '0')}';

String reportPage(CaseFile c, {bool notes = false}) {
  final people = {for (final r in c.recipients) r.id: r.name};
  final payments = [...c.payments]..sort((a, b) {
      final x = a.at, y = b.at;
      if (x == null || y == null) return x == y ? 0 : (x == null ? 1 : -1);
      return x.compareTo(y);
    });
  String amount(CaseEntry e) => e.minor == null
      ? 'amount not entered'
      : '${e.approximate ? 'about ' : ''}${formatMoney(e.minor!, e.currency)}';
  final missing = missingForForms(c);
  return [
    'FACTS FOR A REPORT',
    'Written down by the person who paid. WireBrake did not check them.',
    '',
    'PAYMENTS',
    if (payments.isEmpty) 'None entered.',
    for (final (i, p) in payments.indexed)
      [
        '${i + 1}. ${p.at == null ? 'Date not entered' : _day(p.at!)}',
        amount(p),
        if (p.previousTotal) 'total of earlier payments',
        if (p.method case final m?) m.label,
        if (people[p.recipientId] case final to?) 'to $to',
        if (p.reference.isNotEmpty) 'number ${p.reference}',
        if (p.returnedMinor > 0)
          '${formatMoney(p.returnedMinor, p.currency)} came back',
      ].join(', '),
    for (final t in c.totals)
      if (t.sent > 0)
        'Total sent: ${t.approximate ? 'about ' : ''}'
            '${formatMoney(t.sent, t.currency)}. Not returned: '
            '${formatMoney(t.outstanding, t.currency)}.',
    if (c.whoPaid case final who?) 'Who made the payment: ${who.label}.',
    '',
    'WHO GOT THE MONEY, OR ASKED FOR IT',
    if (c.recipients.isEmpty) 'None entered.',
    for (final r in c.recipients)
      '- ${r.name}${r.details.isEmpty ? '' : ': ${r.details}'}',
    '',
    'WHAT THEY SAID OR DID',
    if (c.reason == null && c.pressures.isEmpty && c.openRequests.isEmpty)
      'None entered.',
    if (c.reason case final reason?) '- Why they wanted money: ${reason.label}',
    for (final p in c.pressures) '- ${p.label}',
    for (final e in c.openRequests) '- Asked for ${amount(e)}. Not paid.',
    if (c.shared.isNotEmpty) ...[
      '',
      'WHAT I SHARED',
      for (final s in c.shared) '- ${s.label}',
    ],
    '',
    'WHO I HAVE TOLD',
    if (c.reports.isEmpty) 'None entered.',
    for (final r in c.reports)
      [
        '- ${_day(r.at)}: ${r.whoText}',
        if (r.name.isNotEmpty) ' (${r.to.label})',
        if (r.reference.isNotEmpty) ', reference ${r.reference}',
        '. ${r.answer.label}.',
      ].join(),
    if (notes && c.notes.trim().isNotEmpty) ...[
      '',
      'MY NOTES',
      c.notes.trim(),
    ],
    if (missing.isNotEmpty) ...[
      '',
      'STILL MISSING',
      for (final m in missing) '- $m',
    ],
  ].join('\n');
}

/// What forms usually ask for that this case does not have yet.
List<String> missingForForms(CaseFile c) {
  int count(bool Function(CaseEntry) test) => c.payments.where(test).length;
  String many(int n) => n == 1 ? '1 payment' : '$n payments';
  final noDate = count((p) => p.at == null && !p.previousTotal);
  final noAmount = count((p) => p.minor == null);
  final noMethod = count((p) => p.method == null);
  final noNumber = count((p) => p.reference.isEmpty && !p.previousTotal);
  return [
    if (c.payments.isEmpty) 'The payments, with a date and amount for each',
    if (noDate > 0) 'The date of ${many(noDate)}',
    if (noAmount > 0) 'The amount of ${many(noAmount)}',
    if (noMethod > 0)
      'How ${many(noMethod)} was sent'
          .replaceFirst('payments was', 'payments were'),
    if (noNumber > 0) 'The receipt or transaction number of ${many(noNumber)}',
    if (c.recipients.isEmpty)
      'A name for the person or company that got the money'
    else if (c.recipients.every((r) => r.details.isEmpty))
      'Their phone number, email, website or account',
  ];
}
