import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/providers.dart';
import '../../core/services/engine_service.dart';
import '../../core/storage/storage.dart';
import '../../core/widgets/common.dart';

/// Arguments for the verdict screen. [checkedText] is held in memory only
/// (for the optional backend second opinion) and never stored.
class VerdictArgs {
  const VerdictArgs({
    required this.result,
    required this.checkedText,
    required this.sourceLabel,
    this.perMessageNotes = const [],
  });

  final AnalysisResult result;
  final String checkedText;
  final String sourceLabel;
  final List<String> perMessageNotes;
}

class VerdictScreen extends ConsumerWidget {
  const VerdictScreen({super.key, required this.args});

  final VerdictArgs args;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(args.sourceLabel)),
      body: VerdictView(args: args),
    );
  }
}

/// The verdict UI, shared by the checker and conversation check.
class VerdictView extends ConsumerWidget {
  const VerdictView({super.key, required this.args});

  final VerdictArgs args;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = args.result;
    final textTheme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: riskBackground(result.level),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: riskColor(result.level), width: 2),
          ),
          child: Column(
            children: [
              TrafficLight(level: result.level),
              const SizedBox(height: 14),
              Text(
                riskLabel(result.level),
                style: textTheme.headlineMedium?.copyWith(
                  color: riskColor(result.level),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                result.headline,
                style: textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Risk score: ${(result.score * 100).round()} out of 100',
                style: textTheme.bodyMedium,
              ),
            ],
          ),
        ),
        SectionCard(
          title: 'What to do next',
          icon: Icons.flag_outlined,
          child: Text(result.nextStep, style: textTheme.bodyLarge),
        ),
        if (result.typologies.isNotEmpty)
          SectionCard(
            title: 'This looks like',
            icon: Icons.copy_all_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final match in result.typologies)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      '${match.name} '
                      '(${(match.confidence * 100).round()}% match)',
                      style: textTheme.bodyLarge,
                    ),
                  ),
              ],
            ),
          ),
        if (result.hits.isNotEmpty)
          SectionCard(
            title: 'Warning signs we found',
            icon: Icons.warning_amber_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final hit in result.hits) _EvidenceTile(hit: hit),
              ],
            ),
          )
        else
          SectionCard(
            title: 'Warning signs we found',
            icon: Icons.check_circle_outline,
            child: Text(
              'No common warning signs were found. That does not prove '
              'this is safe. Scammers change their words often.',
              style: textTheme.bodyLarge,
            ),
          ),
        if (args.perMessageNotes.isNotEmpty)
          SectionCard(
            title: 'Message by message',
            icon: Icons.forum_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final note in args.perMessageNotes)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(note, style: textTheme.bodyLarge),
                  ),
              ],
            ),
          ),
        if (settings.backendEnabled)
          _BackendSecondOpinion(text: args.checkedText),
        const SizedBox(height: 12),
        BigButton(
          label: 'Alert a trusted contact',
          icon: Icons.people_outline,
          onPressed: () => context.push('/family?level=${result.level.name}'),
        ),
        const SizedBox(height: 12),
        BigButton(
          label: 'Start the brake before paying',
          icon: Icons.pan_tool_outlined,
          filled: false,
          onPressed: () => context.push('/brake'),
        ),
        const SizedBox(height: 16),
        Text(
          'WireBrake can be wrong in both directions. Trust your '
          'instincts, and verify through a number or person you already '
          'trust.',
          style: textTheme.bodyMedium,
        ),
      ],
    );
  }
}

class _EvidenceTile extends StatelessWidget {
  const _EvidenceTile({required this.hit});

  final SignalHit hit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(signalLabel(hit.type), style: textTheme.titleMedium),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: WireBrakeColors.amberLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '"${hit.evidence}"',
              style: textTheme.bodyLarge?.copyWith(fontStyle: FontStyle.italic),
            ),
          ),
          const SizedBox(height: 4),
          Text(hit.explanation, style: textTheme.bodyLarge),
        ],
      ),
    );
  }
}

/// Optional cloud second opinion, shown only when the user opted in.
/// Failures degrade gracefully: the on-device verdict stands.
class _BackendSecondOpinion extends ConsumerStatefulWidget {
  const _BackendSecondOpinion({required this.text});

  final String text;

  @override
  ConsumerState<_BackendSecondOpinion> createState() =>
      _BackendSecondOpinionState();
}

class _BackendSecondOpinionState extends ConsumerState<_BackendSecondOpinion> {
  late final Future<BackendVerdict?> _future;

  @override
  void initState() {
    super.initState();
    _future = _fetch();
  }

  Future<BackendVerdict?> _fetch() async {
    final settings = ref.read(settingsProvider);
    final apiKey =
        await ref.read(vaultProvider).read(VaultKeys.backendApiKey) ?? '';
    return ref
        .read(backendClientProvider)
        .check(baseUrl: settings.backendUrl, apiKey: apiKey, text: widget.text);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SectionCard(
      title: 'Second opinion (online)',
      icon: Icons.cloud_outlined,
      child: FutureBuilder<BackendVerdict?>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Row(
              children: [
                CircularProgressIndicator(),
                SizedBox(width: 16),
                Expanded(child: Text('Asking the second-opinion service...')),
              ],
            );
          }
          final verdict = snapshot.data;
          if (verdict == null) {
            return Text(
              'The second-opinion service could not be reached. The '
              'on-device result above still stands.',
              style: textTheme.bodyLarge,
            );
          }
          return Text(
            'Online check says: ${verdict.level} '
            '(${(verdict.score * 100).round()} out of 100). '
            '${verdict.headline}',
            style: textTheme.bodyLarge,
          );
        },
      ),
    );
  }
}
