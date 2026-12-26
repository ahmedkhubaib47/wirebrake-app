import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../core/services/outside.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/private_view.dart';
import 'case_book.dart';

/// Shows exactly what will be shared before anything leaves the app.
class SummaryScreen extends ConsumerStatefulWidget {
  const SummaryScreen({super.key});

  @override
  ConsumerState<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends ConsumerState<SummaryScreen> {
  bool _names = false;
  bool _notes = false;
  bool _messages = false;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final c =
        ref.watch(caseBookProvider).current ??
        ref.read(caseBookProvider.notifier).current;
    final outside = ref.watch(outsideProvider);
    final text = caseSummary(
      c,
      SummaryChoices(names: _names, notes: _notes, messages: _messages),
    );
    return PrivateView(
      child: Scaffold(
        appBar: AppBar(title: const Text('Summary')),
        body: ListView(
          cacheExtent: 10000,
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Read it first. Nothing is sent until you choose where.',
              style: textTheme.titleLarge,
            ),
            for (final (label, value, set) in [
              ('Add names', _names, (bool v) => _names = v),
              ('Add my notes', _notes, (bool v) => _notes = v),
              ('Add saved messages', _messages, (bool v) => _messages = v),
            ])
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(label),
                value: value,
                onChanged: (v) => setState(() => set(v)),
              ),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(WbRadius.sm),
                border: Border.all(color: WireBrakeColors.steel),
              ),
              child: SelectableText(text, style: textTheme.bodyLarge),
            ),
            const SizedBox(height: 14),
            BigButton(
              label: 'Copy this',
              icon: Icons.copy_outlined,
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                await outside.copy(text);
                messenger.showSnackBar(
                  const SnackBar(content: Text('Copied.')),
                );
              },
            ),
            const SizedBox(height: 10),
            BigButton(
              label: 'Choose where to share it',
              icon: Icons.share_outlined,
              filled: false,
              onPressed: () => outside.shareText(text),
            ),
            const SizedBox(height: 14),
            Text(
              'After you share or print a copy, WireBrake can’t delete it.',
              style: textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
