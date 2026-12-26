import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/providers.dart';
import '../../core/services/counters.dart';
import '../../core/services/engine_service.dart';
import '../../core/services/explain_service.dart';
import '../../core/services/speech_service.dart';
import '../../core/storage/storage.dart';
import '../../core/widgets/common.dart';
import '../brake/brake_screen.dart';
import '../help/ask_family_screen.dart';
import '../help/my_bank_screen.dart';
import 'unchecked_screen.dart';

/// Verdict presentation: word + icon + color, never color alone.
///
/// The can't-tell state (middle-band calibrated score, no quoted
/// evidence) is deliberately distinct from "Suspicious": a help icon
/// and a muted grey-blue instead of the amber warning triangle,
/// because the honest message is "we don't know", not "warning signs
/// found". The level underneath stays suspicious, the risk meter
/// still shows the middle segment, and the brake button below stays
/// available — uncertainty is exactly when the brake matters.
Color _verdictColor(AnalysisResult result) =>
    result.cantTell ? WireBrakeColors.textSecondary : riskColor(result.level);

Color _verdictBackground(AnalysisResult result) => result.cantTell
    ? WireBrakeColors.surfaceHigh
    : riskBackground(result.level);

IconData _verdictIcon(AnalysisResult result) =>
    result.cantTell ? Icons.help_outline : riskIcon(result.level);

String _verdictLabel(AnalysisResult result) =>
    _unsure(result) ? 'I can’t tell' : riskLabel(result.level);

/// Nothing found, or nothing that settles it. Both mean the same to the
/// user: this result must not reassure anyone (v6).
bool _unsure(AnalysisResult result) =>
    result.cantTell || result.level == RiskLevel.low;

/// Ephemeral route data. The previous message is available only in this flow.
class MessageDraft {
  const MessageDraft({this.text = '', this.shared = false, this.previous});
  final String text;
  final bool shared;
  final VerdictArgs? previous;
}

/// Arguments for the verdict screen. [checkedText] is held in memory only
/// (for the optional backend second opinion) and never stored.
class VerdictArgs {
  const VerdictArgs({
    required this.result,
    required this.checkedText,
    required this.sourceLabel,
    this.perMessageNotes = const [],
    this.earlierConcern = false,
    this.chatSigns = const [],
  });

  /// Signs across a whole chat, in order (conversation check only).
  final List<ChatSignHit> chatSigns;
  final AnalysisResult result;
  final String checkedText;
  final String sourceLabel;
  final List<String> perMessageNotes;
  final bool earlierConcern;
  bool get needsReview => earlierConcern || result.level != RiskLevel.low;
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
class VerdictView extends ConsumerStatefulWidget {
  const VerdictView({super.key, required this.args});

  final VerdictArgs args;

  @override
  ConsumerState<VerdictView> createState() => _VerdictViewState();
}

class _VerdictViewState extends ConsumerState<VerdictView> {
  bool _verdictCounted = false;

