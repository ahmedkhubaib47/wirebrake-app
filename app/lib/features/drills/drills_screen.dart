import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/common.dart';
import 'quiz.dart';

/// One practice scenario. All drill content is stylized and defensive:
/// written from the customer's point of view to teach warning signs,
/// clearly labeled PRACTICE.
class Drill {
  const Drill({
    required this.title,
    required this.message,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    required this.warningSigns,
  });

  final String title;
  final String message;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final List<String> warningSigns;
}

const drills = <Drill>[
  Drill(
    title: 'The grandchild emergency',
    message:
        'PRACTICE MESSAGE: "Hi Grandma, it is me. I was in a car '
        'accident and I am in jail. Please do not tell Mom. I need you '
        'to send bail money right now by wire. My lawyer will call you."',
    options: [
      'Wire the money quickly so they get out of jail.',
      'Hang up, then call your grandchild on the number saved in your phone and ask for the family safe word.',
      'Ask the caller questions only your grandchild would know, then decide.',
    ],
    correctIndex: 1,
    explanation:
        'A familiar voice is not proof; voices can be copied. '
        'The safe move is to hang up and call back on a saved number.',
    warningSigns: [
      'Sudden emergency',
      'Secrecy ("do not tell Mom")',
      'Urgency ("right now")',
      'Wire payment',
    ],
  ),
  Drill(
    title: 'The bank fraud alert',
    message:
        'PRACTICE MESSAGE: "BANK ALERT: We blocked a suspicious '
        'charge. Call us back immediately at the number in this text '
        'and read us the code we just sent you to confirm it is you."',
    options: [
      'Call the number in the text and read the code.',
      'Reply to the text asking if it is real.',
      'Ignore the number in the text. Call the number on the back of your bank card instead, and never read out a code.',
    ],
    correctIndex: 2,
    explanation:
        'Your bank will never ask for a one-time code. The '
        'code is the key to your account, and the number in the text '
        'belongs to the scammer.',
    warningSigns: [
      'Impersonation of your bank',
      'Asking for a code',
      'Urgency',
      'Callback number supplied by the sender',
    ],
  ),
  Drill(
    title: 'The government threat',
    message:
        'PRACTICE MESSAGE: "This is the IRS. You owe back taxes. '
        'Pay today with gift cards or a warrant will be issued for '
        'your arrest."',
    options: [
      'Buy gift cards and read out the numbers to stop the arrest.',
      'Hang up. The IRS contacts people by mail first and never takes gift cards.',
      'Ask for a badge number, then pay if they give one.',
    ],
    correctIndex: 1,
    explanation:
        'Government agencies do not demand gift cards, crypto, '
        'or wires, and they do not threaten arrest by phone.',
    warningSigns: [
      'Authority pressure',
      'Arrest threat',
      'Gift card payment',
      'Urgency ("today")',
    ],
  ),
  Drill(
    title: 'The computer pop-up',
    message:
        'PRACTICE MESSAGE: A full-screen warning says "VIRUS '
        'DETECTED. Call support now and let our technician connect to '
        'your computer to remove it."',
    options: [
      'Call the number and let them connect to fix it.',
      'Close the window or restart the computer. Real companies do not put phone numbers in virus warnings.',
      'Pay the fee shown on screen to unlock the computer.',
    ],
    correctIndex: 1,
    explanation:
        'Remote access gives a stranger control of your '
        'computer and bank logins. Close the pop-up instead.',
    warningSigns: ['Remote access request', 'Scare tactic', 'Urgency'],
  ),
  Drill(
    title: 'The unpaid toll',
    message:
        'PRACTICE MESSAGE: "You have an unpaid toll of \$6.80. '
        'Pay within 24 hours at the link below to avoid a \$150 fine."',
    options: [
      'Tap the link and pay the small amount.',
      'Ignore the link. Check your toll account through the official app or website you type yourself.',
      'Reply STOP to end the messages.',
    ],
    correctIndex: 1,
    explanation:
        'Small amounts make people tap without thinking. '
        'The link leads to a fake payment page that steals card details.',
    warningSigns: [
      'Link in an unexpected text',
      'Small amount, big fine threat',
      'Deadline pressure',
    ],
  ),
  Drill(
    title: 'The investment friend',
    message:
        'PRACTICE MESSAGE: Someone you met online says their '
        'crypto trades double money every month. They ask you to move '
        'savings into an app they recommend, and to keep it between '
        'the two of you.',
    options: [
      'Start with a small amount to test it.',
      'Decline and tell a family member. Guaranteed high returns plus secrecy is the classic investment scam.',
      'Ask for screenshots of their profits before deciding.',
    ],
    correctIndex: 1,
    explanation:
        'Screenshots are easy to fake, and a small "test" '
        'payout is how these scams build trust before taking everything.',
    warningSigns: [
      'Guaranteed high returns',
      'Secrecy',
      'Crypto payment',
      'Isolation from family advice',
    ],
  ),
  Drill(
    title: 'The package problem',
    message:
        'PRACTICE MESSAGE: "Your package could not be delivered. '
        'Confirm your address and pay a \$1.99 redelivery fee here." '
        'You were not expecting a package.',
    options: [
      'Pay the fee; it is only two dollars.',
      'Enter your address but not your card.',
      'Delete it. Real delivery companies do not charge redelivery by text link.',
    ],
    correctIndex: 2,
    explanation:
        'The fee is bait. The real goal is your card number '
        'and personal details for later fraud.',
    warningSigns: [
      'Unexpected delivery text',
      'Link asking for payment',
      'Small fee',
    ],
  ),
  Drill(
    title: 'The helpful refund',
    message:
        'PRACTICE MESSAGE: A caller says your bank overcharged '
        'you and a refund is ready. To receive it, they ask you to '
        'move money to a "safe account" they name.',
    options: [
      'Move the money so the refund can arrive.',
      'Hang up and call your bank on the number on your card. Banks never ask you to move money to a safe account.',
      'Ask them to email proof, then move a small amount.',
    ],
    correctIndex: 1,
    explanation:
        '"Safe account" transfers are a top bank-impersonation '
        'scam. Once wired, the money is usually gone.',
    warningSigns: [
      'Impersonation of your bank',
      'Move money to a "safe account"',
      'Urgency and secrecy from branch staff',
    ],
  ),
  Drill(
    title: 'The job offer',
    message:
        'PRACTICE MESSAGE: A company offers you a remote job '
        'paying well for simple online tasks. First, they send a check '
        'and ask you to buy equipment from their supplier and send '
        'back the leftover money.',
    options: [
      'Deposit the check and follow the instructions.',
      'Decline. Fake-check job scams leave you owing the bank when the check bounces.',
      'Buy the equipment with your own money to show commitment.',
    ],
    correctIndex: 1,
    explanation:
        'The check is fake. By the time the bank reverses '
        'it, the money you sent on is real and gone.',
    warningSigns: [
      'Too-good pay for simple tasks',
      'Check plus send money back',
      'Unusual payment route',
    ],
  ),
  Drill(
    title: 'The cloned voice',
    message:
        'PRACTICE MESSAGE: A caller sounds exactly like your '
        'daughter, crying, asking for bail money by wire, and begging '
        'you not to call her usual number.',
    options: [
      'Wire it; you know her voice.',
      'Hang up and call her usual number. Voices can be cloned from seconds of audio.',
      'Ask a question only she would know, then wire it.',
    ],
    correctIndex: 1,
    explanation:
        'Voice is no longer proof. Verify on a number you already '
        'know; a family safe word is an extra check, never the only one.',
    warningSigns: ['Familiar voice', 'Secrecy', 'Wire payment', 'Urgency'],
  ),
  Drill(
    title: 'The courier at the door',
    message:
        'PRACTICE MESSAGE: A caller claiming to be your bank says '
        'your cash is unsafe and a courier will collect it tonight '
        'for safekeeping.',
    options: [
      'Hand over the cash; the courier has a badge.',
      'Refuse and call your bank on the number on your card. Banks never collect cash by courier.',
      'Give half now, half after a receipt.',
    ],
    correctIndex: 1,
    explanation: 'No bank or agency sends a courier for cash or gold.',
    warningSigns: ['Courier collection', 'Secrecy', 'Impersonation'],
  ),
  Drill(
    title: 'The recovery fee',
    message:
        'PRACTICE MESSAGE: After a loss, a company offers to '
        'recover your money for an upfront fee paid by gift card.',
    options: [
      'Pay; they sound professional.',
      'Do not pay. Recovery-fee offers target prior victims; report at ReportFraud.ftc.gov.',
      'Pay half now.',
    ],
    correctIndex: 1,
    explanation: 'Upfront recovery fees are a second scam.',
    warningSigns: ['Prior victim targeting', 'Upfront fee', 'Gift cards'],
  ),
  Drill(
    title: 'The fake withdrawal',
    message:
        'PRACTICE MESSAGE: An investment app shows large profits '
        'but asks for a tax payment by crypto before any withdrawal.',
    options: [
      'Pay the tax to unlock profits.',
      'Do not pay. Displayed profits can be fictional; real firms deduct tax, they do not demand crypto.',
      'Borrow to pay quickly.',
    ],
    correctIndex: 1,
    explanation:
        'Pay-to-unlock is the scam. Shown balances are not money '
        'you have received.',
    warningSigns: ['Pay to unlock', 'Crypto tax', 'Fictional balance'],
  ),
  Drill(
    title: 'An ordinary request',
    message:
        'PRACTICE MESSAGE: Your grandson texts from his usual '
        'number: "Lunch Sunday at ours? No need to bring anything."',
    options: [
      'Treat it as a scam and block him.',
      'Reply normally. No payment, secrecy, urgency, or new number.',
      'Send money just in case.',
    ],
    correctIndex: 1,
    explanation:
        'Practice includes ordinary messages. No warning signs '
        'means no alarm needed.',
    warningSigns: ['None present'],
  ),
];

