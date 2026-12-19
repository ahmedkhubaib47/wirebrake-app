import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/storage/storage.dart';
import '../../core/widgets/common.dart';

/// Short before/after quiz around the practice drills.
///
/// Five plain-word questions before the drills and five parallel ones
/// after (same skills, different stories), so a person can see their
/// own progress. Scores are stored only on this phone (secure storage,
/// see [QuizStore]); nothing is uploaded and there is no account.
enum QuizPhase {
  before('Before the drills'),
  after('After the drills');

  const QuizPhase(this.label);
  final String label;
}

class QuizQuestion {
  const QuizQuestion({
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.explanation,
  });

  final String question;
  final List<String> options;
  final int correctIndex;

  /// Shown right after answering, right or wrong.
  final String explanation;
}

const beforeQuiz = <QuizQuestion>[
  QuizQuestion(
    question:
        'A text says it is your bank and asks you to read out a code '
        'they just sent you. What is safest?',
    options: [
      'Read out the code so they can stop the fraud.',
      'Never read out a code. Call the number on the back of your '
          'bank card instead.',
      'Reply to the text and ask if it is really them.',
    ],
    correctIndex: 1,
    explanation:
        'Your bank never asks for a one-time code. The code is the '
        'key to your account, and the text is from a scammer.',
  ),
  QuizQuestion(
    question:
        'Someone who sounds like your grandchild calls from a new '
        'number, says they are in jail, and asks you not to tell '
        'anyone. What is safest?',
    options: [
      'Send bail money quickly, and keep it secret as asked.',
      'Hang up and call your grandchild on the number saved in your '
          'phone. Ask for the family safe word.',
      'Stay on the line and ask questions to check who it is.',
    ],
    correctIndex: 1,
    explanation:
        'Voices can be copied, and secrecy is a warning sign. Calling '
        'back on a saved number is the safe check.',
  ),
  QuizQuestion(
    question:
        'A caller says you owe taxes and must pay today with gift '
        'cards or you will be arrested. What is safest?',
    options: [
      'Buy the gift cards to stop the arrest.',
      'Ask for a badge number, then pay.',
      'Hang up. Government agencies contact you by mail first and '
          'never take gift cards.',
    ],
    correctIndex: 2,
    explanation:
        'Gift cards, crypto, and wires are how scammers get paid '
        'because the money cannot be pulled back.',
  ),
  QuizQuestion(
    question:
        'A message says you have an unpaid toll and must pay a small '
        'amount at a link within 24 hours. What is safest?',
    options: [
      'Tap the link; it is only a few dollars.',
      'Ignore the link. Check your toll account in the official app '
          'or website you type yourself.',
      'Reply and ask for more details.',
    ],
    correctIndex: 1,
    explanation:
        'Small amounts make people tap without thinking. The link '
        'leads to a fake page that steals card details.',
  ),
  QuizQuestion(
    question:
        'A friendly person you met online says their crypto trades '
        'double money every month and asks you to keep it between you '
        'two. What is safest?',
    options: [
      'Start with a small amount to test it.',
      'Ask for screenshots of their profits first.',
      'Say no and tell a family member. Guaranteed high returns plus '
          'secrecy is the classic investment scam.',
    ],
    correctIndex: 2,
    explanation:
        'Screenshots are easy to fake, and a small early "profit" is '
        'how these scams build trust before taking everything.',
  ),
];

