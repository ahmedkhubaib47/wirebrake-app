import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/providers.dart';
import '../../core/widgets/common.dart';
import '../case/case_store.dart';
import 'verdict_screen.dart';

enum CheckKind { message, link, phone }

/// Paste a message, link, or phone number and check it on the device.
/// The checked content is not stored.
class CheckerScreen extends ConsumerStatefulWidget {
  const CheckerScreen({super.key, this.initialText = ''});

  final String initialText;

  @override
  ConsumerState<CheckerScreen> createState() => _CheckerScreenState();
}

class _CheckerScreenState extends ConsumerState<CheckerScreen> {
  late final TextEditingController _textController;
  final TextEditingController _amountController = TextEditingController();
  CheckKind _kind = CheckKind.message;
  String? _error;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _textController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  String get _hint => switch (_kind) {
    CheckKind.message =>
      'Paste the text message or email here, exactly as you got it.',
    CheckKind.link => 'Paste the link here. Do not tap the link itself.',
    CheckKind.phone => 'Type the phone number, and anything the caller said.',
  };

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) {
      setState(() => _textController.text = data!.text!);
    }
  }

  Future<void> _check() async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Paste or type something first.');
      return;
    }
    final amountText = _amountController.text.replaceAll(
      RegExp(r'[^0-9.]'),
      '',
    );
    final amount = amountText.isEmpty ? null : double.tryParse(amountText);
    final result = ref.read(engineProvider).analyze(text, amountUsd: amount);
    if (ref.read(settingsProvider).storeVerdicts) {
      await ref.read(verdictsProvider.notifier).record(result);
    }
    if (!mounted) return;
    await context.push(
      '/verdict',
      extra: VerdictArgs(
        result: result,
        checkedText: text,
        sourceLabel: switch (_kind) {
          CheckKind.message => 'Message check',
          CheckKind.link => 'Link check',
          CheckKind.phone => 'Phone number check',
        },
      ),
    );
  }

  Future<void> _addToCase() async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Paste or type something first.');
      return;
    }
    final result = ref.read(engineProvider).analyze(text);
    await ref
        .read(caseStoreProvider)
        .add(CaseMessage.fromAnalysis(text, DateTime.now(), result));
    if (!mounted) return;
    await context.push('/case');
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Check a message')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          Text('What would you like to check?', style: textTheme.titleLarge),
          const SizedBox(height: 12),
          SegmentedButton<CheckKind>(
            segments: const [
              ButtonSegment(
                value: CheckKind.message,
                label: Text('Message'),
                icon: Icon(Icons.message_outlined),
              ),
              ButtonSegment(
                value: CheckKind.link,
                label: Text('Link'),
                icon: Icon(Icons.link),
              ),
              ButtonSegment(
                value: CheckKind.phone,
                label: Text('Phone'),
                icon: Icon(Icons.phone_outlined),
              ),
            ],
            selected: {_kind},
            onSelectionChanged: (selection) =>
                setState(() => _kind = selection.first),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _textController,
            minLines: 5,
            maxLines: 12,
            // Same cap as the engine: a huge paste cannot freeze the
            // phone, and there is no counter to distract the reader.
            inputFormatters: [
              LengthLimitingTextInputFormatter(ScamEngine.maxInputChars),
            ],
            style: textTheme.bodyLarge,
            decoration: InputDecoration(
              hintText: _hint,
              labelText: 'Paste it here',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _paste,
              icon: const Icon(Icons.content_paste),
              label: const Text('Paste from clipboard'),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: textTheme.bodyLarge,
            decoration: const InputDecoration(
              labelText: 'Amount they are asking for (optional)',
              prefixText: '\$ ',
              helperText: 'Bigger amounts get a stronger warning.',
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
            label: 'Check it now',
            icon: Icons.shield_outlined,
            onPressed: _check,
          ),
          const SizedBox(height: 12),
          BigButton(
            label: 'Add to case timeline',
            icon: Icons.timeline_outlined,
            filled: false,
            onPressed: _addToCase,
          ),
          const SizedBox(height: 12),
          Text(
            'The check happens on your phone. What you paste is not stored '
            'and not sent anywhere, unless you add it to your case '
            'timeline, which also stays on this phone.',
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
