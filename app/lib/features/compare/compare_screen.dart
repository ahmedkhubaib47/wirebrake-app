import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../core/widgets/common.dart';
import '../cases/case_book.dart';
import '../cases/contact_screen.dart';
import 'payment_comparison.dart';

/// Route arguments must stay in memory. Never put message bodies in a URL.
class CompareScreen extends ConsumerStatefulWidget {
  const CompareScreen({super.key, this.earlier = '', this.latest = ''});

  final String earlier;
  final String latest;

  @override
  ConsumerState<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends ConsumerState<CompareScreen> {
  late final _earlier = TextEditingController(text: widget.earlier);
  late final _latest = TextEditingController(text: widget.latest);
  final _scroll = ScrollController();
  final _form = GlobalKey<FormState>();
  Map<PaymentDetail, Difference>? _result;
  int _pasteRequest = 0;

  @override
  void dispose() {
    _scroll.dispose();
    _earlier.dispose();
    _latest.dispose();
    super.dispose();
  }

  void _show(Map<PaymentDetail, Difference>? result) {
    _pasteRequest++;
    FocusScope.of(context).unfocus();
    _scroll.jumpTo(0);
    setState(() => _result = result);
  }

  void _clear() {
    _form.currentState?.reset();
    _earlier.clear();
    _latest.clear();
    _show(null);
  }

  Future<void> _paste(TextEditingController target) async {
    final request = ++_pasteRequest;
    String? text;
    try {
      text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } on PlatformException {
      // Some platforms deny clipboard access. Keep manual entry available.
    }
    if (!mounted ||
        request != _pasteRequest ||
        target.text.isNotEmpty ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    if (text == null ||
        text.trim().isEmpty ||
        text.length > ScamEngine.maxInputChars) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Copy a short message first, or type it here.'),
        ),
      );
      return;
    }
    target.text = text;
  }

  Widget _field(String label, TextEditingController controller) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          onChanged: (_) {
            _pasteRequest++;
          },
          controller: controller,
          autocorrect: false,
          enableSuggestions: false,
          enableIMEPersonalizedLearning: false,
          smartQuotesType: SmartQuotesType.disabled,
          smartDashesType: SmartDashesType.disabled,
          minLines: 2,
          maxLines: 5,
          style: Theme.of(context).textTheme.bodyLarge,
          decoration: InputDecoration(
            labelText: label,
            alignLabelWithHint: true,
            floatingLabelBehavior: FloatingLabelBehavior.always,
            errorMaxLines: 5,
          ),
          validator: (text) {
            if (text == null || text.trim().isEmpty) {
              return 'Paste or type the message here.';
            }
            if (text.length > ScamEngine.maxInputChars) {
              return 'Use a shorter excerpt. Keep the payment instructions.';
            }
            return null;
          },
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, child) {
            if (value.text.isNotEmpty) return const SizedBox.shrink();
            return Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => _paste(controller),
                child: Text('Paste ${label.toLowerCase()}'),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _editor(TextTheme type) => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Did the instructions change?', style: type.headlineSmall),
        const SizedBox(height: WbSpace.sm),
        Text(
          'Paste two messages. Leave out names, passwords and codes. '
          'For an account, use only the last four digits, like “ending in 1234”.',
          style: type.bodyMedium,
        ),
        const SizedBox(height: WbSpace.lg),
        _field('Earlier message', _earlier),
        const SizedBox(height: WbSpace.lg),
        _field('New message', _latest),
        const SizedBox(height: WbSpace.md),
        BigButton(
          label: 'Compare messages',
          icon: Icons.compare_arrows,
          onPressed: () {
            if (_form.currentState!.validate()) {
              final result = compareRequests(_earlier.text, _latest.text);
              if (result.containsValue(Difference.changed)) {
                ref
                    .read(caseBookProvider.notifier)
                    .change(
                      (c) => c.reason == null
                          ? c.copyWith(reason: DemandReason.detailsChanged)
                          : c,
                    );
              }
              _show(result);
            }
          },
        ),
        const SizedBox(height: WbSpace.md),
        Text(
          'This comparison stays on your phone. WireBrake does not save '
          'these messages. Your clipboard may still contain copied text.',
          style: type.bodyMedium,
        ),
      ],
    ),
  );

  Widget _review(TextTheme type, Map<PaymentDetail, Difference> result) {
    final changed = result.containsValue(Difference.changed);
    final values = maskedDetails(_earlier.text, _latest.text);
    final heading = changed
        ? 'Payment details differ'
        : result.isNotEmpty
        ? 'Details found in one message'
        : 'No clear change found';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          header: true,
          child: Text(heading, style: type.headlineSmall),
        ),
        const SizedBox(height: WbSpace.sm),
        Container(
          padding: const EdgeInsets.all(WbSpace.md),
          decoration: BoxDecoration(
            color: WireBrakeColors.amberLight,
            borderRadius: BorderRadius.circular(WbRadius.md),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Pause before paying.', style: type.titleMedium),
              Text(
                'Call the person or business on a number you had before '
                'either message. Ask them to confirm the recipient, amount '
                'and account details.',
                style: type.bodyLarge,
              ),
            ],
          ),
        ),
        if (result.isNotEmpty)
          SectionCard(
            title: 'What to check',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final entry in result.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: WbSpace.sm),
                    child: Text(
                      '${entry.key.label} ${switch (entry.value) {
                        Difference.changed => 'differs.',
                        Difference.added => 'found only in the new message.',
                        Difference.missing => 'found only in the earlier message.',
                      }}',
                      style: type.titleMedium,
                    ),
                  ),
                  if (values[entry.key] case (final before, final after)) ...[
                    if (before.isNotEmpty)
                      Text('Earlier: $before', style: type.bodyLarge),
                    if (after.isNotEmpty)
                      Text('New: $after', style: type.bodyLarge),
                  ],
                ],
              ],
            ),
          ),
        const SizedBox(height: WbSpace.md),
        Text(
          'WireBrake checks some dollar amounts, payment methods, account '
          'endings, US phone numbers and web or email domains. It can miss '
          'changes, including names and parts of links. Matching details '
          'do not prove who sent the message.',
          style: type.bodyMedium,
        ),
        const SizedBox(height: WbSpace.md),
        BigButton(
          label: 'Check another way',
          icon: Icons.call_outlined,
          onPressed: () => context.push(
            '/contact',
            extra: const ContactArgs(kind: ContactKind.knownContact),
          ),
        ),
        const SizedBox(height: WbSpace.sm),
        BigButton(
          label: 'Ask for private help',
          icon: Icons.support_agent,
          filled: false,
          onPressed: () => context.push('/teller'),
        ),
        const SizedBox(height: WbSpace.sm),
        BigButton(
          label: 'I already sent money',
          icon: Icons.receipt_long_outlined,
          filled: false,
          onPressed: () => context.push('/paid'),
        ),
        const SizedBox(height: WbSpace.sm),
        BigButton(
          label: 'Edit messages',
          icon: Icons.edit_outlined,
          filled: false,
          onPressed: () => _show(null),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final result = _result;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Compare'),
        actions: [
          IconButton(
            tooltip: 'Clear both messages',
            icon: const Icon(Icons.delete_outline),
            onPressed: _clear,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          controller: _scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(WbSpace.md),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: result == null ? _editor(type) : _review(type, result),
            ),
          ),
        ),
      ),
    );
  }
}