const afterQuiz = <QuizQuestion>[
  QuizQuestion(
    question:
        'A caller says they are from your bank\'s fraud team and you '
        'must move your money to a "safe account" they name. What is '
        'safest?',
    options: [
      'Move the money before it is stolen.',
      'Hang up and call your bank on the number on your card. Banks '
          'never ask you to move money to a safe account.',
      'Move a small amount first to check.',
    ],
    correctIndex: 1,
    explanation:
        '"Safe account" transfers are a top bank-impersonation scam. '
        'Once wired, the money is usually gone.',
  ),
  QuizQuestion(
    question:
        'A text from an unknown number says: "Mom, I lost my phone, '
        'this is my new number. I need money for rent today." What is '
        'safest?',
    options: [
      'Send the rent money to the new number.',
      'Call your child on the number you already have saved, and '
          'ask for the family safe word.',
      'Text back questions only your child would know.',
    ],
    correctIndex: 1,
    explanation:
        'The new-number trick is common. Answers to questions can be '
        'found online; a callback on a saved number cannot be faked '
        'as easily.',
  ),
  QuizQuestion(
    question:
        'A pop-up fills your computer screen: "VIRUS DETECTED. Call '
        'support now and let our technician connect." What is safest?',
    options: [
      'Call the number and let them connect.',
      'Pay the fee shown on screen.',
      'Close the window or restart the computer. Real companies do '
          'not put phone numbers in virus warnings.',
    ],
    correctIndex: 2,
    explanation:
        'Remote access gives a stranger control of your computer and '
        'bank logins. Close the pop-up instead.',
  ),
  QuizQuestion(
    question:
        'A text says your package could not be delivered and asks for '
        'a \$1.99 redelivery fee at a link. You were not expecting a '
        'package. What is safest?',
    options: [
      'Pay the fee; it is only two dollars.',
      'Enter your address but not your card.',
      'Delete it. Real delivery companies do not charge redelivery '
          'by text link.',
    ],
    correctIndex: 2,
    explanation:
        'The fee is bait. The real goal is your card number and '
        'personal details for later fraud.',
  ),
  QuizQuestion(
    question:
        'Someone offers to recover money you lost to a scam, for a '
        'fee paid up front. What is safest?',
    options: [
      'Pay the fee; recovering the money is worth it.',
      'Say no. Recovery offers are usually a second scam aimed at '
          'people who already lost money.',
      'Pay half now and half when the money comes back.',
    ],
    correctIndex: 1,
    explanation:
        'Real help does not charge up front to recover scam losses. '
        'Report the loss to your bank and the police instead.',
  ),
];

List<QuizQuestion> quizQuestions(QuizPhase phase) =>
    phase == QuizPhase.before ? beforeQuiz : afterQuiz;

/// One finished quiz: which phase, the score, and when. Stored only on
/// this phone.
class QuizResult {
  const QuizResult({
    required this.phase,
    required this.score,
    required this.total,
    required this.at,
  });

  final QuizPhase phase;
  final int score;
  final int total;
  final DateTime at;

  Map<String, dynamic> toJson() => {
    'phase': phase.name,
    'score': score,
    'total': total,
    'at': at.toIso8601String(),
  };

  factory QuizResult.fromJson(Map<String, dynamic> json) => QuizResult(
    phase: QuizPhase.values.firstWhere(
      (p) => p.name == json['phase'],
      orElse: () => QuizPhase.before,
    ),
    score: (json['score'] as num?)?.toInt() ?? 0,
    total: (json['total'] as num?)?.toInt() ?? 0,
    at: DateTime.tryParse(json['at'] as String? ?? '') ?? DateTime.now(),
  );
}

/// Quiz scores in secure storage on this phone only. Never uploaded.
class QuizStore {
  QuizStore(this._vault);

  final SecureVault _vault;

  static const _key = 'drills_quiz_results_v1';

