import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/accessible.dart';
import '../../core/widgets/common.dart';
import '../guide/guide_screen.dart';
import 'case_book.dart';

/// Before a payment: review it, compare details, look back, or wait.
class BeforeScreen extends ConsumerWidget {
  const BeforeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(caseBookProvider.select((b) => b.current != null));
    return Scaffold(
      appBar: AppBar(title: const Text('Before I pay')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'What would help?',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 14),
          for (final (icon, label, subtitle, route) in [
            (
              Icons.payments_outlined,
              'They want more money',
              'A fee, a tax, or another payment',
              '/more-money',
            ),
            (
              Icons.fact_check_outlined,
              'Review a payment',
              'A few questions before you decide',
              '/brake',
            ),
            (
              Icons.compare_arrows,
              'The payment details changed',
              'Compare the old and new message',
              '/compare',
            ),
            (
              Icons.history,
              open ? 'See what I’ve sent' : 'Add up what I’ve sent',
              'Earlier payments to the same people',
              '/case-file',
            ),
            (
              Icons.schedule_outlined,
              'I’ll wait',
              'Set a private reminder',
              '/wait',
            ),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ChoiceRow(
                icon: icon,
                label: label,
                subtitle: subtitle,
                onTap: () => context.push(route),
              ),
            ),
          const SizedBox(height: 8),
          BigButton(
            label: 'I already sent money',
            icon: Icons.receipt_long_outlined,
            filled: false,
            onPressed: () => context.push('/paid'),
          ),
          const GuideLink(),
        ],
      ),
    );
  }
}
