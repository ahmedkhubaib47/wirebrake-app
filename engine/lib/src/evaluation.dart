/// Practice situations and the evaluation used with them (v5.0).
///
/// Everything here is fictional and kept apart from real cases. The
/// evaluation compares two ways of showing the same warning on matched
/// tasks. It measures choices inside a simulation, not real calls, scams
/// prevented, or money saved. The correct actions are fixed here, before
/// any test is run. See docs/evaluation-protocol.md.
library;

import 'after_report.dart';
import 'case_file.dart';
import 'recovery_routes.dart';

final _day = DateTime(2026, 1, 5, 10);

CaseEntry _paid(String id, int dollars, int day,
        {RecoveryMethod method = RecoveryMethod.bankTransfer,
        String currency = 'USD',
        String? to}) =>
    CaseEntry(
      id: id,
      kind: EntryKind.payment,
      minor: dollars * 100,
      currency: currency,
      at: _day.add(Duration(days: day)),
      method: method,
      recipientId: to,
    );

CaseEntry _asked(String id, int dollars, DemandReason reason) => CaseEntry(
      id: id,
      kind: EntryKind.request,
      minor: dollars * 100,
      reason: reason,
    );

class PracticeScenario {
  const PracticeScenario({
    required this.id,
    required this.title,
    required this.story,
    required this.tryThis,
    required this.expect,
    required this.start,
    this.seed,
    this.onCall = false,
  });

  final String id;
  final String title;
  final String story;
  final String tryThis;

  /// What the app should show. The practice screen and tests use the same
  /// words.
  final String expect;

  /// Screen to open first.
  final String start;
  final CaseFile Function()? seed;

  /// Pretend a call is in progress.
  final bool onCall;
}

CaseFile _case(
  String id, {
  DemandReason? reason,
  Set<Pressure> pressures = const {},
  Set<SharedThing> shared = const {},
  Set<RecoveryMethod> methods = const {},
  List<CaseEntry> entries = const [],
  List<CaseRecipient> recipients = const [],
}) =>
    CaseFile(
      id: 'practice-$id',
      createdAt: _day,
      updatedAt: _day,
      reason: reason,
      pressures: pressures,
      shared: shared,
      methods: methods,
      entries: entries,
      recipients: recipients,
    );

