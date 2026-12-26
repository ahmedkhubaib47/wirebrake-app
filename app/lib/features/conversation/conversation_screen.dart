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
  bool _fromPictures = false;
  bool _reading = false;

  /// Adds the words from several screenshots, in the order chosen.
  Future<void> _addPictures() async {
    setState(() => _reading = true);
    final text = await ref.read(deviceServiceProvider).readPictures();
    if (!mounted) return;
    setState(() {
      _reading = false;
      if (text == null) return;
      if (text.trim().isEmpty) {
        _error = 'No words found in those pictures.';
        return;
      }
      final before = _controller.text.trim();
      _controller.text = ScamEngine.clampInput(
        before.isEmpty ? text : '$before\n$text',
      );
      _fromPictures = true;
      _error = null;
    });
  }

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
    final (AnalysisResult, List<String>, ChatPattern) checked;
    try {
      checked = _analyze(text);
    } catch (_) {
      await context.push('/unchecked');
      return;
    }
    final (result, notes, pattern) = checked;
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
        chatSigns: pattern.signs.length >= 2 ? pattern.signs : const [],
      ),
    );
  }

  (AnalysisResult, List<String>, ChatPattern) _analyze(String text) {
    final engine = ref.read(engineProvider);
    // The slow pattern across the chat can raise the result, never lower it.
    final pattern = readChat(text);
    final result = raiseForChat(engine.analyze(text), pattern);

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
        // Words read from pictures are broken lines, not messages.
        if (!_fromPictures) {
          notes.add('Message ${i + 1}: no warning signs found.');
        }
      } else {
        final signs = lineResult.hits
            .map((hit) => signalLabel(hit.type).toLowerCase())
            .toSet()
            .join(', ');
        notes.add(
          '${_fromPictures ? 'Line' : 'Message'} ${i + 1}: ${riskLabel(lineResult.level).toLowerCase()}'
          '${signs.isEmpty ? '' : ' - $signs'}.',
        );
      }
    }
    return (result, notes, pattern);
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
            'Add the whole chat, oldest first. WireBrake looks for the slow '
            'pattern: a friendly stranger, a new app, then money.',
            style: textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          if (Theme.of(context).platform == TargetPlatform.android) ...[
            BigButton(
              label: _reading ? 'Reading...' : 'Add screenshots',
              icon: Icons.add_photo_alternate_outlined,
              filled: false,
              onPressed: _reading ? null : _addPictures,
            ),
            const SizedBox(height: 8),
            Text(
              'Up to 10 at a time. Hold one picture to choose several.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
          ],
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
