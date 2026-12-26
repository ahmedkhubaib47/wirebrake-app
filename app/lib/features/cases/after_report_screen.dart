import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../core/services/outside.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/private_view.dart';
import 'case_book.dart';
import 'case_widgets.dart';

/// Who was told, what they answered, and what to ask next.
class AfterReportScreen extends ConsumerWidget {
  const AfterReportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final book = ref.watch(caseBookProvider);
    final notifier = ref.read(caseBookProvider.notifier);
    final c = book.current ?? notifier.current;
    final methods = {...c.methods, for (final p in c.payments) ?p.method};
    final next = stillToTell(c.reports, methods);
    // Whoever is waiting for an answer comes before what is finished.
    final reports = [
      ...c.reports.where((r) => !r.finished),
      ...c.reports.where((r) => r.finished),
    ];

    Future<void> tell([ReportTo? to]) async {
      final report = await showDialog<CaseReport>(
        context: context,
        builder: (_) => _ReportDialog(to: to),
      );
      if (report != null) await notifier.putReport(report);
    }

    return PrivateView(
      child: Scaffold(
        appBar: AppBar(title: const Text('After the report')),
        body: ListView(
          cacheExtent: 10000,
          padding: const EdgeInsets.all(20),
          children: [
            const WhatHappenedCard(),
            Text(
              reports.isEmpty
                  ? 'Write down who you told and what they said. It makes the '
                        'next call easier.'
                  : 'A first answer isn’t always the last one.',
              style: textTheme.titleLarge,
            ),
            for (final r in reports)
              _ReportCard(key: ValueKey(r.id), report: r, caseFile: c),
            if (next.isNotEmpty)
              SectionCard(
                title: reports.isEmpty ? 'Who to tell' : 'You could also tell',
                icon: Icons.campaign_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final to in next)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(to.label, style: textTheme.titleMedium),
                            Wrap(
                              children: [
                                TextButton(
                                  onPressed: () => tell(to),
                                  child: const Text('I told them'),
                                ),
                                if (to.site case final site?)
                                  TextButton(
                                    onPressed: () => ref
                                        .read(outsideProvider)
                                        .open(Uri.parse(site)),
                                    child: Text('Open ${Uri.parse(site).host}'),
                                  )
                                else if (to == ReportTo.bank ||
                                    to == ReportTo.provider)
                                  TextButton(
                                    onPressed: () => context.push('/paid'),
                                    child: const Text('How to reach them'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            BigButton(
              label: 'Add someone I told',
              icon: Icons.add,
              filled: reports.isEmpty,
              onPressed: tell,
            ),
            const SizedBox(height: 10),
            BigButton(
              label: 'Facts for a report form',
              icon: Icons.assignment_outlined,
              filled: false,
              onPressed: () => context.push('/report-page'),
            ),
            SectionCard(
              title: 'Watch for a second scam',
              icon: Icons.warning_amber_outlined,
              child: Text(
                'Someone may contact you and offer to get the money back. '
                'They may know what you lost, or say they’re from the '
                'government. Don’t pay them, and don’t share a code.',
                style: textTheme.bodyLarge,
              ),
            ),
            const KeepCaseCard(),
          ],
        ),
      ),
    );
  }
}

class _ReportCard extends ConsumerWidget {
  const _ReportCard({super.key, required this.report, required this.caseFile});

  final CaseReport report;
  final CaseFile caseFile;

  static String _day(DateTime at) => DateFormat('MMM d, y').format(at);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final book = ref.read(caseBookProvider.notifier);
    final r = report;
    final advice = adviseOnReport(
      r,
      who: caseFile.whoPaid,
      shared: caseFile.shared.isNotEmpty,
      toldCfpb: caseFile.reports.any((x) => x.to == ReportTo.cfpb),
    );
    final due = dueReport([r], DateTime.now()) != null;

    Future<void> followUp() async {
      final now = DateTime.now();
      final day = await showDatePicker(
        context: context,
        initialDate: r.followUpOn != null && r.followUpOn!.isAfter(now)
            ? r.followUpOn!
            : now.add(const Duration(days: 7)),
        firstDate: now.add(const Duration(days: 1)),
        lastDate: now.add(const Duration(days: 365)),
      );
      if (day == null || !context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final reminds = await book.putReport(
        r.copyWith(followUpOn: DateTime(day.year, day.month, day.day, 10)),
      );
      final saved = ref.read(caseBookProvider).isSaved;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            !saved
                ? 'Save this case too, or the date will be lost.'
                : reminds == true
                ? 'Your phone will remind you on ${_day(day)}.'
                : 'The date is in your case. Notifications are off, so there '
                      'is no reminder.',
          ),
        ),
      );
    }

    Future<void> heard() async {
      final update = await showDialog<ReportUpdate>(
        context: context,
        builder: (_) => const _AnswerDialog(),
      );
      if (update != null) await book.putReport(r.heard(update));
    }

    Future<void> edit() async {
      final next = await showDialog<CaseReport>(
        context: context,
        builder: (_) => _ReportDialog(report: r),
      );
      if (next != null) await book.putReport(next);
    }

    return SectionCard(
      title: r.whoText,
      icon: r.finished ? Icons.check : Icons.schedule_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            [
              if (r.name.isNotEmpty) r.to.label,
              'Told ${_day(r.at)}',
              if (r.reference.isNotEmpty) 'Reference ${r.reference}',
            ].join('\n'),
            style: textTheme.bodyLarge,
          ),
          for (final u in r.updates) ...[
            const SizedBox(height: 8),
            Text(
              '${_day(u.at)}: ${u.answer.label}'
              '${u.note.isEmpty ? '' : '\n${u.note}'}',
              style: textTheme.bodyLarge,
            ),
          ],
          if (r.followUpOn case final day?) ...[
            const SizedBox(height: 8),
            Text(
              due ? 'Follow up now' : 'Follow up on ${_day(day)}',
              style: textTheme.titleMedium,
            ),
          ],
          const Divider(height: 28),
          Text(advice.headline, style: textTheme.titleLarge),
          if (advice.ask.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final line in advice.ask)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('“$line”', style: textTheme.titleMedium),
              ),
            TextButton.icon(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                await ref.read(outsideProvider).copy(advice.ask.join('\n'));
                messenger.showSnackBar(
                  const SnackBar(content: Text('Copied.')),
                );
              },
              icon: const Icon(Icons.copy_outlined),
              label: const Text('Copy these questions'),
            ),
          ],
          if (advice.note case final note?)
            Text(note, style: textTheme.bodyLarge),
          if (advice.source case final source?)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Source: ${source.name}, read ${source.read}',
                style: textTheme.bodyMedium,
              ),
            ),
          if (advice.thenTell == ReportTo.cfpb) ...[
            const SizedBox(height: 16),
            Text(
              'If they still say no: the CFPB',
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(cfpbNote, style: textTheme.bodyLarge),
            const SizedBox(height: 8),
            BigButton(
              label: 'Open consumerfinance.gov',
              icon: Icons.open_in_new,
              filled: false,
              onPressed: () => ref
                  .read(outsideProvider)
                  .open(Uri.parse(ReportTo.cfpb.site!)),
            ),
          ],
          const SizedBox(height: 14),
          BigButton(
            label: 'They answered',
            icon: Icons.mark_chat_read_outlined,
            onPressed: heard,
          ),
          if (!r.finished) ...[
            const SizedBox(height: 10),
            BigButton(
              label: r.followUpOn == null
                  ? 'Choose a day to follow up'
                  : 'Change the day',
              icon: Icons.event_outlined,
              filled: false,
              onPressed: followUp,
            ),
          ],
          Wrap(
            children: [
              TextButton(onPressed: edit, child: const Text('Change')),
              TextButton(
                onPressed: () async {
                  await book.removeReport(r.id);
                  if (context.mounted) showUndo(context, ref, 'Removed.');
                },
                child: const Text('Remove'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Who was told, when, and their reference number.
class _ReportDialog extends StatefulWidget {
  const _ReportDialog({this.report, this.to});

  final CaseReport? report;
  final ReportTo? to;

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  late final String _id = widget.report?.id ?? newId();
  late ReportTo _to = widget.report?.to ?? widget.to ?? ReportTo.bank;
  late DateTime _at = widget.report?.at ?? DateTime.now();
  late final _name = TextEditingController(text: widget.report?.name);
  late final _reference = TextEditingController(text: widget.report?.reference);

  @override
  void dispose() {
    _name.dispose();
    _reference.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final old = widget.report;
    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.all(16),
      title: Text(old == null ? 'Who did you tell?' : 'Change this'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<ReportTo>(
            initialValue: _to,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Who'),
            items: [
              for (final to in ReportTo.values)
                DropdownMenuItem(
                  value: to,
                  child: Text(to.label, overflow: TextOverflow.ellipsis),
                ),
            ],
            // What they answered belongs to who they are.
            onChanged: old == null ? (v) => _to = v ?? _to : null,
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _name,
            maxLength: 60,
            decoration: const InputDecoration(
              labelText: 'Name of bank or person',
              helperText: 'Optional',
              counterText: '',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _reference,
            maxLength: 60,
            decoration: const InputDecoration(
              labelText: 'Reference number',
              helperText: 'Optional',
              counterText: '',
            ),
          ),
          TextButton.icon(
            onPressed: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: _at,
                firstDate: DateTime(now.year - 5),
                lastDate: now,
              );
              if (picked != null && mounted) setState(() => _at = picked);
            },
            icon: const Icon(Icons.event_outlined),
            label: Text('Told on ${DateFormat('MMM d, y').format(_at)}'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            (old ?? CaseReport(id: _id, to: _to, at: _at)).copyWith(
              at: _at,
              name: _name.text.trim(),
              reference: _reference.text.trim(),
            ),
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _AnswerDialog extends StatefulWidget {
  const _AnswerDialog();

  @override
  State<_AnswerDialog> createState() => _AnswerDialogState();
}

class _AnswerDialogState extends State<_AnswerDialog> {
  final String _id = newId();
  final _note = TextEditingController();
  ReportAnswer? _answer;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    insetPadding: const EdgeInsets.all(16),
    title: const Text('What did they say?'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final a in ReportAnswer.values)
              PickChip(
                label: Text(a.label),
                selected: _answer == a,
                onSelected: (on) => setState(() => _answer = on ? a : null),
              ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _note,
          minLines: 2,
          maxLines: 6,
          maxLength: 500,
          decoration: const InputDecoration(
            labelText: 'What they told you',
            helperText: 'Optional. Add who you spoke with.',
            helperMaxLines: 3,
            counterText: '',
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _answer == null
            ? null
            : () => Navigator.pop(
                context,
                ReportUpdate(
                  id: _id,
                  at: DateTime.now(),
                  answer: _answer!,
                  note: _note.text.trim(),
                ),
              ),
        child: const Text('Save'),
      ),
    ],
  );
}
