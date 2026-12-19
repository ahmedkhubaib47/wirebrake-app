import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/providers.dart';
import '../../core/storage/storage.dart';
import '../../core/widgets/common.dart';

/// The alert message sent to a trusted contact. It carries the risk level
/// and time only, never the checked message content.
String composeAlertText({required String level, required DateTime at}) {
  final when = DateFormat('MMM d, h:mm a').format(at);
  final levelText = switch (level) {
    'danger' => 'DANGER - likely a scam',
    'suspicious' => 'SUSPICIOUS - possible scam',
    _ => 'checked a message',
  };
  return 'WireBrake alert: I just checked a message and it looked like '
      '$levelText ($when). I have not sent any money. Please call me so '
      'we can look at it together.';
}

class FamilyScreen extends ConsumerWidget {
  const FamilyScreen({super.key, this.alertLevel});

  /// Set when arriving from a verdict: alerts composed here carry this
  /// risk level.
  final String? alertLevel;

  Future<void> _alert(
    BuildContext context,
    WidgetRef ref,
    TrustedContact contact,
  ) async {
    final level = alertLevel ?? 'suspicious';
    final text = composeAlertText(level: level, at: DateTime.now());
    final smsUri = Uri(
      scheme: 'sms',
      path: contact.phone,
      queryParameters: {'body': text},
    );
    var launched = false;
    try {
      launched = await launchUrl(smsUri);
    } catch (_) {
      launched = false;
    }
    if (!launched) {
      await Share.share(text, subject: 'WireBrake alert');
    }
    await ref
        .read(alertsProvider.notifier)
        .record(
          AlertRecord(
            at: DateTime.now(),
            level: level,
            contactName: contact.name,
          ),
        );
  }

  Future<void> _addContact(BuildContext context, WidgetRef ref) async {
    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    final relationshipController = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add a trusted contact'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Name'),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneController,
                decoration: const InputDecoration(labelText: 'Phone number'),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: relationshipController,
                decoration: const InputDecoration(
                  labelText: 'Relationship (for example: daughter)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == true &&
        nameController.text.trim().isNotEmpty &&
        phoneController.text.trim().isNotEmpty) {
      await ref
          .read(contactsProvider.notifier)
          .add(
            TrustedContact(
              id: DateTime.now().microsecondsSinceEpoch.toString(),
              name: nameController.text.trim(),
              phone: phoneController.text.trim(),
              relationship: relationshipController.text.trim(),
            ),
          );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contacts = ref.watch(contactsProvider);
    final alerts = ref.watch(alertsProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Trusted contacts')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          if (alertLevel != null)
            Container(
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: WireBrakeColors.amberLight,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: WireBrakeColors.amber, width: 2),
              ),
              child: Text(
                'Tap "Alert" next to a family member to text them about '
                'this ${alertLevel == 'danger' ? 'dangerous' : 'suspicious'} '
                'message. The text includes the risk level and time only, '
                'never the message itself.',
                style: textTheme.bodyLarge,
              ),
            ),
          Text(
            'People you trust, saved only on this phone. Nothing is '
            'uploaded.',
            style: textTheme.bodyLarge,
          ),
          const SizedBox(height: 12),
          if (contacts.isEmpty)
            SectionCard(
              title: 'No trusted contacts yet',
              icon: Icons.people_outline,
              child: Text(
                'Add a family member or friend. When a message looks '
                'like a scam, you can alert them with one tap.',
                style: textTheme.bodyLarge,
              ),
            ),
          for (final contact in contacts)
            Card(
              margin: const EdgeInsets.symmetric(vertical: 6),
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: WireBrakeColors.surfaceHigh,
                  child: Icon(Icons.person, color: WireBrakeColors.steel),
                ),
                title: Text(contact.name),
                subtitle: Text(
                  [
                    if (contact.relationship.isNotEmpty) contact.relationship,
                    contact.phone,
                  ].join(' - '),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _alert(context, ref, contact),
                      icon: const Icon(Icons.sms_outlined),
                      label: const Text('Alert'),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: 'Remove ${contact.name}',
                      onPressed: () => ref
                          .read(contactsProvider.notifier)
                          .remove(contact.id),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          BigButton(
            label: 'Add a trusted contact',
            icon: Icons.person_add_outlined,
            onPressed: () => _addContact(context, ref),
          ),
          if (alerts.isNotEmpty)
            SectionCard(
              title: 'Alert history',
              icon: Icons.history,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final alert in alerts.take(20))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        '${DateFormat('MMM d, h:mm a').format(alert.at)} - '
                        'alerted ${alert.contactName} '
                        '(${alert.level})',
                        style: textTheme.bodyLarge,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