  VerdictArgs get args => widget.args;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_verdictCounted || !mounted) return;
      _verdictCounted = true;
      final result = args.result;
      unawaited(
        ref
            .read(counterServiceProvider)
            .record(
              ref.read(settingsProvider),
              CounterEvent(
                eventType: CounterEvents.verdictShown,
                scamType: result.typologies.firstOrNull?.id,
                amountUsd: result.extraction?.amountUsd,
                rail: result.extraction?.rail?.name,
              ),
            ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final result = args.result;
    final textTheme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);

    return ListView(
      cacheExtent: 10000,
      padding: const EdgeInsets.all(20),
      children: [
        if (args.earlierConcern) ...[
          SectionCard(
            title: 'Keep the earlier warning in mind',
            icon: Icons.pause_circle_outline,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'This score covers only the latest message. Pause before paying. Call a number you already trusted before this request. WireBrake has not held any payment.',
                ),
                const SizedBox(height: 12),
                BigButton(
                  label: 'Get private help',
                  icon: Icons.support_agent,
                  onPressed: () => context.push('/teller'),
                ),
              ],
            ),
          ),
        ],
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: _verdictBackground(result),
            borderRadius: BorderRadius.circular(WbRadius.lg),
            border: Border.all(color: _verdictColor(result), width: 2),
          ),
          child: Column(
            children: [
              Icon(
                _verdictIcon(result),
                color: _verdictColor(result),
                size: 56,
              ),
              const SizedBox(height: 12),
              Text(
                _verdictLabel(result),
                style: textTheme.displaySmall?.copyWith(
                  color: _verdictColor(result),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _unsure(result)
                    ? 'I found no known warning signs. That doesn’t make '
                          'it safe.'
                    : result.headline,
                style: textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
              // A low number reads as "safe", so none is shown.
              if (!_unsure(result)) ...[
                const SizedBox(height: 18),
                RiskMeter(level: result.level),
                const SizedBox(height: 14),
                Text(
                  'Risk score: ${(result.score * 100).round()} out of 100',
                  style: textTheme.titleMedium,
                ),
              ],
            ],
          ),
        ),
        if (_unsure(result))
          const DoubtCard()
        else ...[
          SectionCard(
            title: 'What to do next',
            icon: Icons.flag_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StepList(result.nextStep),
                if (result.level == RiskLevel.danger) ...[
                  const SizedBox(height: 12),
                  const CallMyBank(),
                ],
              ],
            ),
          ),
          if (result.level != RiskLevel.danger) const CheckAnotherWay(),
        ],
        if (args.chatSigns.isNotEmpty)
          SectionCard(
            title: 'How this chat went',
            icon: Icons.timeline_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, sign) in args.chatSigns.indexed) ...[
                  if (i > 0) const SizedBox(height: 12),
                  Text(sign.sign.label, style: textTheme.titleMedium),
                  const SizedBox(height: 6),
                  EvidenceQuote(text: sign.quote),
                ],
                const SizedBox(height: 12),
                Text(
                  'Each of these can be innocent. Several together are how '
                  'slow scams work.',
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        if (looksSpanish(args.checkedText))
          SectionCard(
            title: 'En español',
            icon: Icons.translate_outlined,
            child: Text(
              spanishVerdict(result.level),
              style: textTheme.bodyLarge,
            ),
          ),
        _ExplainSection(args: args),
        if (args.sourceLabel == 'Message check') ...[
          SectionCard(
            title: 'Did someone tell you what to say?',
            icon: Icons.record_voice_over_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'If someone asked you to hide the reason for paying, end the call when safe. Use the number on your bank card, even if they say the payment was verified.',
                ),
                const SizedBox(height: 12),
                BigButton(
                  label: 'Ask for a second look',
                  icon: Icons.people_outline,
                  onPressed: () => context.push('/second-look'),
                ),
                const SizedBox(height: 10),
                BigButton(
                  label: 'Check a follow-up',
                  icon: Icons.forum_outlined,
                  filled: false,
                  onPressed: () => context.push(
                    '/checker',
                    extra: MessageDraft(previous: args),
                  ),
                ),
                const SizedBox(height: 10),
                BigButton(
                  label: 'Compare payment requests',
                  icon: Icons.compare_arrows,
                  filled: false,
                  onPressed: () =>
                      context.push('/compare', extra: (args.checkedText, '')),
                ),
              ],
            ),
          ),
        ],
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
              // A warning can come from the wording model alone, with no
              // single quotable phrase. Saying "no warning signs" under a
              // red verdict would contradict the headline.
              result.level == RiskLevel.low || result.cantTell
                  ? 'No common warning signs were found. That does not '
                        'prove this is safe. Scammers change their words '
                        'often.'
                  : 'No single phrase stood out, but the overall wording '
                        'closely matches scam messages WireBrake has '
                        'learned from. Treat it with the same care.',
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
          label: 'Ask someone I trust',
          icon: Icons.people_outline,
          onPressed: () => context.push(
            '/ask-family',
            extra: AskFamilyArgs(
              amount: result.extraction?.amountUsd,
              level: result.level.name,
            ),
          ),
        ),
        const SizedBox(height: 12),
        BigButton(
          label: 'Before I pay',
          icon: Icons.pan_tool_outlined,
          filled: false,
          onPressed: () => context.push(
            '/brake',
            extra: BrakeArgs(
              result: result,
              earlierConcern: args.earlierConcern,
            ),
          ),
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
          EvidenceQuote(text: hit.evidence),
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
          if (verdict.level == RiskLevel.low.name) {
            return Text(
              'The online check found nothing either. That doesn’t make it '
              'safe.',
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

/// "Explain this to me": plain-English sentences per warning sign,
/// with read-aloud. The explanation can never change the verdict; see
/// explain_service.dart for the validation design.
class _ExplainSection extends ConsumerStatefulWidget {
  const _ExplainSection({required this.args});

  final VerdictArgs args;

  @override
  ConsumerState<_ExplainSection> createState() => _ExplainSectionState();
}

class _ExplainSectionState extends ConsumerState<_ExplainSection> {
  Explanation? _explanation;
  bool _loading = false;
  bool _speaking = false;
  String? _speechNote;
  SpeechService? _speech;

  @override
  void initState() {
    super.initState();
    // Captured here: ref must not be used in dispose().
    _speech = ref.read(speechServiceProvider);
  }

  Future<void> _explain() async {
    setState(() => _loading = true);
    final input = ExplainInput.fromResult(
      widget.args.result,
      widget.args.checkedText,
    );
    final explanation = await ref.read(explainServiceProvider).explain(input);
    if (!mounted) return;
    setState(() {
      _explanation = explanation;
      _loading = false;
    });
  }

  Future<void> _toggleSpeech() async {
    final speech = ref.read(speechServiceProvider);
    if (_speaking) {
      await speech.stop();
      if (mounted) setState(() => _speaking = false);
      return;
    }
    final started = await speech.speak(_explanation!.spokenText);
    if (!mounted) return;
    setState(() {
      _speaking = started;
      _speechNote = started
          ? null
          : 'Reading aloud is not available on this phone. '
                'The explanation is written above.';
    });
  }

  @override
  void dispose() {
    unawaited(_speech?.stop() ?? Future<void>.value());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final explanation = _explanation;
    return SectionCard(
      title: 'Explain this to me',
      icon: Icons.lightbulb_outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (explanation == null)
            BigButton(
              label: _loading ? 'Explaining...' : 'Explain this to me',
              icon: Icons.lightbulb_outline,
              filled: false,
              onPressed: _loading ? null : _explain,
            )
          else ...[
            for (final sign in explanation.signs) ...[
              Text(sign.sentence, style: textTheme.bodyLarge),
              if (sign.quote.isNotEmpty) ...[
                const SizedBox(height: 6),
                EvidenceQuote(text: sign.displayQuote),
              ],
              const SizedBox(height: 12),
            ],
            if (explanation.signs.isEmpty)
              Text(
                'No common warning signs were found in this message. '
                'That does not prove it is safe.',
                style: textTheme.bodyLarge,
              ),
            const SizedBox(height: 4),
            Text('What to do:', style: textTheme.titleMedium),
            for (final id in explanation.nextStepIds)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text(
                  '• ${nextStepText(id)}',
                  style: textTheme.bodyLarge,
                ),
              ),
            const SizedBox(height: 12),
            Semantics(
              button: true,
              label: _speaking
                  ? 'Stop reading aloud'
                  : 'Read this explanation aloud',
              child: BigButton(
                label: _speaking ? 'Stop reading' : 'Read this aloud',
                icon: _speaking ? Icons.stop : Icons.volume_up_outlined,
                filled: false,
                onPressed: _toggleSpeech,
              ),
            ),
            if (_speechNote != null) ...[
              const SizedBox(height: 8),
              Text(_speechNote!, style: textTheme.bodyMedium),
            ],
            const SizedBox(height: 8),
            Text(
              explanation.fromOnDeviceModel
                  ? 'Explained on your phone. The verdict above comes '
                        'from WireBrake checks, not from the explanation.'
                  : 'Plain-English explanation, written by WireBrake. '
                        'The verdict above does not change.',
              style: textTheme.bodyMedium,
            ),
          ],
        ],
      ),
    );
  }
}