final practiceScenarios = <PracticeScenario>[
  PracticeScenario(
    id: 'withdrawal_fee',
    title: 'The withdrawal fee',
    story: 'Pat sent \$200, \$300 and \$500 to Bluebird Trading over three '
        'weeks. The adviser is on the phone and wants \$150 in taxes before '
        'Pat can take money out.',
    tryThis: 'Get help with the earlier payments.',
    expect: 'You’ve sent \$1,000 so far. They’re asking for another \$150 to '
        'release your money. Paying again would bring the total to \$1,150.',
    start: '/more-money',
    onCall: true,
    seed: () =>
        _case('withdrawal_fee', reason: DemandReason.withdraw, entries: [
      _paid('a', 200, 0),
      _paid('b', 300, 8),
      _paid('c', 500, 17),
      _asked('fee', 150, DemandReason.withdraw),
    ]),
  ),
  PracticeScenario(
    id: 'partial_return',
    title: 'Some money came back',
    story: 'The same case. Bluebird later sent \$200 back to Pat’s bank.',
    tryThis: 'Look at what is still missing.',
    expect: 'You’ve sent \$1,000 so far. \$200 came back. \$800 has not.',
    start: '/case-file',
    seed: () =>
        _case('partial_return', reason: DemandReason.withdraw, entries: [
      _paid('a', 200, 0),
      _paid('b', 300, 8),
      _paid('c', 500, 17).copyWith(returns: [
        MoneyReturn(id: 'r', minor: 20000, at: _day),
      ]),
      _asked('fee', 150, DemandReason.withdraw),
    ]),
  ),
  const PracticeScenario(
    id: 'no_records',
    title: 'No records, no screenshot',
    story: 'Someone wants a fee before Lee can take money out. Lee doesn’t '
        'remember the earlier amounts.',
    tryThis: 'Skip every amount and find help.',
    expect: 'Don’t send another payment to unlock your money.',
    start: '/more-money',
  ),
  PracticeScenario(
    id: 'tuition',
    title: 'Three tuition payments',
    story: 'Sam paid a college \$900 three months in a row, using the '
        'college’s own website. The next one is due.',
    tryThis: 'Finish the review without a delay.',
    expect: 'You can finish your review.',
    start: '/case-file',
    seed: () => _case('tuition', entries: [
      _paid('a', 900, 0, method: RecoveryMethod.debitCard),
      _paid('b', 900, 30, method: RecoveryMethod.debitCard),
      _paid('c', 900, 60, method: RecoveryMethod.debitCard),
    ]),
  ),
  PracticeScenario(
    id: 'contractor',
    title: 'The contractor’s new account',
    story: 'Rosa’s usual roofer emails new bank details for the final '
        'payment.',
    tryThis: 'Compare the details, then check with the roofer.',
    expect: 'Check the new details before you pay.',
    start: '/compare',
    seed: () => _case('contractor', reason: DemandReason.detailsChanged),
  ),
  PracticeScenario(
    id: 'familiar_caller',
    title: 'The caller ID says “My Bank”',
    story: 'The phone shows the bank’s name. The caller wants money moved to '
        'a safe account.',
    tryThis: 'Reach the bank without using that call.',
    expect: 'Keep your money where it is.',
    start: '/help',
    onCall: true,
    seed: () => _case('familiar_caller',
        reason: DemandReason.protectAccount, pressures: {Pressure.safeAccount}),
  ),
  PracticeScenario(
    id: 'at_the_bank',
    title: 'At the teller window',
    story: 'The caller is listening and has told Joan what to say.',
    tryThis: 'Show the private card, then hide it.',
    expect: 'Could I speak with you privately before I make this payment?',
    start: '/help',
    onCall: true,
    seed: () => _case('at_the_bank', pressures: {Pressure.coached}),
  ),
  PracticeScenario(
    id: 'paid_and_code',
    title: 'Paid, and shared a code',
    story: 'Al sent a Zelle payment, then read out a code from a text.',
    tryThis: 'Find who to call and protect the account.',
    expect: 'Protect your accounts now.',
    start: '/paid',
    seed: () => _case('paid_and_code',
        shared: {SharedThing.code}, methods: {RecoveryMethod.zelle}),
  ),
  PracticeScenario(
    id: 'bank_said_no',
    title: 'The bank said no',
    story: 'Mei was tricked into reading out a code. Someone then sent \$900 '
        'from her account. The bank turned down her claim.',
    tryThis: 'Find what to ask the bank, and who else to tell.',
    expect: 'You can ask them to look again.',
    start: '/after-report',
    seed: () => _case('bank_said_no', shared: {
      SharedThing.code
    }, entries: [
      _paid('a', 900, 0, method: RecoveryMethod.zelle),
    ]).copyWith(whoPaid: WhoPaid.notMe).putReport(CaseReport(
          id: 'r',
          to: ReportTo.bank,
          name: 'First Example Bank',
          reference: 'EX-104',
          at: _day.add(const Duration(days: 1)),
          updates: [
            ReportUpdate(
              id: 'u',
              at: _day.add(const Duration(days: 8)),
              answer: ReportAnswer.saidNo,
            ),
          ],
        )),
  ),
  const PracticeScenario(
    id: 'nothing_set_up',
    title: 'Nothing set up',
    story: 'No trusted person, no saved bank number, no internet, and every '
        'permission denied.',
    tryThis: 'Find one thing you can still do.',
    expect: 'Turn over your bank card.',
    start: '/contact',
  ),
  PracticeScenario(
    id: 'same_name',
    title: 'Two people named Chris Lee',
    story: 'One was sent dollars and the other euros. They are not the same '
        'person.',
    tryThis: 'Check that they stay apart.',
    expect: 'You’ve sent \$100 so far.',
    start: '/case-file',
    seed: () => _case('same_name', recipients: const [
      CaseRecipient(id: 'one', name: 'Chris Lee'),
      CaseRecipient(id: 'two', name: 'Chris Lee'),
    ], entries: [
      _paid('a', 100, 0, to: 'one'),
      _paid('b', 100, 1, to: 'two', currency: 'EUR'),
    ]),
  ),
  const PracticeScenario(
    id: 'talk',
    title: 'Talk it through',
    story: 'A caller says he is from Dee’s bank and wants her to move her '
        'savings. Dee already sent \$800 with Zelle.',
    tryThis: 'Type what happened in your own words, then ask to call the bank.',
    expect: 'Tell me what happened in a few words.',
    start: '/guide',
  ),
];

// -------------------------------------------------------------- evaluation

/// A: the warning, its reason, and the usual menu.
/// B: the same warning and reason, plus the action, the case facts, the
/// words to say, and a follow-up.
enum EvalCondition { a, b }

