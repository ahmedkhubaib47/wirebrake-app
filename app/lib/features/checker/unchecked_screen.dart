import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../core/widgets/common.dart';
import '../cases/case_widgets.dart';

/// What every check can honestly say when it is not sure.
const cantConfirm =
    'I can’t confirm who sent this. If money is involved, check another way.';

/// The line above, with a way to act on it.
class CheckAnotherWay extends StatelessWidget {
  const CheckAnotherWay({super.key});

  @override
  Widget build(BuildContext context) => SectionCard(
    title: 'Check another way',
    icon: Icons.call_outlined,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(cantConfirm, style: Theme.of(context).textTheme.bodyLarge),
        const ActionButton(NextAction.contactKnown, filled: false),
        const ActionButton(NextAction.contactBank, filled: false),
      ],
    ),
  );
}

/// Four plain questions for a message with no known warning signs. The
/// answers decide what to do; no score is involved.
class DoubtCard extends StatefulWidget {
  const DoubtCard({super.key});

  @override
  State<DoubtCard> createState() => _DoubtCardState();
}

class _DoubtCardState extends State<DoubtCard> {
  final _signs = <DoubtSign>{};
  bool _none = false;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final advice = adviseOnDoubt(_signs);
    return SectionCard(
      title: 'Is any of this true?',
      icon: Icons.checklist_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in DoubtSign.values)
                PickChip(
                  label: Text(s.label),
                  selected: _signs.contains(s),
                  onSelected: (on) => setState(() {
                    on ? _signs.add(s) : _signs.remove(s);
                    _none = false;
                  }),
                ),
              PickChip(
                label: const Text('None of these'),
                selected: _none,
                onSelected: (on) => setState(() {
                  _none = on;
                  _signs.clear();
                }),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_none || _signs.isNotEmpty)
            Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(advice.headline, style: textTheme.headlineMedium),
                  const SizedBox(height: 6),
                  Text(advice.why, style: textTheme.bodyLarge),
                ],
              ),
            )
          else
            Text(cantConfirm, style: textTheme.bodyLarge),
          for (final (i, a)
              in (_none || _signs.isNotEmpty
                      ? advice.actions
                      : const [NextAction.contactKnown, NextAction.contactBank])
                  .indexed)
            ActionButton(a, filled: i == 0 && _signs.isNotEmpty),
        ],
      ),
    );
  }
}

/// Shown when the message check itself did not work.
class UncheckedScreen extends StatelessWidget {
  const UncheckedScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Message check')),
    body: ListView(
      cacheExtent: 10000,
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'This check didn’t work.',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const CheckAnotherWay(),
        const SizedBox(height: 10),
        BigButton(
          label: 'Help me now',
          icon: Icons.pan_tool_outlined,
          onPressed: () => context.push('/help'),
        ),
      ],
    ),
  );
}
