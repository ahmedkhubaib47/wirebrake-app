import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/widgets/common.dart';

/// Home hub: brand header, one hero action (check), protection status,
/// then the rest of the toolkit as designed rows. Not a plain menu.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final safeWordSet = ref.watch(safeWordSetProvider);
    final textTheme = Theme.of(context).textTheme;
    final wordIsSet = safeWordSet.valueOrNull == true;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            Row(
              children: [
                const BrakeMark(size: 46),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'WireBrake',
                        style: textTheme.headlineSmall?.copyWith(
                          letterSpacing: -0.4,
                        ),
                      ),
                      Text(
                        'Scam protection, on your phone',
                        style: textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.settings_outlined),
                  tooltip: 'Settings',
                  onPressed: () => context.push('/settings'),
                  style: IconButton.styleFrom(
                    backgroundColor: WireBrakeColors.surface,
                    foregroundColor: WireBrakeColors.textPrimary,
                    side: const BorderSide(color: WireBrakeColors.outline),
                    minimumSize: const Size(52, 52),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 26),
            Text(
              'Put a brake on the scam before the money moves.',
              style: textTheme.displaySmall,
            ),
            const SizedBox(height: 10),
            Text(
              'Got a message, call, or payment request that feels off? '
              'Check it here first. Everything stays on your phone.',
              style: textTheme.bodyLarge?.copyWith(
                color: WireBrakeColors.textSecondary,
              ),
            ),
            const SizedBox(height: 22),
            _HeroCheckCard(onTap: () => context.push('/checker')),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _ActionTile(
                    icon: Icons.pan_tool_outlined,
                    iconColor: WireBrakeColors.amber,
                    title: 'About to send money? Start the brake',
                    subtitle: 'Slow a payment down',
                    onTap: () => context.push('/brake'),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _ActionTile(
                    icon: Icons.forum_outlined,
                    iconColor: WireBrakeColors.steel,
                    title: 'Check a whole conversation',
                    subtitle: 'Paste a full chat',
                    onTap: () => context.push('/conversation'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Text('Your protection', style: textTheme.titleLarge),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: WireBrakeColors.surface,
                borderRadius: BorderRadius.circular(WbRadius.lg),
                border: Border.all(color: WireBrakeColors.outline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const IconChip(icon: Icons.key_outlined),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Family safe word',
                          style: textTheme.titleMedium,
                        ),
                      ),
                      StatusPill(
                        label: wordIsSet ? 'Set up' : 'Not set up',
                        icon: wordIsSet
                            ? Icons.check_circle
                            : Icons.error_outline,
                        color: wordIsSet
                            ? WireBrakeColors.safe
                            : WireBrakeColors.amber,
                        background: wordIsSet
                            ? WireBrakeColors.safeLight
                            : WireBrakeColors.amberLight,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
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
                  const SizedBox(height: 14),
                  BigButton(
                    label: wordIsSet
                        ? 'View safe word and rules'
                        : 'Set up a safe word',
                    icon: Icons.family_restroom,
                    filled: false,
                    onPressed: () => context.push('/safeword'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                color: WireBrakeColors.surface,
                borderRadius: BorderRadius.circular(WbRadius.lg),
                border: Border.all(color: WireBrakeColors.outline),
              ),
              child: SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 6,
                ),
                secondary: const IconChip(icon: Icons.text_fields, size: 40),
                title: const Text('Elder mode'),
                subtitle: const Text(
                  'Bigger text, stronger contrast, bigger buttons.',
                ),
                value: settings.elderMode,
                onChanged: (value) =>
                    ref.read(settingsProvider.notifier).setElderMode(value),
              ),
            ),
            const SizedBox(height: 22),
            Text('More tools', style: textTheme.titleLarge),
            const SizedBox(height: 10),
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
              subtitle:
                  'Step-by-step help if money was sent or a link clicked.',
              onTap: () => context.push('/recovery'),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: WireBrakeColors.amberLight,
                borderRadius: BorderRadius.circular(WbRadius.md),
                border: Border.all(
                  color: WireBrakeColors.amber.withValues(alpha: 0.5),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline,
                    color: WireBrakeColors.amber,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'WireBrake can be wrong. A low-risk result does not '
                      'prove a message is safe. When in doubt, call the '
                      'person or your bank on a number you already trust.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: WireBrakeColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The hero action: one big red "check" surface.
class _HeroCheckCard extends StatelessWidget {
  const _HeroCheckCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: 'Check a message',
      child: Material(
        color: WireBrakeColors.brakeDeep,
        borderRadius: BorderRadius.circular(WbRadius.lg),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(WbRadius.lg),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.45),
                    ),
                  ),
                  child: const Icon(
                    Icons.shield_outlined,
                    color: Colors.white,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Check a message',
                        style: textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontSize: 24,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Paste a text, link, or number. '
                        'Get a verdict in seconds.',
                        style: textTheme.bodyMedium?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: title,
      child: Material(
        color: WireBrakeColors.surface,
        borderRadius: BorderRadius.circular(WbRadius.lg),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(WbRadius.lg),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(WbRadius.lg),
              border: Border.all(color: WireBrakeColors.outline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconChip(icon: icon, color: iconColor),
                const SizedBox(height: 14),
                Text(title, style: textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(subtitle, style: textTheme.bodyMedium),
              ],
            ),
          ),
        ),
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
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: WireBrakeColors.surface,
        borderRadius: BorderRadius.circular(WbRadius.lg),
        border: Border.all(color: WireBrakeColors.outline),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: IconChip(icon: icon, size: 46),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(
          Icons.chevron_right,
          color: WireBrakeColors.textSecondary,
        ),
        onTap: onTap,
      ),
    );
  }
}
