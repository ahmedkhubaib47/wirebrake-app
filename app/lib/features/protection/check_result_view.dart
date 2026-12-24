import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/providers.dart';
import '../../core/services/defang.dart';
import '../../core/storage/storage.dart';
import '../../core/widgets/common.dart';

/// Word + icon + color for a link, number, or platform result. "Unknown"
/// is grey with a question mark, never green: not knowing is not a pass.
({String label, IconData icon, Color color, Color background}) checkStyle(
  CheckStatus status,
) => switch (status) {
  CheckStatus.reported => (
    label: 'Reported',
    icon: Icons.dangerous,
    color: WireBrakeColors.danger,
    background: WireBrakeColors.dangerLight,
  ),
  CheckStatus.suspicious => (
    label: 'Stop and verify',
    icon: Icons.warning_amber_rounded,
    color: WireBrakeColors.danger,
    background: WireBrakeColors.dangerLight,
  ),
  CheckStatus.unknown => (
    label: 'Not known',
    icon: Icons.help_outline,
    color: WireBrakeColors.textSecondary,
    background: WireBrakeColors.surfaceHigh,
  ),
  CheckStatus.official => (
    label: 'Official listing',
    icon: Icons.verified_outlined,
    color: WireBrakeColors.steel,
    background: WireBrakeColors.tealLight,
  ),
};

/// Shows one [CheckResult]. The subject is defanged and never tappable.
class CheckResultView extends StatelessWidget {
  const CheckResultView({super.key, required this.result});

  final CheckResult result;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final style = checkStyle(result.status);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: style.background,
            borderRadius: BorderRadius.circular(WbRadius.lg),
            border: Border.all(color: style.color, width: 2),
          ),
          child: Column(
            children: [
              Icon(style.icon, color: style.color, size: 56),
              const SizedBox(height: 10),
              Text(
                style.label,
                textAlign: TextAlign.center,
                style: textTheme.titleLarge?.copyWith(color: style.color),
              ),
              const SizedBox(height: 6),
              Text(
                result.headline,
                textAlign: TextAlign.center,
                style: textTheme.headlineSmall,
              ),
              if (result.subject.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  // The user typed the number, so show it readably. Links
                  // stay broken up so they cannot be followed.
                  result.subject.contains(RegExp('[a-z]'))
                      ? defangForDisplay(result.subject)
                      : result.subject,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyLarge,
                ),
              ],
            ],
          ),
        ),
        SectionCard(
          title: 'What to do next',
          icon: Icons.flag_outlined,
          child: Text(result.nextStep, style: textTheme.bodyLarge),
        ),
        SectionCard(
          title: 'Why we say this',
          icon: Icons.info_outline,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final reason in result.reasons)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Text('• ${reason.text}', style: textTheme.bodyLarge),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Arguments for the result page of a link or number check.
class CheckResultArgs {
  const CheckResultArgs({required this.result, required this.title, this.link});

  final CheckResult result;
  final String title;

  /// The address to look up online when the user has opted in.
  final String? link;
}

class CheckResultScreen extends ConsumerWidget {
  const CheckResultScreen({super.key, required this.args});

  final CheckResultArgs args;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(settingsProvider).backendEnabled;
    return Scaffold(
      appBar: AppBar(title: Text(args.title)),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          CheckResultView(result: args.result),
          if (online && args.link != null) _OnlineLinkCheck(link: args.link!),
          const SizedBox(height: 12),
          BigButton(
            label: 'Check what they said',
            icon: Icons.message_outlined,
            onPressed: () => context.push('/checker'),
          ),
          const SizedBox(height: 12),
          BigButton(
            label: 'Find an official number',
            icon: Icons.phone_forwarded_outlined,
            filled: false,
            onPressed: () => context.push('/official'),
          ),
          const SizedBox(height: 12),
          BigButton(
            label: "I'm about to pay",
            icon: Icons.pan_tool_outlined,
            filled: false,
            onPressed: () => context.push('/brake'),
          ),
          const SizedBox(height: 16),
          Text(
            'This check ran on your phone. WireBrake can be wrong in both '
            'directions.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

/// Opt-in lookup on the user's own server. It can add a warning; it can
/// never remove one.
class _OnlineLinkCheck extends ConsumerStatefulWidget {
  const _OnlineLinkCheck({required this.link});

  final String link;

  @override
  ConsumerState<_OnlineLinkCheck> createState() => _OnlineLinkCheckState();
}

class _OnlineLinkCheckState extends ConsumerState<_OnlineLinkCheck> {
  late final Future<bool?> _listed = _ask();

  Future<bool?> _ask() async {
    final settings = ref.read(settingsProvider);
    final key =
        await ref.read(vaultProvider).read(VaultKeys.backendApiKey) ?? '';
    return ref
        .read(backendClientProvider)
        .linkListed(
          baseUrl: settings.backendUrl,
          apiKey: key,
          link: widget.link,
        );
  }

  @override
  Widget build(BuildContext context) => SectionCard(
    title: 'Online link check',
    icon: Icons.cloud_outlined,
    child: FutureBuilder<bool?>(
      future: _listed,
      builder: (context, snapshot) => Text(
        snapshot.connectionState != ConnectionState.done
            ? 'Asking the server...'
            : switch (snapshot.data) {
                true =>
                  'This address is on a list of dangerous sites. Do not '
                      'open it.',
                false =>
                  'It is not on the online list. New fake sites take time to '
                      'be listed, so this does not mean it is safe.',
                null =>
                  'The server could not be reached. The result above still '
                      'stands.',
              },
        style: Theme.of(context).textTheme.bodyLarge,
      ),
    ),
  );
}
