import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../core/widgets/common.dart';
import '../../core/widgets/private_view.dart';
import 'case_book.dart';

/// Saved cases, each with its next unfinished step.
class CasesScreen extends ConsumerWidget {
  const CasesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final book = ref.watch(caseBookProvider);
    final now = DateTime.now();
    Future<void> open(CaseFile c) async {
      await ref.read(caseBookProvider.notifier).open(c.id);
      if (context.mounted) await context.push('/case-file');
    }

    return PrivateView(
      child: Scaffold(
        appBar: AppBar(title: const Text('Saved cases')),
        body: ListView(
          cacheExtent: 10000,
          padding: const EdgeInsets.all(20),
          children: [
            if (book.saveFailed)
              Text(
                'Some saved cases could not be read or written on this phone.',
                style: textTheme.bodyLarge?.copyWith(
                  color: WireBrakeColors.danger,
                ),
              ),
            if (book.loaded && book.saved.isEmpty)
              Text(
                'Nothing is saved. Cases stay on this phone, and only if you '
                'choose to save them.',
                style: textTheme.bodyLarge,
              ),
            for (final c in book.saved)
              SectionCard(
                title: c.title.isEmpty
                    ? 'Case from ${DateFormat('MMM d').format(c.createdAt)}'
                    : c.title,
                icon: Icons.folder_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      nextOpenAction(c, now).text,
                      style: textTheme.titleMedium,
                    ),
                    Text(
                      'Last changed '
                      '${DateFormat('MMM d, h:mm a').format(c.updatedAt)}',
                      style: textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    BigButton(
                      label: 'Continue',
                      icon: Icons.arrow_forward,
                      onPressed: () => open(c),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            BigButton(
              label: 'Start a new case',
              icon: Icons.add,
              filled: false,
              onPressed: () {
                ref.read(caseBookProvider.notifier).startNew();
                context.push('/case-file');
              },
            ),
          ],
        ),
      ),
    );
  }
}
