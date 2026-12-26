import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../core/services/family_link.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/private_view.dart';
import '../family_live/family_status.dart';
import 'case_book.dart';
import 'case_widgets.dart';
import 'contact_screen.dart';

/// "I already paid or shared something." Choosing how the money went shows
/// who to contact right away. Nothing else is asked first.
class PaidScreen extends ConsumerStatefulWidget {
  const PaidScreen({super.key});

  @override
  ConsumerState<PaidScreen> createState() => _PaidScreenState();
}

class _PaidScreenState extends ConsumerState<PaidScreen> {
  WhoPaid _who = WhoPaid.me;

  CaseBook get _book => ref.read(caseBookProvider.notifier);

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final c = ref.watch(caseBookProvider).current ?? _book.current;
    // Methods already on listed payments count too.
    final methods = {...c.methods, for (final p in c.payments) ?p.method};
    final steps = protectSteps(c.shared);
    return PrivateView(
      child: Scaffold(
        appBar: AppBar(title: const Text('Get help now')),
        body: ListView(
          cacheExtent: 10000,
          padding: const EdgeInsets.all(20),
          children: [
            const WhatHappenedCard(),
            if (steps.isNotEmpty) _protect(steps, c, textTheme),
            for (final m in methods) _route(recoveryRoute(m), textTheme),
            if (methods.isEmpty && steps.isEmpty)
              Text(
                'This happens to careful people. Pick what fits, and you’ll '
                'see who to contact.',
                style: textTheme.bodyLarge,
              ),
            const SizedBox(height: 12),
            Text('How did the money go?', style: textTheme.titleLarge),
            Text('Choose more than one if needed.', style: textTheme.bodyLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in RecoveryMethod.values)
                  FilterChip(
                    label: Text(m.label),
                    selected: methods.contains(m),
                    onSelected: (on) => _book.change(
                      (c) => c.copyWith(
                        methods: on
                            ? {...c.methods, m}
                            : c.methods.difference({m}),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text('Did you share anything?', style: textTheme.titleLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in SharedThing.values)
                  FilterChip(
                    label: Text(s.label),
                    selected: c.shared.contains(s),
                    onSelected: (on) => _book.change(
                      (c) => c.copyWith(
                        shared: on
                            ? {...c.shared, s}
                            : c.shared.difference({s}),
                      ),
                    ),
                  ),
              ],
            ),
            if (methods.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text('Who made the payment?', style: textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final w in WhoPaid.values)
                    ChoiceChip(
                      label: Text(w.label),
                      selected: _who == w,
                      onSelected: (_) => setState(() => _who = w),
                    ),
                ],
              ),
            ],
            SectionCard(
              title: 'Don’t pay to get money back',
              icon: Icons.warning_amber_outlined,
              child: Text(
                'Someone may offer to recover your money for a fee. The FBI '
                'says not to pay for that.',
                style: textTheme.bodyLarge,
              ),
            ),
            const FamilyStatus(kind: FamilyKinds.paid),
            const ActionButton(NextAction.askSomeone, filled: false),
            const SizedBox(height: 10),
            BigButton(
              label: 'Write down what happened',
              icon: Icons.edit_note,
              filled: false,
              onPressed: () => context.push('/case-file'),
            ),
            const SizedBox(height: 10),
            BigButton(
              label: 'Step-by-step recovery plan',
              icon: Icons.checklist_outlined,
              filled: false,
              onPressed: () => context.push('/recovery'),
            ),
            const KeepCaseCard(),
          ],
        ),
      ),
    );
  }

  Widget _protect(List<ProtectStep> steps, CaseFile c, TextTheme textTheme) =>
      SectionCard(
        title: 'Protect your accounts now',
        icon: Icons.lock_outline,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final step in steps)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: c.doneSteps.contains(step.id),
                title: Text(step.title, style: textTheme.titleMedium),
                subtitle: Text(step.detail, style: textTheme.bodyLarge),
                onChanged: (done) => _book.change(
                  (c) => c.copyWith(
                    doneSteps: done == true
                        ? {...c.doneSteps, step.id}
                        : c.doneSteps.difference({step.id}),
                  ),
                ),
              ),
            const ActionButton(NextAction.contactBank),
          ],
        ),
      );

  ContactAttempt? _told(RecoveryMethod method) => _book.current.contacts
      .where((a) => a.id == 'provider-${method.name}')
      .firstOrNull;

  Widget _route(RecoveryRoute route, TextTheme textTheme) => SectionCard(
    title: route.who,
    icon: Icons.phone_in_talk_outlined,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(route.method.label, style: textTheme.titleMedium),
        const SizedBox(height: 6),
        Text(route.find, style: textTheme.bodyLarge),
        if (route.keep case final keep?) Text(keep, style: textTheme.bodyLarge),
        const SizedBox(height: 12),
        Text('Say this', style: textTheme.titleMedium),
        Text('“${recoveryScript(route, _who)}”', style: textTheme.bodyLarge),
        const SizedBox(height: 12),
        if (route.bank)
          BigButton(
            label: NextAction.contactBank.label,
            icon: Icons.account_balance_outlined,
            onPressed: () => context.push(
              '/contact',
              extra: ContactArgs(method: route.method, who: _who),
            ),
          )
        else ...[
          if (route.phone case final phone?) ...[
            BigButton(
              label: 'Open the dialer: $phone',
              icon: Icons.call_outlined,
              onPressed: () =>
                  dialForCase(context, ref, ContactKind.provider, phone),
            ),
            const SizedBox(height: 10),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (outcome, label) in const [
                (ContactOutcome.reached, 'I reached them'),
                (ContactOutcome.noAnswer, 'I couldn’t get through'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _told(route.method)?.outcome == outcome,
                  onSelected: (_) => _book.change(
                    (c) => c.putContact(
                      ContactAttempt(
                        id: 'provider-${route.method.name}',
                        kind: ContactKind.provider,
                        at: DateTime.now(),
                        outcome: outcome,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (_told(route.method)?.outcome == ContactOutcome.noAnswer) ...[
            const SizedBox(height: 10),
            Text(
              'Try again later, or tell your bank as well.',
              style: textTheme.bodyLarge,
            ),
            const ActionButton(NextAction.contactBank, filled: false),
          ],
        ],
        const SizedBox(height: 10),
        Text(
          route.checked
              ? 'Source: ${route.source.name}, read ${route.source.read}'
              : 'The FTC guide has no separate step for this one.',
          style: textTheme.bodyMedium,
        ),
      ],
    ),
  );
}
