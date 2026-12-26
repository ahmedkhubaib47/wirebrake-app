import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../core/services/phone_actions.dart';
import '../../core/widgets/common.dart';
import '../help/my_bank_screen.dart';

/// Real callback numbers. Only numbers read on an official page are
/// listed; everything else points to the user's own card or statement.
class OfficialScreen extends ConsumerWidget {
  const OfficialScreen({super.key});

  Future<void> _dial(
    BuildContext context,
    WidgetRef ref,
    OfficialOrg org,
  ) async {
    // Opens the dialer with the number filled in. Never places a call.
    final opened = await ref.read(uriOpenerProvider)(
      Uri(scheme: 'tel', path: '+1${org.phone}'),
    );
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Dial ${formatUsNumber(org.phone!)}.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final listed = officialOrgs.where((o) => o.phone != null).toList();
    final groups = {for (final o in listed) o.group};
    return Scaffold(
      appBar: AppBar(title: const Text('Official numbers')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Hang up first. Then call from here. If one of these numbers '
            'called you, that proves nothing: caller ID can be faked.',
            style: textTheme.bodyLarge,
          ),
          const SizedBox(height: 14),
          const CallMyBank(),
          for (final group in groups)
            SectionCard(
              title: group,
              icon: Icons.phone_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final org in listed.where((o) => o.group == group))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: BigButton(
                        label: '${org.name}\n${formatUsNumber(org.phone!)}',
                        icon: Icons.call_outlined,
                        filled: false,
                        onPressed: () => _dial(context, ref, org),
                      ),
                    ),
                ],
              ),
            ),
          SectionCard(
            title: 'Not on this list?',
            icon: Icons.credit_card_outlined,
            child: Text(
              'Use the number on the back of your card, on a paper '
              'statement, or in the company\'s own app. Do not search the '
              'web for a support number: scammers buy ads that show their '
              'own.',
              style: textTheme.bodyLarge,
            ),
          ),
          Text(
            'Numbers checked on official pages on December 22, 2026. '
            'WireBrake is not a government app and is not affiliated with '
            'any agency or bank listed here.',
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
