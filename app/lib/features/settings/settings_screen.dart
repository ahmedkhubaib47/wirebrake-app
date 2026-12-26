import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/providers.dart';
import '../../core/services/counters.dart';
import '../../core/services/endpoint.dart';
import '../../core/storage/storage.dart';
import '../../core/widgets/common.dart';
import '../cases/case_book.dart';
import '../family_live/family_store.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final TextEditingController _urlController;
  late final TextEditingController _countersUrlController;
  final TextEditingController _apiKeyController = TextEditingController();
  bool _apiKeyLoaded = false;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(
      text: ref.read(settingsProvider).backendUrl,
    );
    _countersUrlController = TextEditingController(
      text: ref.read(settingsProvider).countersBackendUrl,
    );
    ref.read(vaultProvider).read(VaultKeys.backendApiKey).then((key) {
      if (mounted && key != null) {
        setState(() {
          _apiKeyController.text = key;
          _apiKeyLoaded = true;
        });
      }
    });
  }

  @override
  void dispose() {
    _urlController.dispose();
    _countersUrlController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _saveBackend() async {
    await ref
        .read(settingsProvider.notifier)
        .setBackend(url: _urlController.text.trim());
    await ref
        .read(vaultProvider)
        .write(VaultKeys.backendApiKey, _apiKeyController.text.trim());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Second-opinion settings saved.')),
    );
  }

  Future<void> _saveCounters() async {
    await ref
        .read(settingsProvider.notifier)
        .setCounters(url: _countersUrlController.text.trim());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Anonymous-count settings saved.')),
    );
  }

  Future<void> _deleteAllData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete all WireBrake data?'),
        content: const Text(
          'This removes your safe word, trusted contacts, linked phones, '
          'bank numbers, '
          'saved cases, reminders, practice results, alert history, and '
          'settings from '
          'this phone. '
          'It cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: WireBrakeColors.brakeDeep,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete everything'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    // First, while the links are still readable.
    await ref.read(familyLiveProvider.notifier).reset();
    await ref.read(localStoreProvider).deleteAll();
    await ref.read(vaultProvider).deleteAll();
    await ref.read(safetyPackProvider.notifier).reset();
    ref.read(caseBookProvider.notifier).reset();
    ref.read(settingsProvider.notifier).reset();
    ref.read(contactsProvider.notifier).reset();
    ref.read(alertsProvider.notifier).reset();
    ref.read(banksProvider.notifier).reset();
    ref.read(verdictsProvider.notifier).reset();
    ref.invalidate(safeWordSetProvider);
    if (!mounted) return;
    setState(() {
      _urlController.clear();
      _countersUrlController.clear();
      _apiKeyController.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('All WireBrake data deleted.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final verdicts = ref.watch(verdictsProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          SectionCard(
            title: 'Reading and tapping',
            icon: Icons.text_fields,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Elder mode'),
              subtitle: const Text(
                'Text at least 1.3 times bigger, high contrast, and '
                'buttons at least 56dp tall.',
              ),
              value: settings.elderMode,
              onChanged: (value) =>
                  ref.read(settingsProvider.notifier).setElderMode(value),
            ),
          ),
          SectionCard(
            title: 'Privacy',
            icon: Icons.lock_outline,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Remember past verdicts'),
                  subtitle: const Text(
                    'Off by default. When on, WireBrake keeps only the '
                    'risk level, score, and date of each check. The '
                    'message itself is never stored.',
                  ),
                  value: settings.storeVerdicts,
                  onChanged: (value) => ref
                      .read(settingsProvider.notifier)
                      .setStoreVerdicts(value),
                ),
                if (settings.storeVerdicts && verdicts.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text('Past verdicts:', style: textTheme.titleMedium),
                  for (final verdict in verdicts.take(10))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(
                        '${DateFormat('MMM d, h:mm a').format(verdict.at)}'
                        ' - ${_verdict(verdict.level)}',
                        style: textTheme.bodyLarge,
                      ),
                    ),
                ],
              ],
            ),
          ),
          SectionCard(
            title: 'Your data',
            icon: Icons.delete_outline,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Everything WireBrake knows lives on this phone: '
                  'settings, trusted contacts, saved cases, and the '
                  'safe word in secure storage. There are no accounts '
                  'and no ads or trackers.',
                  style: textTheme.bodyLarge,
                ),
                const SizedBox(height: 12),
                BigButton(
                  label: 'Delete all my data',
                  icon: Icons.delete_forever_outlined,
                  filled: false,
                  onPressed: _deleteAllData,
                ),
              ],
            ),
          ),
          if (defaultCountersUrl.isNotEmpty) _counts(settings, textTheme),
          SectionCard(
            title: 'About WireBrake',
            icon: Icons.info_outline,
            child: Text(
              'Version $wireBrakeAppVersion\n\n'
              'Put a brake on the scam before the money moves.\n\n'
              'WireBrake checks messages on your phone and explains '
              'the warning signs in plain English. It can be wrong in '
              'both directions: finding nothing does not prove a '
              'message is safe, and a warning does not prove it is a '
              'scam. It never blocks your calls or your money.\n\n'
              'WireBrake is not a bank, not a government agency, and '
              'not financial or legal advice. When in doubt, call your '
              'bank on the number on your card, or the National Elder '
              'Fraud Hotline at 1-833-372-8311.',
              style: textTheme.bodyLarge,
            ),
          ),
          // Nobody needs these to use the app, so they stay folded away.
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            maintainState: true,
            title: Text('For developers', style: textTheme.titleMedium),
            subtitle: const Text('You don’t need anything in here.'),
            children: [
              if (defaultCountersUrl.isEmpty) _counts(settings, textTheme),
              SectionCard(
                title: 'Online second opinion (optional)',
                icon: Icons.cloud_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Ask a server for a second opinion'),
                      subtitle: const Text(
                        'Off by default. When on, the text or link you check '
                        'is sent to the server below for a second opinion, '
                        'shown next to the on-device result. Leave this '
                        'off unless you set up or trust that server.',
                      ),
                      value: settings.backendEnabled,
                      onChanged: (value) => ref
                          .read(settingsProvider.notifier)
                          .setBackend(enabled: value),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _urlController,
                      keyboardType: TextInputType.url,
                      style: textTheme.bodyLarge,
                      decoration: const InputDecoration(
                        labelText: 'Server address (https://...)',
                        helperText: 'Checks are sent to {address}/v1/check.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _apiKeyController,
                      obscureText: true,
                      style: textTheme.bodyLarge,
                      decoration: InputDecoration(
                        labelText: 'API key',
                        helperText: _apiKeyLoaded
                            ? 'Saved in secure storage on this phone.'
                            : 'Stored in secure storage on this phone.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    BigButton(
                      label: 'Save second-opinion settings',
                      icon: Icons.save_outlined,
                      filled: false,
                      onPressed: _saveBackend,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _counts(AppSettings settings, TextTheme textTheme) => SectionCard(
    title: 'Anonymous counts (optional)',
    icon: Icons.bar_chart_outlined,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Share anonymous counts'),
          subtitle: const Text(
            'Off by default. When on, WireBrake sends only '
            'counts like "a brake was shown" with the friction '
            'level, scam type, amount band (never the exact '
            'amount), payment type, outcome, app and policy '
            'versions, and the date. No message text, names, '
            'or numbers are ever sent. The app works fully '
            'with this off.',
          ),
          value: settings.shareAnonymousCounts,
          onChanged: (value) =>
              ref.read(settingsProvider.notifier).setCounters(share: value),
        ),
        // Release builds carry the counts server address
        // (WIREBRAKE_COUNTERS_URL), so users only flip the
        // switch. The address field appears only when no server
        // was built in (development and research builds).
        if (defaultCountersUrl.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Counts go securely to the WireBrake counts server.',
              style: textTheme.bodyMedium,
            ),
          )
        else ...[
          const SizedBox(height: 12),
          TextField(
            controller: _countersUrlController,
            keyboardType: TextInputType.url,
            style: textTheme.bodyLarge,
            decoration: const InputDecoration(
              labelText: 'Counts server address (https://...)',
              helperText: 'Counts are sent to {address}/v1/counters.',
            ),
          ),
          const SizedBox(height: 12),
          BigButton(
            label: 'Save anonymous-count settings',
            icon: Icons.save_outlined,
            filled: false,
            onPressed: _saveCounters,
          ),
        ],
      ],
    ),
  );

  static String _verdict(String level) =>
      riskLabel(RiskLevel.values.asNameMap()[level] ?? RiskLevel.suspicious);
}
