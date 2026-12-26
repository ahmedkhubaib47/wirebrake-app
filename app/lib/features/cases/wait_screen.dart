import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../core/widgets/common.dart';
import '../../core/widgets/private_view.dart';
import 'case_book.dart';
import 'case_widgets.dart';

/// "I'll wait." The user picks the time and can cancel. Afterwards the app
/// asks what they learned; time passing never counts as a yes.
class WaitScreen extends ConsumerStatefulWidget {
  const WaitScreen({super.key});

  @override
  ConsumerState<WaitScreen> createState() => _WaitScreenState();
}

class _WaitScreenState extends ConsumerState<WaitScreen> {
  /// Null until a plan is made on this visit.
  bool? _willRemind;

  CaseBook get _book => ref.read(caseBookProvider.notifier);

  Future<void> _plan(DateTime until) async {
    final reminds = await _book.wait(until);
    if (mounted) setState(() => _willRemind = reminds);
  }

  Future<void> _pick() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 10, minute: 0),
    );
    if (time == null || !mounted) return;
    final at = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    if (at.isAfter(DateTime.now())) {
      await _plan(at);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a time that hasn’t passed.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final book = ref.watch(caseBookProvider);
    final c = book.current ?? _book.current;
    final plan = c.wait;
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1, 10);
    return PrivateView(
      child: Scaffold(
        appBar: AppBar(title: const Text('I’ll wait')),
        body: ListView(
          cacheExtent: 10000,
          padding: const EdgeInsets.all(20),
          children: [
            if (plan == null) ...[
              Text(
                'You decide when to look at this again.',
                style: textTheme.headlineMedium,
              ),
              const SizedBox(height: 10),
              Text(
                'The reminder only says “You set a reminder in WireBrake”.',
                style: textTheme.bodyLarge,
              ),
              const SizedBox(height: 14),
              for (final (label, at) in [
                ('In 3 hours', now.add(const Duration(hours: 3))),
                ('Tomorrow at 10 AM', tomorrow),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: BigButton(
                    label: label,
                    icon: Icons.schedule_outlined,
                    filled: at == tomorrow,
                    onPressed: () => _plan(at),
                  ),
                ),
              BigButton(
                label: 'Choose a time',
                icon: Icons.event_outlined,
                filled: false,
                onPressed: _pick,
              ),
            ] else if (plan.over(now) && plan.learned == null) ...[
              Text('What did you learn?', style: textTheme.headlineMedium),
              const SizedBox(height: 10),
              Text(
                'Waiting doesn’t show that a request is real.',
                style: textTheme.bodyLarge,
              ),
              const SizedBox(height: 14),
              for (final l in WaitLearned.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: BigButton(
                    label: l.label,
                    icon: Icons.radio_button_unchecked,
                    filled: false,
                    onPressed: () => _book.endWait(l),
                  ),
                ),
            ] else if (plan.learned case final learned?) ...[
              Text(learned.label, style: textTheme.headlineMedium),
              const SizedBox(height: 10),
              Text(switch (learned) {
                WaitLearned.notReal =>
                  'Don’t pay it. If you sent money earlier, you can ask for '
                      'help with that now.',
                WaitLearned.checkedIndependently =>
                  'The decision is yours. WireBrake can’t confirm who is '
                      'asking.',
                _ => 'You can check another way, or wait longer.',
              }, style: textTheme.bodyLarge),
              if (learned == WaitLearned.notReal)
                const ActionButton(NextAction.helpWithEarlier)
              else if (learned != WaitLearned.checkedIndependently)
                const ActionButton(NextAction.contactBank),
              const SizedBox(height: 10),
              BigButton(
                label: 'Wait longer',
                icon: Icons.schedule_outlined,
                filled: false,
                onPressed: () => _book.endWait(),
              ),
            ] else ...[
              Text(
                'Waiting until '
                '${DateFormat('EEEE, MMM d, h:mm a').format(plan.until)}',
                style: textTheme.headlineMedium,
              ),
              const SizedBox(height: 10),
              Text(switch (_willRemind) {
                true when !book.isSaved =>
                  'Your phone will remind you around then. Save this case, or '
                      'the reminder will have nothing to open.',
                true => 'Your phone will remind you around then.',
                false =>
                  'Notifications are off. Allow them and your phone will '
                      'remind you. The plan also stays in your case if you '
                      'save it.',
                null => 'Save this case to find the plan again.',
              }, style: textTheme.bodyLarge),
              const SizedBox(height: 14),
              BigButton(
                label: 'Cancel the wait',
                icon: Icons.close,
                filled: false,
                onPressed: () {
                  _book.endWait();
                  setState(() => _willRemind = null);
                },
              ),
            ],
            const SizedBox(height: 16),
            Text(
              'Already sent money? Don’t wait to ask for help.',
              style: textTheme.titleMedium,
            ),
            const ActionButton(NextAction.helpWithEarlier, filled: false),
            const KeepCaseCard(),
          ],
        ),
      ),
    );
  }
}
