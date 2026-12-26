import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/widgets/accessible.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  static const _groups = <(String, List<(IconData, String, String?, String)>)>[
    (
      'Check something',
      [
        (
          Icons.forum_outlined,
          'Check a whole conversation',
          'Look for a slow pattern across a chat',
          '/conversation',
        ),
        (
          Icons.trending_up,
          'Check an investment or app',
          'Trading, crypto, betting, online jobs',
          '/platform',
        ),
        (
          Icons.compare_arrows,
          'Compare payment requests',
          'Did the bank details change?',
          '/compare',
        ),
        (
          Icons.qr_code_scanner,
          'Check a QR code',
          'Preview safely, never opens',
          '/qr',
        ),
      ],
    ),
    (
      'Before you pay',
      [
        (
          Icons.pan_tool_outlined,
          'Help me now',
          'When someone is pushing you',
          '/help',
        ),
        (
          Icons.chat_outlined,
          'Talk to WireBrake',
          'Type or tap, one step at a time',
          '/guide',
        ),
        (
          Icons.fact_check_outlined,
          'Before I pay',
          'Review, compare, or wait',
          '/before',
        ),
        (
          Icons.badge_outlined,
          'Show the private help card',
          'Hand it to a bank teller or store clerk',
          '/teller',
        ),
        (
          Icons.phone_in_talk_outlined,
          'Someone just called me',
          null,
          '/call-aftercare',
        ),
        (
          Icons.rule_outlined,
          'My payment rules',
          'Rules you choose, in plain words',
          '/payment-rules',
        ),
      ],
    ),
    (
      'After you paid',
      [
        (
          Icons.fact_check_outlined,
          'After the report',
          'What they said, and what to ask next',
          '/after-report',
        ),
        (
          Icons.assignment_outlined,
          'Facts for a report form',
          'One page for your bank, the FTC or the FBI',
          '/report-page',
        ),
      ],
    ),
    (
      'People and numbers',
      [
        (
          Icons.volunteer_activism_outlined,
          'I’m worried about someone',
          'What to say when they don’t believe you',
          '/worried',
        ),
        (
          Icons.notifications_active_outlined,
          'Family alerts',
          'Link two phones. They can answer STOP',
          '/family-live',
        ),
        (
          Icons.account_balance_outlined,
          'My bank\'s number',
          'Save it once, call it from any warning',
          '/my-bank',
        ),
        (
          Icons.phone_forwarded_outlined,
          'Official numbers',
          'Banks, Medicare, Social Security',
          '/official',
        ),
        (Icons.people_outline, 'People I trust', 'Trusted contacts', '/family'),
        (
          Icons.sms_outlined,
          'Ask my family',
          'Text one person before you pay',
          '/ask-family',
        ),
        (
          Icons.visibility_outlined,
          'Ask for a second look',
          'Preview a message to someone you trust',
          '/second-look',
        ),
        (Icons.key_outlined, 'Family safe word', null, '/safeword'),
      ],
    ),
    (
      'This phone',
      [
        (
          Icons.security_outlined,
          'Phone protection',
          'Scam warnings and the help button',
          '/protection',
        ),
        (
          Icons.folder_outlined,
          'Saved cases',
          'What you chose to keep on this phone',
          '/cases',
        ),
        (
          Icons.school_outlined,
          'Practice',
          'Made-up stories. Nothing real is called or sent',
          '/practice',
        ),
        (Icons.quiz_outlined, 'Scam quiz', null, '/drills'),
        (Icons.settings_outlined, 'Settings', null, '/settings'),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    // Second lines doubled the scrolling at large text sizes.
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.35;
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          for (final (heading, rows) in _groups) ...[
            Semantics(
              header: true,
              child: Text(
                heading,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: 10),
            for (final (icon, label, subtitle, route) in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ChoiceRow(
                  icon: icon,
                  label: label,
                  subtitle: large ? null : subtitle,
                  onTap: () => context.push(route),
                ),
              ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}
