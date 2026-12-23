import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/widgets/accessible.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('More')),
    body: ListView(
      cacheExtent: 10000,
      padding: const EdgeInsets.all(20),
      children: [
        ChoiceRow(
          icon: Icons.trending_up,
          label: 'Check an investment or app',
          subtitle: 'Trading, crypto, betting, online jobs',
          onTap: () => c.push('/platform'),
        ),
        const SizedBox(height: 12),
        ChoiceRow(
          icon: Icons.phone_forwarded_outlined,
          label: 'Official numbers',
          subtitle: 'Banks, Medicare, Social Security',
          onTap: () => c.push('/official'),
        ),
        const SizedBox(height: 12),
        ChoiceRow(
          icon: Icons.security_outlined,
          label: 'Phone protection',
          subtitle: 'Call warnings and screen-control apps',
          onTap: () => c.push('/protection'),
        ),
        const SizedBox(height: 12),
        ChoiceRow(
          icon: Icons.people_outline,
          label: 'People I trust',
          subtitle: 'Trusted contacts and family safe word',
          onTap: () => c.push('/family'),
        ),
        const SizedBox(height: 12),
        ChoiceRow(
          icon: Icons.people_outline,
          label: 'Ask for a second look',
          subtitle: 'Preview a message to someone you trust',
          onTap: () => c.push('/second-look'),
        ),
        const SizedBox(height: 12),
        ChoiceRow(
          icon: Icons.rule_outlined,
          label: 'My payment rules',
          subtitle: 'Rules you choose, in plain words',
          onTap: () => c.push('/payment-rules'),
        ),
        const SizedBox(height: 12),
        ChoiceRow(
          icon: Icons.key_outlined,
          label: 'Family safe word',
          onTap: () => c.push('/safeword'),
        ),
        const SizedBox(height: 12),
        ChoiceRow(
          icon: Icons.folder_outlined,
          label: 'Saved cases',
          subtitle: 'Case timeline on this phone',
          onTap: () => c.push('/case'),
        ),
        const SizedBox(height: 12),
        ChoiceRow(
          icon: Icons.school_outlined,
          label: 'Practice',
          subtitle: 'Practice drills',
          onTap: () => c.push('/drills'),
        ),
        const SizedBox(height: 12),
        ChoiceRow(
          icon: Icons.forum_outlined,
          label: 'Check a whole conversation',
          onTap: () => c.push('/conversation'),
        ),
        const SizedBox(height: 12),
        ChoiceRow(
          icon: Icons.phone_in_talk_outlined,
          label: 'Someone just called me',
          onTap: () => c.push('/call-aftercare'),
        ),
        const SizedBox(height: 12),
        ChoiceRow(
          icon: Icons.qr_code_scanner,
          label: 'Check a QR code',
          subtitle: 'Preview safely, never opens',
          onTap: () => c.push('/qr'),
        ),
        const SizedBox(height: 12),
        ChoiceRow(
          icon: Icons.settings_outlined,
          label: 'Settings',
          onTap: () => c.push('/settings'),
        ),
      ],
    ),
  );
}
