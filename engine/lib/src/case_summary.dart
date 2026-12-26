/// A plain-text summary the user can read before sharing (v5.0).
///
/// Three kinds of statement are kept apart: what the user said, what the
/// app itself saw, and what the app suggested. Names, notes, and messages
/// are left out unless the user adds them.
library;

import 'case_file.dart';
import 'guidance.dart';

class SummaryChoices {
  const SummaryChoices({
    this.names = false,
    this.notes = false,
    this.messages = false,
  });

  final bool names;
  final bool notes;
  final bool messages;
}

String _day(DateTime at) => '${at.year}-${'${at.month}'.padLeft(2, '0')}-'
    '${'${at.day}'.padLeft(2, '0')}';

/// Long digit runs can be account, card, or phone numbers.
String _maskDigits(String text) => text.replaceAllMapped(
    RegExp(r'\d(?:[ -]?\d){5,}'),
    (m) => '[number ending ${m[0]!.substring(m[0]!.length - 2)}]');

String caseSummary(CaseFile c, SummaryChoices choose) {
  final people = {for (final (i, r) in c.recipients.indexed) r.id: i + 1};
  String to(CaseEntry e) {
    final number = people[e.recipientId];
    if (number == null) return '';
    final name = c.recipients.firstWhere((r) => r.id == e.recipientId).name;
    return choose.names ? ', to $name' : ', to person $number';
  }

  String line(CaseEntry e) {
    final amount = e.minor == null
        ? 'amount not entered'
        : '${e.approximate ? 'about ' : ''}${formatMoney(e.minor!, e.currency)}';
    return [
      if (e.at != null) '${_day(e.at!)}: ',
      e.kind == EntryKind.request ? 'Asked for $amount' : 'Sent $amount',
      if (e.previousTotal) ' in total before this list',
      if (e.method != null) ', ${e.method!.label}',
      to(e),
      if (e.returnedMinor > 0)
        '. ${formatMoney(e.returnedMinor, e.currency)} came back',
      if (e.disputed) '. In dispute',
    ].join();
  }

  final said = [
    if (c.reason != null) 'Why they want more: ${c.reason!.label}',
    for (final p in c.pressures) p.label,
    if (c.shared.isNotEmpty)
      'I shared: ${c.shared.map((s) => s.label.toLowerCase()).join(', ')}',
    for (final e in c.entries)
      if (e.paidAs == null) line(e),
    for (final a in c.contacts)
      if (a.kind != ContactKind.trustedPerson &&
          a.outcome != ContactOutcome.opened)
        '${_day(a.at)}: ${_who(a.kind)}. ${_told(a.outcome)}',
  ];
  final seen = [
    for (final a in c.contacts)
      if (a.kind != ContactKind.trustedPerson &&
          a.outcome == ContactOutcome.opened)
        '${_day(a.at)}: the dialer was opened for ${_who(a.kind)}. Whether a '
            'call was made is not known.',
  ];
  return [
    'Summary from WireBrake',
    'Amounts and events were entered by the user. WireBrake did not check '
        'them with any bank.',
    '',
    'WHAT I SAID HAPPENED',
    if (said.isEmpty) 'Nothing entered.',
    for (final s in said) '- $s',
    for (final s in moneyStatement(c)) '- $s',
    if (seen.isNotEmpty) ...[
      '',
      'WHAT THE APP RECORDED',
      for (final s in seen) '- $s',
    ],
    '',
    'WHAT THE APP SUGGESTED',
    for (final g in adviseOnCase(c)) '- ${g.headline}',
    if (choose.notes && c.notes.trim().isNotEmpty) ...[
      '',
      'MY NOTES',
      _maskDigits(c.notes.trim()),
    ],
    if (choose.messages && c.messages.isNotEmpty) ...[
      '',
      'MESSAGES I SAVED',
      for (final m in c.messages) '- ${_maskDigits('${m['text'] ?? ''}')}',
    ],
  ].join('\n');
}

String _who(ContactKind kind) => switch (kind) {
      ContactKind.bank => 'my bank',
      ContactKind.provider => 'the payment company',
      ContactKind.trustedPerson => 'someone I trust',
      ContactKind.knownContact => 'a number I already had',
    };

String _told(ContactOutcome outcome) => switch (outcome) {
      ContactOutcome.reached => 'I reached someone.',
      ContactOutcome.noAnswer => 'I couldn’t get through.',
      ContactOutcome.notCalled => 'I haven’t called yet.',
      ContactOutcome.opened => '',
    };
