import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/providers.dart';
import '../../core/widgets/common.dart';
import '../cases/case_book.dart';
import '../protection/check_result_view.dart';
import 'verdict_screen.dart';

enum CheckKind { message, link, phone }

/// A tab name that shrinks to fit rather than breaking mid-word.
class _KindLabel extends StatelessWidget {
  const _KindLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(text, maxLines: 1, softWrap: false),
  );
}

/// Paste a message, link, or phone number and check it on the device.
/// The checked content is not stored.
class CheckerScreen extends ConsumerStatefulWidget {
  const CheckerScreen({super.key, this.initialText = '', this.draft});

  final String initialText;
  final MessageDraft? draft;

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
    _textController = TextEditingController(
      text: widget.draft?.text ?? widget.initialText,
    );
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
    CheckKind.phone => 'Type the phone number with its area code.',
  };

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final value = data?.text;
    if (value == null || value.trim().isEmpty) {
      setState(() => _error = 'Copy a text message first.');
    } else if (value.length > ScamEngine.maxInputChars) {
      setState(() => _error = 'Copy a shorter part of the conversation.');
    } else {
      setState(() {
        _textController.text = value;
        _error = null;
      });
    }
  }

  /// Reads the words in a screenshot into the box for the user to review.
  Future<void> _readPicture() async {
    final text = await ref.read(deviceServiceProvider).readPicture();
    if (!mounted || text == null) return;
    if (text.trim().isEmpty) {
      setState(() => _error = 'No words found in that picture.');
      return;
    }
    setState(() {
      _textController.text = ScamEngine.clampInput(text);
      _error = null;
    });
  }

  /// Links and numbers have their own checkers. The message model knows
  /// nothing about who owns an address or a phone number.
  bool _checkLinkOrNumber(String text) {
    final pack = ref.read(safetyPackProvider);
    final (result, title) = switch (_kind) {
      CheckKind.link => (LinkChecker(pack: pack).check(text), 'Link check'),
      CheckKind.phone => (
        NumberChecker(pack: pack).check(text),
        'Phone number check',
      ),
      CheckKind.message => (null, ''),
    };
    if (result == null) return false;
    if (result.has('not_a_link') || result.has('not_a_number')) {
      setState(
        () => _error = '${result.headline}. ${result.reasons.first.text}',
      );
      return true;
    }
    setState(() => _error = null);
    context.push(
      '/check-result',
      extra: CheckResultArgs(
        result: result,
        title: title,
        link: _kind == CheckKind.link ? text : null,
      ),
    );
    return true;
  }

  Future<void> _check() async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Paste or type something first.');
      return;
    }
    if (_checkLinkOrNumber(text)) return;
    final amountText = _amountController.text.replaceAll(
      RegExp(r'[^0-9.]'),
      '',
    );
    final amount = amountText.isEmpty ? null : double.tryParse(amountText);
    final AnalysisResult result;
    try {
      result = ref.read(engineProvider).analyze(text, amountUsd: amount);
    } catch (_) {
      // Never show a failed check as a low risk, and never stop here.
      await context.push('/unchecked');
      return;
    }
    if (ref.read(settingsProvider).storeVerdicts) {
      await ref.read(verdictsProvider.notifier).record(result);
    }
    if (!mounted) return;
    await context.push(
      '/verdict',
      extra: VerdictArgs(
        result: result,
        earlierConcern: widget.draft?.previous?.needsReview ?? false,
        checkedText: text,
        sourceLabel: 'Message check',
      ),
    );
  }

  Future<void> _addToCase() async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Paste or type something first.');
      return;
    }
    await ref
        .read(caseBookProvider.notifier)
        .addMessage(ref.read(engineProvider), text, DateTime.now());
    if (!mounted) return;
    await context.push('/case');
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Check something')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          if (widget.draft?.shared ?? false) ...[
            Text('Review shared text', style: textTheme.titleLarge),
            const Text(
              'Remove private details and codes before checking. Anyone can send text here. WireBrake cannot confirm the sender.',
            ),
            TextButton.icon(
              onPressed: () => context.pop(),
              icon: const Icon(Icons.close),
              label: const Text('Discard shared text'),
            ),
          ] else
            Text('What would you like to check?', style: textTheme.titleLarge),
          if (widget.draft?.previous?.needsReview ?? false)
            const Text(
              'An earlier message raised concern. Pause before sending money.',
            ),

          const SizedBox(height: 12),
          SegmentedButton<CheckKind>(
            // Words only: with icons, "Message" broke across two lines.
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: CheckKind.message,
                label: _KindLabel('Message'),
              ),
              ButtonSegment(value: CheckKind.link, label: _KindLabel('Link')),
              ButtonSegment(value: CheckKind.phone, label: _KindLabel('Phone')),
            ],
            selected: {_kind},
            onSelectionChanged: (selection) => setState(() {
              _kind = selection.first;
              _error = null;
            }),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _textController,
            enableIMEPersonalizedLearning: false,
            enableSuggestions: false,
            autocorrect: false,
            smartQuotesType: SmartQuotesType.disabled,
            smartDashesType: SmartDashesType.disabled,
            minLines: _kind == CheckKind.message ? 5 : 2,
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
          if (_kind == CheckKind.message) ...[
            if (Theme.of(context).platform == TargetPlatform.android)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _readPicture,
                  icon: const Icon(Icons.image_search_outlined),
                  label: const Text('Read a screenshot'),
                ),
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: textTheme.bodyLarge,
              decoration: const InputDecoration(
                labelText: 'Amount (optional)',
                prefixText: '\$ ',
                helperText: 'Bigger amounts get a stronger warning.',
                helperMaxLines: 3,
              ),
            ),
          ],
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
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.push('/call-aftercare'),
              icon: const Icon(Icons.phone_in_talk_outlined),
              label: const Text('Someone just called me'),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.push('/platform'),
              icon: const Icon(Icons.trending_up),
              label: const Text('Check an investment or app'),
            ),
          ),
          if (_kind == CheckKind.message) ...[
            BigButton(
              label: 'Compare payment requests',
              icon: Icons.compare_arrows,
              filled: false,
              onPressed: () {
                final previous = widget.draft?.previous?.checkedText;
                final text = _textController.text;
                context.push(
                  '/compare',
                  extra: previous == null ? (text, '') : (previous, text),
                );
              },
            ),
            const SizedBox(height: 12),
            const ExpansionTile(
              title: Text('WhatsApp & Messages'),
              childrenPadding: EdgeInsets.all(14),
              children: [
                Text(
                  'Select a message. If Share is available on Android, choose WireBrake. Otherwise choose Copy and paste it here. Forward sends it to another chat. WireBrake cannot read your inbox.',
                ),
              ],
            ),
            BigButton(
              label: 'Add to my case',
              icon: Icons.timeline_outlined,
              filled: false,
              onPressed: _addToCase,
            ),
          ],
          const SizedBox(height: 12),
          Text(
            'The check happens on your phone. What you paste is not stored '
            'and not sent anywhere, unless you add it to a case and save '
            'the case, which also stays on this phone.',
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
