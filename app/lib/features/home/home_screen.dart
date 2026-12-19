import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../core/widgets/accessible.dart';
import '../../core/widgets/common.dart';

/// v0.5 home: navy header, reading bar, "How can we help?" + four rows.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              Container(
                color: WireBrakeColors.navyHeader,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'WireBrake',
                        style: TextStyle(
                          fontFamily: 'Lora',
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => context.push('/more'),
                      icon: const Icon(Icons.menu, color: Colors.white),
                      label: const Text(
                        'More',
                        style: TextStyle(color: Colors.white, fontSize: 19),
                      ),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(60, 60),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.settings_outlined,
                        color: Colors.white,
                      ),
                      tooltip: 'Settings',
                      onPressed: () => context.push('/settings'),
                      style: IconButton.styleFrom(
                        minimumSize: const Size(60, 60),
                      ),
                    ),
                  ],
                ),
              ),
              ReadingBar(
                onReadAloud: () {},
                onTextSize: () => ref
                    .read(settingsProvider.notifier)
                    .setElderMode(!settings.elderMode),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'How can we help?',
                      style: TextStyle(
                        fontFamily: 'Lora',
                        fontSize: 34,
                        height: 41 / 34,
                        fontWeight: FontWeight.w700,
                        color: WireBrakeColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ChoiceRow(
                      icon: Icons.account_balance_wallet_outlined,
                      label: "I'm about to pay",
                      onTap: () => context.push('/brake'),
                    ),
                    const SizedBox(height: 12),
                    ChoiceRow(
                      icon: Icons.receipt_long_outlined,
                      label: 'I already paid',
                      onTap: () => context.push('/recovery'),
                    ),
                    const SizedBox(height: 12),
                    ChoiceRow(
                      icon: Icons.phone_iphone,
                      label: 'I shared a code or personal details',
                      onTap: () => context.push('/exposure'),
                    ),
                    const SizedBox(height: 12),
                    ChoiceRow(
                      icon: Icons.forum_outlined,
                      label: 'Check a message',
                      onTap: () => context.push('/checker'),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => context.push('/family'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(60, 60),
                            ),
                            child: const Text('People I trust'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => context.push('/drills'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(60, 60),
                            ),
                            child: const Text('Practice'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
