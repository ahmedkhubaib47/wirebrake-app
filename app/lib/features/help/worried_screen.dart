import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../core/services/outside.dart';
import '../../core/widgets/common.dart';

/// "I'm worried about someone." Words for the person who wants to help,
/// when the other one doesn't believe it. Nothing chosen here is stored.
class WorriedScreen extends ConsumerStatefulWidget {
  const WorriedScreen({super.key});

  @override
  ConsumerState<WorriedScreen> createState() => _WorriedScreenState();
}

class _WorriedScreenState extends ConsumerState<WorriedScreen> {
  WorryTime? _time;
  Worry? _worry;

  Future<void> _copy(String text) async {
    final messenger = ScaffoldMessenger.of(context);
    await ref.read(outsideProvider).copy(text);
    messenger.showSnackBar(const SnackBar(content: Text('Copied.')));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final worry = _worry;
    return Scaffold(
      appBar: AppBar(title: const Text('I’m worried about someone')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'They may not believe you at first. That’s common, and it isn’t '
            'your fault or theirs.',
            style: textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          Text('What’s happening?', style: textTheme.titleLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in WorryTime.values)
                PickChip(
                  label: Text(t.label),
                  selected: _time == t,
                  onSelected: (on) => setState(() => _time = on ? t : null),
                ),
            ],
          ),
          if (_time == WorryTime.paying) _now(textTheme),
          if (_time == WorryTime.paid) _paid(textTheme),
          const SizedBox(height: 18),
          Text('What is it about?', style: textTheme.titleLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final w in Worry.values)
                PickChip(
                  label: Text(w.label),
                  selected: worry == w,
                  onSelected: (on) => setState(() => _worry = on ? w : null),
                ),
            ],
          ),
          if (worry != null) ..._guide(worry, textTheme),
          SectionCard(
            title: 'Keep it fair',
            icon: Icons.handshake_outlined,
            child: _list(helperRules, textTheme),
          ),
          SectionCard(
            title: 'If talking isn’t enough',
            icon: Icons.support_agent_outlined,
            child: Text(helperMore, style: textTheme.bodyLarge),
          ),
          Text(
            'Based on advice from ${helperSources.map((s) => s.name).join(' '
            'and ')}. The words are ours.',
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _now(TextTheme textTheme) => SectionCard(
    title: 'Right now',
    icon: Icons.pan_tool_outlined,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Call them, or go to them. Ask for ten minutes, not for them to '
          'agree with you.',
          style: textTheme.bodyLarge,
        ),
        const SizedBox(height: 10),
        Text(
          '“I believe this matters to you. Can it wait ten minutes while we '
          'check one thing?”',
          style: textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        Text(
          'If they’re at a bank or store, ask to speak to the staff there '
          'with them.',
          style: textTheme.bodyLarge,
        ),
      ],
    ),
  );

  Widget _paid(TextTheme textTheme) => SectionCard(
    title: 'Money first, blame never',
    icon: Icons.receipt_long_outlined,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Offer to sit with them while they call their bank. They do the '
          'talking, because it’s their account.',
          style: textTheme.bodyLarge,
        ),
        const SizedBox(height: 12),
        BigButton(
          label: 'Who they should contact',
          icon: Icons.support_agent_outlined,
          onPressed: () => context.push('/paid'),
        ),
      ],
    ),
  );

  List<Widget> _guide(Worry worry, TextTheme textTheme) {
    final guide = helperGuide(worry);
    final text = helperText(worry);
    return [
      SectionCard(
        title: 'Start like this',
        icon: Icons.chat_bubble_outline,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final line in guide.open) _say(line, textTheme),
            const SizedBox(height: 6),
            Text('Or send a text first:', style: textTheme.bodyLarge),
            _say(text, textTheme),
            TextButton.icon(
              onPressed: () => _copy(text),
              icon: const Icon(Icons.copy_outlined),
              label: const Text('Copy this text'),
            ),
          ],
        ),
      ),
      SectionCard(
        title: 'Ask, then listen',
        icon: Icons.hearing_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final line in guide.ask) _say(line, textTheme),
            const SizedBox(height: 4),
            Text(
              'One question at a time. A pause is a good sign.',
              style: textTheme.bodyLarge,
            ),
          ],
        ),
      ),
      SectionCard(
        title: 'Agree on one small step',
        icon: Icons.flag_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (final line in guide.step) _say(line, textTheme)],
        ),
      ),
      SectionCard(
        title: 'Try not to say',
        icon: Icons.block_outlined,
        child: _list(helperAvoid, textTheme),
      ),
      SectionCard(
        title: 'If they say…',
        icon: Icons.question_answer_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (they, you) in helperReplies) ...[
              Text(they, style: textTheme.bodyLarge),
              Text(you, style: textTheme.titleMedium),
              const SizedBox(height: 14),
            ],
          ],
        ),
      ),
      SectionCard(
        title: 'If they say no today',
        icon: Icons.door_front_door_outlined,
        child: _list(helperIfNo, textTheme),
      ),
    ];
  }

  Widget _say(String line, TextTheme textTheme) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text('“$line”', style: textTheme.titleMedium),
  );

  Widget _list(List<String> lines, TextTheme textTheme) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final line in lines)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(line, style: textTheme.bodyLarge),
        ),
    ],
  );
}
