import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/widgets/common.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final safeWordSet = ref.watch(safeWordSetProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('WireBrake'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Settings',
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Put a brake on the scam before the money moves.',
            style: textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Check a suspicious message, slow down a payment, or practice '
            'spotting scams. Everything stays on your phone.',
            style: textTheme.bodyLarge,
          ),
          const SizedBox(height: 20),
          BigButton(
            label: 'Check a message',
            icon: Icons.search,
            onPressed: () => context.push('/checker'),
          ),
          const SizedBox(height: 12),
          BigButton(
            label: 'About to send money? Start the brake',
            icon: Icons.pan_tool_outlined,
            onPressed: () => context.push('/brake'),
          ),
          const SizedBox(height: 12),
          BigButton(
            label: 'Check a whole conversation',
            icon: Icons.forum_outlined,
            filled: false,
            onPressed: () => context.push('/conversation'),
          ),
          SectionCard(
            title: 'Family safe word',
            icon: Icons.key_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  safeWordSet.when(
                    data: (set) => set
                        ? 'Your safe word is set up. A real family member '
                              'in trouble can prove who they are.'
                        : 'Not set up yet. A family safe word proves a '
                              'caller is really family, even if the voice '
                              'sounds right.',
                    loading: () => 'Checking...',
                    error: (_, _) => 'Safe word status unavailable.',
                  ),
                  style: textTheme.bodyLarge,
                ),
                const SizedBox(height: 12),
                BigButton(
                  label: safeWordSet.valueOrNull == true
                      ? 'View safe word and rules'
                      : 'Set up a safe word',
                  icon: Icons.family_restroom,
                  filled: false,
                  onPressed: () => context.push('/safeword'),
                ),
              ],
            ),
          ),
          SectionCard(
            title: 'Bigger text (elder mode)',
            icon: Icons.text_fields,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Elder mode'),
              subtitle: const Text(
                'Larger text, stronger contrast, bigger buttons.',
              ),
              value: settings.elderMode,
              onChanged: (value) =>
                  ref.read(settingsProvider.notifier).setElderMode(value),
            ),
          ),
          const SizedBox(height: 8),
          _HomeLink(
            icon: Icons.school_outlined,
            title: 'Practice drills',
            subtitle: 'Spot the warning signs in practice messages.',
            onTap: () => context.push('/drills'),
          ),
          _HomeLink(
            icon: Icons.people_outline,
            title: 'Trusted contacts',
            subtitle: 'Family you can alert with one tap.',
            onTap: () => context.push('/family'),
          ),
          _HomeLink(
            icon: Icons.healing_outlined,
            title: 'Something already happened?',
            subtitle: 'Step-by-step help if money was sent or a link clicked.',
            onTap: () => context.push('/recovery'),
          ),
          const SizedBox(height: 16),
          Text(
            'WireBrake can be wrong. A low-risk result does not prove a '
            'message is safe. When in doubt, call the person or your bank '
            'on a number you already trust.',
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _HomeLink extends StatelessWidget {
  const _HomeLink({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ListTile(
        leading: Icon(icon, color: WireBrakeColors.teal, size: 30),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