class DrillsScreen extends ConsumerStatefulWidget {
  const DrillsScreen({super.key});

  @override
  ConsumerState<DrillsScreen> createState() => _DrillsScreenState();
}

class _DrillsScreenState extends ConsumerState<DrillsScreen> {
  int? _openIndex;
  int? _chosen;
  QuizPhase? _quizPhase;
  QuizResult? _beforeResult;
  QuizResult? _afterResult;
  final Set<int> _completed = {};

  @override
  void initState() {
    super.initState();
    _loadQuizResults();
  }

  Future<void> _loadQuizResults() async {
    final store = ref.read(quizStoreProvider);
    final before = await store.latest(QuizPhase.before);
    final after = await store.latest(QuizPhase.after);
    if (!mounted) return;
    setState(() {
      _beforeResult = before;
      _afterResult = after;
    });
  }

  String _quizSubtitle(QuizPhase phase, QuizResult? result) {
    if (result == null) {
      return phase == QuizPhase.before
          ? '5 quick questions. See where you stand.'
          : '5 quick questions like the first quiz. See your progress.';
    }
    return 'Last score: ${result.score} of ${result.total}. '
        'Tap to take it again.';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    if (_quizPhase != null) {
      return QuizView(
        phase: _quizPhase!,
        onDone: (result) {
          setState(() {
            _quizPhase = null;
            if (result.phase == QuizPhase.before) {
              _beforeResult = result;
            } else {
              _afterResult = result;
            }
          });
        },
      );
    }
    if (_openIndex == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Practice drills')),
        body: ListView(
          cacheExtent: 10000,
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Practice spotting scams, safely. Every message here is '
              'made up for practice and labeled PRACTICE.',
              style: textTheme.bodyLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Completed ${_completed.length} of ${drills.length}.',
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            Card(
              margin: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.quiz_outlined,
                      color: WireBrakeColors.teal,
                      size: 30,
                    ),
                    title: const Text('Before the drills quiz'),
                    subtitle: Text(
                      _quizSubtitle(QuizPhase.before, _beforeResult),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => setState(() => _quizPhase = QuizPhase.before),
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.emoji_events_outlined,
                      color: WireBrakeColors.teal,
                      size: 30,
                    ),
                    title: const Text('After the drills quiz'),
                    subtitle: Text(
                      _quizSubtitle(QuizPhase.after, _afterResult),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => setState(() => _quizPhase = QuizPhase.after),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Quiz scores are saved only on this phone.',
                        style: textTheme.bodyMedium,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < drills.length; i++)
              Card(
                margin: const EdgeInsets.symmetric(vertical: 6),
                child: ListTile(
                  leading: Icon(
                    _completed.contains(i)
                        ? Icons.check_circle
                        : Icons.school_outlined,
                    color: WireBrakeColors.teal,
                    size: 30,
                  ),
                  title: Text(drills[i].title),
                  subtitle: const Text('PRACTICE scenario'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => setState(() {
                    _openIndex = i;
                    _chosen = null;
                  }),
                ),
              ),
          ],
        ),
      );
    }