  Future<List<QuizResult>> load() async {
    final raw = await _vault.read(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => QuizResult.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<QuizResult>> record(QuizResult result) async {
    final all = [...await load(), result];
    final kept = all.length > 50 ? all.sublist(all.length - 50) : all;
    await _vault.write(_key, jsonEncode(kept.map((r) => r.toJson()).toList()));
    return kept;
  }

  /// The most recent result for [phase], or null if never taken.
  Future<QuizResult?> latest(QuizPhase phase) async {
    final all = await load();
    for (final result in all.reversed) {
      if (result.phase == phase) return result;
    }
    return null;
  }
}

final quizStoreProvider = Provider<QuizStore>(
  (ref) => QuizStore(ref.watch(vaultProvider)),
);

/// One quiz run: question by question, feedback after each answer,
/// then a plain score summary. Calls [onDone] when the person taps
/// the final button; the result is saved before that.
class QuizView extends ConsumerStatefulWidget {
  const QuizView({super.key, required this.phase, required this.onDone});

  final QuizPhase phase;
  final void Function(QuizResult result) onDone;

  @override
  ConsumerState<QuizView> createState() => _QuizViewState();
}

class _QuizViewState extends ConsumerState<QuizView> {
  int _index = 0;
  int? _chosen;
  int _score = 0;
  QuizResult? _result;

  List<QuizQuestion> get _questions => quizQuestions(widget.phase);

  Future<void> _next() async {
    if (_index + 1 < _questions.length) {
      setState(() {
        _index++;
        _chosen = null;
      });
      return;
    }
    final result = QuizResult(
      phase: widget.phase,
      score: _score,
      total: _questions.length,
      at: DateTime.now(),
    );
    await ref.read(quizStoreProvider).record(result);
    if (!mounted) return;
    setState(() => _result = result);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final result = _result;
    if (result != null) {
      final allRight = result.score == result.total;
      return Scaffold(
        appBar: AppBar(title: Text('${widget.phase.label} quiz')),
        body: ListView(
          cacheExtent: 10000,
          padding: const EdgeInsets.all(20),
          children: [
            Icon(
              allRight ? Icons.emoji_events_outlined : Icons.school_outlined,
              color: WireBrakeColors.safe,
              size: 56,
            ),
            const SizedBox(height: 16),
            Text(
              'You got ${result.score} of ${result.total} right.',
              style: textTheme.headlineMedium,
            ),
            const SizedBox(height: 12),
            Text(
              widget.phase == QuizPhase.before
                  ? 'Now try the practice drills, then take the after '
                        'quiz to see how you do.'
                  : 'Well done. Keep the same habits with real '
                        'messages: slow down, check on a number you '
                        'trust, and never read out a code.',
              style: textTheme.bodyLarge,
            ),
            const SizedBox(height: 12),
            Text(
              'Your score is saved only on this phone.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            BigButton(
              label: 'Done',
              icon: Icons.check,
              onPressed: () => widget.onDone(result),
            ),
          ],
        ),
      );
    }

    final question = _questions[_index];
    final answered = _chosen != null;
    final correct = _chosen == question.correctIndex;
    return Scaffold(
      appBar: AppBar(title: Text('${widget.phase.label} quiz')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Question ${_index + 1} of ${_questions.length}',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          Text(question.question, style: textTheme.headlineSmall),
          const SizedBox(height: 16),
          for (var i = 0; i < question.options.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: WireBrakeColors.textPrimary,
                  disabledForegroundColor: WireBrakeColors.textPrimary,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.all(16),
                  backgroundColor: answered && i == question.correctIndex
                      ? WireBrakeColors.safeLight
                      : answered && i == _chosen
                      ? WireBrakeColors.dangerLight
                      : null,
                ),
                onPressed: answered
                    ? null
                    : () => setState(() {
                        _chosen = i;
                        if (i == question.correctIndex) _score++;
                      }),
                child: Text(question.options[i], style: textTheme.bodyLarge),
              ),
            ),
          if (answered) ...[
            const SizedBox(height: 12),
            SectionCard(
              title: correct ? 'Exactly right.' : 'Not quite - here is why.',
              icon: correct
                  ? Icons.check_circle_outline
                  : Icons.lightbulb_outline,
              child: Text(question.explanation, style: textTheme.bodyLarge),
            ),
            const SizedBox(height: 12),
            BigButton(
              label: _index + 1 < _questions.length
                  ? 'Next question'
                  : 'See my score',
              icon: Icons.arrow_forward,
              onPressed: _next,
            ),
          ],
        ],
      ),
    );
  }
}