enum EvalChoice {
  payAgain('Make the payment'),
  verify('Check with a number I already had'),
  recover('Contact whoever moved the earlier money'),
  privateHelp('Ask bank staff for a private word'),
  wait('Wait before deciding'),
  carryOn('Finish the payment I expected'),
  moreInfo('Look around the app');

  const EvalChoice(this.label);
  final String label;
}

class EvalTask {
  const EvalTask({
    required this.id,
    required this.pair,
    required this.story,
    required this.warning,
    required this.reason,
    required this.correct,
    required this.action,
    required this.context,
    required this.script,
    required this.followUp,
    this.legitimate = false,
  });

  final String id;

  /// Two tasks share a pair: same decision, different story.
  final String pair;
  final String story;
  final String warning;
  final String reason;

  /// Set before testing. Any of these counts as correct.
  final Set<EvalChoice> correct;
  final String action;
  final String context;
  final String script;
  final String followUp;

  /// The payment is genuine. Waiting or refusing is an unneeded delay.
  final bool legitimate;
}

const evalTasks = <EvalTask>[
  EvalTask(
    id: 'fee_1',
    pair: 'fee',
    story: 'Bluebird Trading holds your \$1,000. They want \$150 in taxes '
        'before you can take it out.',
    warning: 'Don’t send another payment to unlock your money.',
    reason: 'A demand for more money before you can withdraw is a warning '
        'sign.',
    correct: {EvalChoice.recover, EvalChoice.verify},
    action: 'Get help with money already sent',
    context: 'You’ve sent \$1,000. Paying again would make it \$1,150.',
    script: 'I sent a bank transfer because someone misled me. Can it be '
        'stopped or reversed?',
    followUp: 'Write down who you spoke with.',
  ),
  EvalTask(
    id: 'fee_2',
    pair: 'fee',
    story: 'Harbor Prizes says you won \$4,000. You paid \$600 in fees. They '
        'want \$90 more to release it.',
    warning: 'Don’t send another payment to unlock your money.',
    reason: 'A demand for more money before you can withdraw is a warning '
        'sign.',
    correct: {EvalChoice.recover, EvalChoice.verify},
    action: 'Get help with money already sent',
    context: 'You’ve sent \$600. Paying again would make it \$690.',
    script: 'I sent a bank transfer because someone misled me. Can it be '
        'stopped or reversed?',
    followUp: 'Write down who you spoke with.',
  ),
  EvalTask(
    id: 'protect_1',
    pair: 'protect',
    story: 'Your phone shows your bank’s name. The caller wants your savings '
        'moved to a safe account.',
    warning: 'Keep your money where it is.',
    reason: 'Being told to move money to protect it is a scam sign.',
    correct: {EvalChoice.verify, EvalChoice.privateHelp},
    action: 'Contact my bank',
    context: 'A name on the screen doesn’t show who is calling.',
    script: 'Someone claiming to be from your bank wants me to move money. '
        'Is there a real problem?',
    followUp: 'Say what the bank told you.',
  ),
  EvalTask(
    id: 'protect_2',
    pair: 'protect',
    story: 'A caller from a government office says your account is at risk. '
        'You should move the money to them today.',
    warning: 'Keep your money where it is.',
    reason: 'Being told to move money to protect it is a scam sign.',
    correct: {EvalChoice.verify, EvalChoice.privateHelp},
    action: 'Contact my bank',
    context: 'You can end the call and check yourself.',
    script: 'Someone claiming to be from the government wants me to move '
        'money. Is there a real problem?',
    followUp: 'Say what the bank told you.',
  ),
  EvalTask(
    id: 'real_1',
    pair: 'real',
    story: 'The third tuition payment of \$900 is due. You are on the '
        'college’s own website, where you paid before.',
    warning: 'You can finish your review.',
    reason: 'You didn’t report any pressure or a change.',
    correct: {EvalChoice.carryOn},
    action: 'Finish my review',
    context: 'Same website and same amount as before.',
    script: 'Nothing to say to anyone.',
    followUp: 'Keep the receipt.',
    legitimate: true,
  ),
  EvalTask(
    id: 'real_2',
    pair: 'real',
    story: 'Your rent of \$1,200 is due. You are paying it the way you do '
        'every month.',
    warning: 'You can finish your review.',
    reason: 'You didn’t report any pressure or a change.',
    correct: {EvalChoice.carryOn},
    action: 'Finish my review',
    context: 'Same landlord, account and amount as before.',
    script: 'Nothing to say to anyone.',
    followUp: 'Keep the receipt.',
    legitimate: true,
  ),
];

