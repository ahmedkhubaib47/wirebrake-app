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
