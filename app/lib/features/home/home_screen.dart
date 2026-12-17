import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/widgets/common.dart';

/// Home hub: brand header, then the three doors as the clear primary
/// actions (check a message / about to pay / already paid), protection
/// status, and the rest of the toolkit as secondary rows.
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
            // The three doors: the primary actions, in the order a
            // worried person needs them. Everything else is secondary.
            _DoorCard(
              icon: Icons.shield_outlined,
              title: 'Check a message',
              subtitle:
                  'Paste a text, link, or number. '
                  'Get a verdict in seconds.',
              filled: true,
              onTap: () => context.push('/checker'),
            ),
            const SizedBox(height: 14),
            _DoorCard(
              icon: Icons.pan_tool_outlined,
              iconColor: WireBrakeColors.amber,
              title: "I'm about to pay someone",
              subtitle:
                  'Start the brake. Slow the payment down '
                  'and check first.',
              onTap: () => context.push('/brake'),
            ),
            const SizedBox(height: 14),
            _DoorCard(
              icon: Icons.healing_outlined,
              iconColor: WireBrakeColors.steel,
              title: 'I already paid',
              subtitle:
                  'Golden Hour recovery plan. The first hours '
                  'matter most, so start here.',
              onTap: () => context.push('/recovery'),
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
              icon: Icons.forum_outlined,
              title: 'Check a whole conversation',
              subtitle: 'Paste a full chat, message by message.',
              onTap: () => context.push('/conversation'),
            ),
            _HomeLink(
              icon: Icons.timeline_outlined,
              title: 'Case timeline',
              subtitle:
                  'Messages from one sender, in order. '
                  'See where it turned red.',
              onTap: () => context.push('/case'),
            ),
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

/// One of the three primary doors on home. The first door is the
/// filled signal-red surface; the other two are ink-navy surfaces with
/// an accent icon, so all three read as primary without shouting.
class _DoorCard extends StatelessWidget {
  const _DoorCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.iconColor = WireBrakeColors.steel,
    this.filled = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color iconColor;

  /// Filled = signal-red surface with white text (first door only).
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final titleColor = filled ? Colors.white : WireBrakeColors.textPrimary;
    final subtitleColor = filled ? Colors.white : WireBrakeColors.textSecondary;
    return Semantics(
      button: true,
      label: title,
      child: Material(
        color: filled ? WireBrakeColors.brakeDeep : WireBrakeColors.surface,
        borderRadius: BorderRadius.circular(WbRadius.lg),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(WbRadius.lg),
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(WbRadius.lg),
              border: Border.all(
                color: filled
                    ? WireBrakeColors.brakeDeep
                    : WireBrakeColors.outline,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: filled
                        ? Colors.white.withValues(alpha: 0.16)
                        : WireBrakeColors.surfaceHigh,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: filled
                          ? Colors.white.withValues(alpha: 0.45)
                          : WireBrakeColors.outline,
                    ),
                  ),
                  child: Icon(
                    icon,
                    color: filled ? Colors.white : iconColor,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: textTheme.titleLarge?.copyWith(
                          color: titleColor,
                          fontSize: 24,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: textTheme.bodyMedium?.copyWith(
                          color: subtitleColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_rounded, color: titleColor, size: 30),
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
