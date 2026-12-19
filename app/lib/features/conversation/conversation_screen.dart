import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/providers.dart';
import '../../core/widgets/common.dart';
import '../checker/verdict_screen.dart';

/// Paste a whole chat conversation. The full transcript is checked, and
/// each line is also checked on its own so the user can see where the
/// warning signs appear. Nothing is stored.
class ConversationScreen extends ConsumerStatefulWidget {
  const ConversationScreen({super.key});

  @override
  ConsumerState<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends ConsumerState<ConversationScreen> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Paste the conversation first.');
      return;
    }
    final engine = ref.read(engineProvider);
    final result = engine.analyze(text);

    final lines = text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .take(50)
        .toList();
    final notes = <String>[];
    for (var i = 0; i < lines.length; i++) {
      final lineResult = engine.analyze(lines[i]);
      if (lineResult.level == RiskLevel.low) {
        notes.add('Message ${i + 1}: no warning signs found.');
      } else {
        final signs = lineResult.hits
            .map((hit) => signalLabel(hit.type).toLowerCase())
            .toSet()
            .join(', ');
        notes.add(
          'Message ${i + 1}: ${riskLabel(lineResult.level).toLowerCase()}'
          '${signs.isEmpty ? '' : ' - $signs'}.',
        );
      }
    }

    if (ref.read(settingsProvider).storeVerdicts) {
      await ref.read(verdictsProvider.notifier).record(result);
    }
    if (!mounted) return;
    await context.push(
      '/verdict',
      extra: VerdictArgs(
        result: result,
        checkedText: text,
        sourceLabel: 'Conversation check',
        perMessageNotes: notes,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Check a conversation')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Paste the whole conversation, one message per line. '
            'WireBrake checks the full conversation and each message.',
            style: textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            minLines: 8,
            maxLines: 16,
            style: textTheme.bodyLarge,
            decoration: const InputDecoration(
              labelText: 'Paste the conversation here',
              alignLabelWithHint: true,
              hintText:
                  'Hi Grandma, it is me...\n'
                  'I need help right away...',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: textTheme.bodyLarge?.copyWith(
                color: WireBrakeColors.danger,
              ),
            ),
          ],
          const SizedBox(height: 20),
          BigButton(
            label: 'Check the conversation',
            icon: Icons.shield_outlined,
            onPressed: _check,
          ),
          const SizedBox(height: 12),
          Text(
            'The conversation is checked on your phone and is not stored.',
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
