/// What to do next, decided from what the user reports (v5.0).
///
/// No classifier is used here. [adviseOnCase] does not accept a score, so a
/// model can neither raise nor lower this advice, and it works when every
/// model is missing. Each result names the fact it rests on, why that fact
/// matters, one main action, and another way if the first is not possible.
library;

import 'after_report.dart';
import 'case_file.dart';
import 'recovery_routes.dart';

const guidanceVersion = '6.0.0';

enum NextAction {
  helpWithEarlier('Get help with money already sent'),
  contactBank('Contact my bank'),
  contactKnown('Call a number I already had'),
  compareDetails('Compare the old and new details'),
  privateCard('Show this to bank staff'),
  askSomeone('Ask someone I trust'),
  secureAccounts('Protect my accounts'),
  wait('I’ll wait'),
  finishReview('Finish my review');

  const NextAction(this.label);
  final String label;
}

class Guidance {
  const Guidance({
    required this.rule,
    required this.headline,
    required this.fact,
    required this.why,
    required this.action,
    required this.fallback,
    this.source,
    this.urgent = true,
  });

  /// Stable name, used in tests and the maintenance notes.
  final String rule;
  final String headline;

  /// What the user told us.
  final String fact;
  final String why;
  final NextAction action;
  final NextAction fallback;
  final GuidanceSource? source;
  final bool urgent;
}

/// Advice for [c], most important first. Never empty.
List<Guidance> adviseOnCase(CaseFile c) {
  final paid = c.paid;
  final result = <Guidance>[
    if (c.shared.isNotEmpty)
      const Guidance(
        rule: 'access_shared',
        headline: 'Protect your accounts now.',
        fact: 'You shared something that can open an account.',
        why: 'Someone may be able to use it.',
        action: NextAction.secureAccounts,
        fallback: NextAction.contactBank,
        source: ftcScammed,
      ),
    if (c.pressures.contains(Pressure.safeAccount) ||
        c.reason == DemandReason.protectAccount)
      Guidance(
        rule: 'move_to_protect',
        headline: 'Keep your money where it is.',
        fact: c.pressures.contains(Pressure.safeAccount)
            ? 'They gave you a “safe” account to use.'
            : 'They say you must pay to protect your account.',
        why: 'The FTC says being told to move money to protect it is a scam.',
        action: NextAction.contactBank,
        fallback: NextAction.askSomeone,
        source: ftcMoveMoney,
      ),
    if (c.reason == DemandReason.withdraw)
      Guidance(
        rule: 'fee_to_withdraw',
        headline: 'Don’t send another payment to unlock your money.',
        fact: 'They want money before you can take yours out.',
        why: 'A demand for more money before you can withdraw is a warning '
            'sign.',
        // Help with what was already sent does not wait for a decision.
        action: NextAction.helpWithEarlier,
        fallback: NextAction.contactBank,
        source: ic3WithdrawalFees,
      ),
    if (c.pressures.contains(Pressure.coached))
      const Guidance(
        rule: 'coached_for_bank',
        headline: 'Ask the bank for a private word.',
        fact: 'They told you what to say to the bank.',
        why: 'The FTC calls being told to lie about a transfer a clear sign '
            'of a scam.',
        action: NextAction.privateCard,
        fallback: NextAction.contactBank,
        source: ftcMoveMoney,
      ),
    if (c.pressures.contains(Pressure.secrecy) ||
        c.pressures.contains(Pressure.onTheLine) ||
        c.pressures.contains(Pressure.screenControl))
      Guidance(
        rule: 'cut_off_from_help',
        headline: c.pressures.contains(Pressure.screenControl)
            ? 'Use a different phone to get help.'
            : 'End the call, then talk to someone you choose.',
        fact: c.pressures.contains(Pressure.screenControl)
            ? 'They can see or control your screen.'
            : c.pressures.contains(Pressure.secrecy)
                ? 'They told you to keep it secret.'
                : 'They want you to stay on the phone.',
        why: 'It keeps you from checking with anyone else.',
        action: NextAction.askSomeone,
        fallback: NextAction.contactBank,
        source: ftcUnexpectedCalls,
      ),
    if (c.reason == DemandReason.detailsChanged)
      const Guidance(
        rule: 'details_changed',
        headline: 'Check the new details before you pay.',
        fact: 'The payment details changed.',
        why: 'Details do change, and people also fake a change. A message '
            'can’t tell you which.',
        action: NextAction.contactKnown,
        fallback: NextAction.compareDetails,
        urgent: false,
      ),
    if (paid &&
        c.reason != DemandReason.withdraw &&
        (c.reason != null || c.pressures.isNotEmpty || c.shared.isNotEmpty))
      const Guidance(
        rule: 'earlier_payments',
        headline: 'You can ask for help with earlier payments now.',
        fact: 'You have already sent money.',
        why: 'You don’t have to decide about the new request first.',
        action: NextAction.helpWithEarlier,
        fallback: NextAction.contactBank,
        source: ftcScammed,
      ),
    if (c.reason == DemandReason.somethingElse ||
        c.reason == DemandReason.unsure)
      const Guidance(
        rule: 'unclear_request',
        headline: 'You don’t have to decide now.',
        fact: 'You’re not sure why they want more money.',
        why: 'You can check with someone who isn’t part of it.',
        action: NextAction.contactBank,
        fallback: NextAction.wait,
        source: ftcUnexpectedCalls,
        urgent: false,
      ),
  ];
  if (result.isNotEmpty) return result;
  // Several payments, a large total, or a steady pace are not signs by
  // themselves: tuition and rent look the same.
  return const [
    Guidance(
      rule: 'nothing_reported',
      headline: 'You can finish your review.',
      fact: 'You didn’t report any pressure or a change.',
      why: 'WireBrake can’t confirm who is asking. If anything feels off, '
          'check another way.',
      action: NextAction.finishReview,
      fallback: NextAction.contactKnown,
      urgent: false,
    ),
  ];
}