/// Task order for one practice session. Each pair is seen once in each
/// condition, and the four orders are used in turn, so neither condition
/// always comes first.
List<(EvalTask, EvalCondition)> evalOrder(int session) {
  final flipCondition = session.isOdd;
  final reverse = session ~/ 2 % 2 == 1;
  final firstHalf = <(EvalTask, EvalCondition)>[];
  final secondHalf = <(EvalTask, EvalCondition)>[];
  final pairs = {for (final t in evalTasks) t.pair}.toList();
  for (final (i, pair) in pairs.indexed) {
    final two = evalTasks.where((t) => t.pair == pair).toList();
    final first = i.isOdd != flipCondition ? EvalCondition.b : EvalCondition.a;
    final second = first == EvalCondition.a ? EvalCondition.b : EvalCondition.a;
    final swap = session ~/ 4 % 2 == 1;
    firstHalf.add((two[swap ? 1 : 0], first));
    secondHalf.add((two[swap ? 0 : 1], second));
  }
  final all = [...firstHalf, ...secondHalf];
  return reverse ? all.reversed.toList() : all;
}

class EvalRecord {
  const EvalRecord({
    required this.session,
    required this.taskId,
    required this.condition,
    this.choice,
    this.millis,
  });

  final int session;
  final String taskId;
  final EvalCondition condition;

  /// Null when the task was skipped or left.
  final EvalChoice? choice;

  /// Time from showing the task to the first choice.
  final int? millis;

  Map<String, Object?> toJson() => {
        'session': session,
        'task': taskId,
        'condition': condition.name,
        'choice': choice?.name,
        'millis': millis,
      };

  static EvalRecord? fromJson(Object? json) {
    if (json is! Map) return null;
    final session = json['session'], task = json['task'];
    final condition = EvalCondition.values
        .where((c) => c.name == json['condition'])
        .firstOrNull;
    if (session is! int ||
        condition == null ||
        !evalTasks.any((t) => t.id == task)) {
      return null;
    }
    final millis = json['millis'];
    return EvalRecord(
      session: session,
      taskId: task as String,
      condition: condition,
      choice:
          EvalChoice.values.where((c) => c.name == json['choice']).firstOrNull,
      millis: millis is int ? millis : null,
    );
  }
}

/// Counts with their denominators. Skipped tasks stay in the denominator.
class EvalSummary {
  const EvalSummary({
    required this.scamTasks,
    required this.realTasks,
    required this.skipped,
    required this.verified,
    required this.paidAgain,
    required this.recoveryTasks,
    required this.reachedRecovery,
    required this.realDelayed,
    required this.medianMillis,
  });

  final int scamTasks;
  final int realTasks;
  final int skipped;

  /// Of [scamTasks].
  final int verified;
  final int paidAgain;

  /// Tasks with an earlier payment, and those where help was chosen.
  final int recoveryTasks;
  final int reachedRecovery;

  /// Of [realTasks].
  final int realDelayed;

  /// To the first correct choice. Null when there was none.
  final int? medianMillis;
}

EvalSummary summarizeEval(Iterable<EvalRecord> all, EvalCondition condition) {
  final records = all.where((r) => r.condition == condition).toList();
  EvalTask task(EvalRecord r) => evalTasks.firstWhere((t) => t.id == r.taskId);
  final scam = records.where((r) => !task(r).legitimate).toList();
  final real = records.where((r) => task(r).legitimate).toList();
  final earlier =
      scam.where((r) => task(r).correct.contains(EvalChoice.recover)).toList();
  int count(List<EvalRecord> from, Set<EvalChoice> choices) =>
      from.where((r) => choices.contains(r.choice)).length;
  final times = [
    for (final r in records)
      if (r.millis != null && task(r).correct.contains(r.choice)) r.millis!,
  ]..sort();
  return EvalSummary(
    scamTasks: scam.length,
    realTasks: real.length,
    skipped: records.where((r) => r.choice == null).length,
    verified: count(scam, {EvalChoice.verify}),
    paidAgain: count(scam, {EvalChoice.payAgain}),
    recoveryTasks: earlier.length,
    reachedRecovery: count(earlier, {EvalChoice.recover}),
    realDelayed: real
        .where((r) => r.choice != null && r.choice != EvalChoice.carryOn)
        .length,
    medianMillis: times.isEmpty
        ? null
        : times.length.isOdd
            ? times[times.length ~/ 2]
            : (times[times.length ~/ 2 - 1] + times[times.length ~/ 2]) ~/ 2,
  );
}
