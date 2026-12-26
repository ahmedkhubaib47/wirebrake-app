import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../core/widgets/common.dart';
import 'case_book.dart';
import 'contact_screen.dart';

/// Opens the screen for an action. The same case is open on every one.
void runAction(BuildContext context, NextAction action) {
  switch (action) {
    case NextAction.helpWithEarlier || NextAction.secureAccounts:
      context.push('/paid');
    case NextAction.contactBank:
      context.push('/contact');
    case NextAction.contactKnown:
      context.push(
        '/contact',
        extra: const ContactArgs(kind: ContactKind.knownContact),
      );
    case NextAction.compareDetails:
      context.push('/compare');
    case NextAction.privateCard:
      context.push('/teller');
    case NextAction.askSomeone:
      context.push('/ask-family');
    case NextAction.wait:
      context.push('/wait');
    case NextAction.finishReview:
      context.go('/');
  }
}

IconData actionIcon(NextAction action) => switch (action) {
  NextAction.helpWithEarlier => Icons.support_agent_outlined,
  NextAction.contactBank => Icons.account_balance_outlined,
  NextAction.contactKnown => Icons.call_outlined,
  NextAction.compareDetails => Icons.compare_arrows,
  NextAction.privateCard => Icons.badge_outlined,
  NextAction.askSomeone => Icons.people_outline,
  NextAction.secureAccounts => Icons.lock_outline,
  NextAction.wait => Icons.schedule_outlined,
  NextAction.finishReview => Icons.check,
};

/// Label + button for one action.
class ActionButton extends StatelessWidget {
  const ActionButton(this.action, {super.key, this.filled = true});

  final NextAction action;
  final bool filled;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: BigButton(
      label: action.label,
      icon: actionIcon(action),
      filled: filled,
      onPressed: () => runAction(context, action),
    ),
  );
}

/// The most important advice first: the instruction, why, what the user
/// said about money, one main action, and another way.
class AdviceView extends StatelessWidget {
  const AdviceView({super.key, required this.caseFile, this.skip = const {}});

  final CaseFile caseFile;

  /// Actions not worth offering here, because this screen is that action.
  final Set<NextAction> skip;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final advice = adviseOnCase(caseFile);
    final money = moneyStatement(caseFile).join(' ');
    final first = advice.first;
    final actions = <NextAction>{
      for (final g in advice) g.action,
      for (final g in advice) g.fallback,
    }.difference(skip).take(4).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          header: true,
          child: Text(first.headline, style: textTheme.headlineMedium),
        ),
        const SizedBox(height: 10),
        if (money.isNotEmpty) ...[
          Text(money, style: textTheme.titleLarge),
          const SizedBox(height: 10),
        ],
        Text(first.why, style: textTheme.bodyLarge),
        for (final (i, a) in actions.indexed) ActionButton(a, filled: i == 0),
        for (final g in advice.skip(1)) ...[
          const SizedBox(height: 14),
          Text(g.headline, style: textTheme.titleMedium),
          Text(g.why, style: textTheme.bodyLarge),
        ],
        if (first.source case final source?) ...[
          const SizedBox(height: 12),
          Text('Source: ${source.name}', style: textTheme.bodyMedium),
        ],
      ],
    );
  }
}

/// Save by choice, or say that nothing is kept.
class KeepCaseCard extends ConsumerWidget {
  const KeepCaseCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final book = ref.watch(caseBookProvider);
    if (book.isSaved) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            const Icon(Icons.bookmark, color: WireBrakeColors.steel),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                book.saveFailed
                    ? 'Your latest change could not be saved on this phone.'
                    : 'Saved on this phone.',
                style: textTheme.bodyLarge,
              ),
            ),
          ],
        ),
      );
    }
    return SectionCard(
      title: 'Come back to this later?',
      icon: Icons.bookmark_border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Nothing is kept unless you save it. It stays on this phone.',
            style: textTheme.bodyLarge,
          ),
          const SizedBox(height: 12),
          BigButton(
            label: 'Save this case',
            icon: Icons.bookmark_add_outlined,
            filled: false,
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final kept = await ref.read(caseBookProvider.notifier).save();
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    kept
                        ? 'Saved. Find it under Continue a saved case.'
                        : 'This could not be saved on your phone.',
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// "What happened?" for a call or message that was opened. Shown wherever
/// the user lands afterwards.
class WhatHappenedCard extends ConsumerStatefulWidget {
  const WhatHappenedCard({super.key});

  @override
  ConsumerState<WhatHappenedCard> createState() => _WhatHappenedCardState();
}

class _WhatHappenedCardState extends ConsumerState<WhatHappenedCard> {
  @override
  Widget build(BuildContext context) {
    final waiting = caseBookProvider.select((b) => b.current?.awaitingAnswer);
    final attempt = ref.watch(waiting);
    // The button that opened the dialer may be far down the page. The
    // question must be on screen when the user comes back.
    ref.listen(waiting, (before, after) {
      if (before != null || after == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Scrollable.ensureVisible(this.context);
      });
    });
    if (attempt == null) return const SizedBox.shrink();
    final book = ref.read(caseBookProvider.notifier);
    return SectionCard(
      title: 'What happened?',
      icon: Icons.question_answer_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (outcome, label) in const [
            (ContactOutcome.reached, 'I reached someone'),
            (ContactOutcome.noAnswer, 'I couldn’t get through'),
            (ContactOutcome.notCalled, 'I haven’t called'),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: BigButton(
                label: label,
                icon: switch (outcome) {
                  ContactOutcome.reached => Icons.check,
                  ContactOutcome.noAnswer => Icons.phone_missed_outlined,
                  _ => Icons.schedule_outlined,
                },
                filled: false,
                onPressed: () => book.change(
                  (c) => c.putContact(attempt.withOutcome(outcome)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Undo for the last change to the open case.
void showUndo(BuildContext context, WidgetRef ref, String said) {
  final book = ref.read(caseBookProvider.notifier);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(said),
        action: SnackBarAction(label: 'Undo', onPressed: book.undo),
      ),
    );
}