/// The money, in sentences. Only what the user entered.
List<String> moneyStatement(CaseFile c) => [
      for (final t in c.totals) ..._statement(c, t),
    ];

List<String> _statement(CaseFile c, CaseTotals t) {
  String money(int minor) => formatMoney(minor, t.currency);
  final about = t.approximate ? 'about ' : '';
  final more = t.unknownPayments;
  final purpose = switch (c.reason) {
    DemandReason.withdraw => ' to release your money',
    DemandReason.protectAccount => ' to protect your account',
    _ => '',
  };
  return [
    if (t.sent > 0)
      'You’ve sent $about${money(t.sent)} so far.'
          '${more == 0 ? '' : ' That leaves out $more '
              '${more == 1 ? 'payment' : 'payments'} with no amount.'}'
    else if (more > 0)
      'You’ve sent money. The amount isn’t entered.',
    if (t.returned > 0)
      '${money(t.returned)} came back. $about${money(t.outstanding)} has not.',
    if (t.disputed > 0)
      '${money(t.disputed)} is in dispute. That is not the same as returned.',
    if (t.requested > 0)
      'They’re asking for ${t.sent > 0 ? 'another ' : ''}'
          '${money(t.requested)}$purpose.'
    else if (t.unknownRequests > 0)
      'They’re asking for more money$purpose.',
    if (t.ifPaid case final total?)
      'Paying again would bring the total ${t.returned > 0 ? 'sent ' : ''}'
          'to $about${money(total)}.',
  ];
}

/// The one thing to pick up when a saved case is opened again.
class OpenAction {
  const OpenAction(this.text, this.action);

  final String text;
  final OpenStep action;
}

enum OpenStep {
  sayWhatHappened,
  secureAccounts,
  contactProvider,
  tryAnotherRoute,
  sayWhatYouLearned,
  checkRequest,
  followUp,
  followReport,
  none,
}

OpenAction nextOpenAction(CaseFile c, DateTime now) {
  bool reached(ContactKind kind) => c.contacts
      .any((a) => a.kind == kind && a.outcome == ContactOutcome.reached);
  final last = c.contacts.isEmpty ? null : c.contacts.last;
  if (c.awaitingAnswer != null) {
    return const OpenAction(
        'Say what happened with your call', OpenStep.sayWhatHappened);
  }
  if (protectSteps(c.shared).any((s) => !c.doneSteps.contains(s.id))) {
    return const OpenAction('Protect your accounts', OpenStep.secureAccounts);
  }
  if (last?.outcome == ContactOutcome.noAnswer) {
    return const OpenAction(
        'Try another way to reach them', OpenStep.tryAnotherRoute);
  }
  if (dueReport(c.reports, now) case final due?) {
    return OpenAction('Follow up today: ${due.whoText}', OpenStep.followReport);
  }
  // Only listing payments, as for tuition or rent, is not a problem to fix.
  final trouble = c.reason != null ||
      c.pressures.isNotEmpty ||
      c.shared.isNotEmpty ||
      c.methods.isNotEmpty ||
      c.payments.any((p) => p.disputed);
  if (c.paid &&
      trouble &&
      c.reports.isEmpty &&
      !reached(ContactKind.bank) &&
      !reached(ContactKind.provider)) {
    return const OpenAction(
        'Ask for help with money already sent', OpenStep.contactProvider);
  }
  if (c.wait case final plan? when plan.learned == null && plan.over(now)) {
    return const OpenAction(
        'Your wait is over. Say what you learned', OpenStep.sayWhatYouLearned);
  }
  if (c.followUp.isNotEmpty && !c.followUpDone) {
    return OpenAction(c.followUp, OpenStep.followUp);
  }
  if (c.openRequests.isNotEmpty) {
    return const OpenAction(
        'Check the new request another way', OpenStep.checkRequest);
  }
  return const OpenAction('Nothing is waiting', OpenStep.none);
}
