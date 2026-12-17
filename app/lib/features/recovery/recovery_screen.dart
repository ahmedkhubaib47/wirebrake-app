import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/widgets/common.dart';

class Playbook {
  const Playbook({
    required this.title,
    required this.intro,
    required this.steps,
  });

  final String title;
  final String intro;
  final List<String> steps;
}

const playbooks = <Playbook>[
  Playbook(
    title: 'I already sent money',
    intro:
        'Act fast. The first hours matter most, and you are not in '
        'trouble for reporting.',
    steps: [
      'Call your bank or card company right now, on the number on your card. Ask them to stop or recall the payment and flag fraud.',
      'If it was a wire, ask the bank to request a recall immediately. Speed matters more than anything.',
      'Write down everything you remember: names, numbers, amounts, times. Keep screenshots and receipts.',
      'Report it at reportfraud.ftc.gov and ic3.gov (links below).',
      'Tell a family member. Scammers often come back pretending to recover your money for a fee; that is a second scam.',
    ],
  ),
  Playbook(
    title: 'I shared a code or password',
    intro:
        'A shared code can let someone into your account. Lock it '
        'down now.',
    steps: [
      'Call your bank on the number on your card and tell them a code or password was shared. Ask them to secure the account.',
      'Change the password for that account, and any other account using the same password.',
      'Turn on two-step verification where you can.',
      'Watch statements closely for the next few weeks and dispute anything you do not recognize.',
    ],
  ),
  Playbook(
    title: 'I clicked a link',
    intro:
        'Clicking alone is usually not the disaster. What matters is '
        'whether you typed anything or downloaded a file.',
    steps: [
      'If you entered card or bank details, call your bank now and ask for a new card and fraud monitoring.',
      'If you downloaded a file, do not open it again. Delete it and run your device security scan.',
      'Change passwords for accounts you typed into the page.',
      'Delete the message so nobody else in the family taps it.',
    ],
  ),
  Playbook(
    title: 'I let someone control my device',
    intro:
        'Remote access means they may have seen passwords and bank '
        'logins. Treat the device as untrusted until checked.',
    steps: [
      'Disconnect the device from Wi-Fi right away.',
      'From a different, trusted phone, call your bank and secure your accounts.',
      'Change important passwords from a different device, starting with email and banking.',
      'Have the device checked by a trusted repair shop or family member before using it for banking again.',
      'Uninstall the remote-access program they had you install.',
    ],
  ),
  Playbook(
    title: 'I bought gift cards',
    intro:
        'Gift card money moves fast, but acting immediately can '
        'sometimes freeze the balance.',
    steps: [
      'Call the gift card company immediately (number on the back of the card). Ask them to freeze the card and refund the balance.',
      'Keep the cards and receipts; the numbers on them are evidence.',
      'If you read the numbers to someone, assume the money is being spent now. Every minute counts.',
      'Report it at reportfraud.ftc.gov and tell the store where you bought the cards.',
    ],
  ),
];

/// The Golden Hour recovery plan: what to do in the first hours after
/// money was sent, a code was shared, or a link was clicked.
/// (Route name stays /recovery.)
class RecoveryScreen extends StatelessWidget {
  const RecoveryScreen({super.key});

  Future<void> _open(String url) async {
    final uri = Uri.parse(url);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Link stays visible on screen so the user can type it manually.
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Golden Hour recovery plan')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('The first hours matter most', style: textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            'You are not alone, and it is not your fault. These scams '
            'are designed by professionals. This Golden Hour recovery '
            'plan walks you through what to do now, step by step, for '
            'your situation.',
            style: textTheme.bodyLarge,
          ),
          const SizedBox(height: 12),
          for (final playbook in playbooks)
            Card(
              margin: const EdgeInsets.symmetric(vertical: 6),
              child: ExpansionTile(
                title: Text(playbook.title, style: textTheme.titleLarge),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(playbook.intro, style: textTheme.bodyLarge),
                  const SizedBox(height: 10),
                  for (var i = 0; i < playbook.steps.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 15,
                            backgroundColor: WireBrakeColors.surfaceHigh,
                            child: Text(
                              '${i + 1}',
                              style: const TextStyle(
                                color: WireBrakeColors.steel,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              playbook.steps[i],
                              style: textTheme.bodyLarge,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          SectionCard(
            title: 'Report and get help',
            icon: Icons.support_agent_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _HelpLink(
                  label: 'Report fraud to the FTC',
                  detail: 'reportfraud.ftc.gov',
                  onTap: () => _open('https://reportfraud.ftc.gov'),
                ),
                _HelpLink(
                  label: 'Report internet crime to the FBI (IC3)',
                  detail: 'ic3.gov',
                  onTap: () => _open('https://www.ic3.gov'),
                ),
                _HelpLink(
                  label: 'National Elder Fraud Hotline',
                  detail: '1-833-372-8311 (tap to call)',
                  onTap: () => _open('tel:1-833-372-8311'),
                ),
                const SizedBox(height: 8),
                Text(
                  'If money is moving right now, call your bank first, '
                  'then report.',
                  style: textTheme.bodyLarge,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HelpLink extends StatelessWidget {
  const _HelpLink({
    required this.label,
    required this.detail,
    required this.onTap,
  });

  final String label;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(
        Icons.open_in_new,
        color: WireBrakeColors.teal,
        size: 28,
      ),
      title: Text(label),
      subtitle: Text(detail),
      onTap: onTap,
    );
  }
}