    final drill = drills[_openIndex!];
    final answered = _chosen != null;
    final correct = _chosen == drill.correctIndex;
    return Scaffold(
      appBar: AppBar(title: const Text('Practice drill')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: WireBrakeColors.amberLight,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: WireBrakeColors.amber),
            ),
            child: Text(
              'PRACTICE - this is not a real message',
              style: textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 16),
          Text(drill.title, style: textTheme.headlineMedium),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: WireBrakeColors.tealLight,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(drill.message, style: textTheme.bodyLarge),
          ),
          const SizedBox(height: 16),
          Text('What is the safest thing to do?', style: textTheme.titleLarge),
          const SizedBox(height: 12),
          for (var i = 0; i < drill.options.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: WireBrakeColors.textPrimary,
                  disabledForegroundColor: WireBrakeColors.textPrimary,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.all(16),
                  backgroundColor: answered && i == drill.correctIndex
                      ? WireBrakeColors.safeLight
                      : answered && i == _chosen
                      ? WireBrakeColors.dangerLight
                      : null,
                ),
                onPressed: answered
                    ? null
                    : () => setState(() {
                        _chosen = i;
                        _completed.add(_openIndex!);
                      }),
                child: Text(drill.options[i], style: textTheme.bodyLarge),
              ),
            ),
          if (answered) ...[
            const SizedBox(height: 12),
            SectionCard(
              title: correct ? 'Exactly right.' : 'Not quite - here is why.',
              icon: correct
                  ? Icons.check_circle_outline
                  : Icons.lightbulb_outline,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(drill.explanation, style: textTheme.bodyLarge),
                  const SizedBox(height: 10),
                  Text('Warning signs:', style: textTheme.titleMedium),
                  for (final sign in drill.warningSigns)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.warning_amber_outlined,
                            color: WireBrakeColors.amber,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(sign, style: textTheme.bodyLarge),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            BigButton(
              label: 'Back to drills',
              icon: Icons.arrow_back,
              onPressed: () => setState(() {
                _openIndex = null;
                _chosen = null;
              }),
            ),
          ],
        ],
      ),
    );
  }
}
