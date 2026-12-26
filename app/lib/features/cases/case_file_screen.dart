import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../core/widgets/common.dart';
import '../../core/widgets/private_view.dart';
import '../guide/guide_screen.dart';
import 'case_book.dart';
import 'case_widgets.dart';
import 'entry_dialog.dart';

/// Everything about one situation, starting with what to do next.
class CaseFileScreen extends ConsumerStatefulWidget {
  const CaseFileScreen({super.key});

  @override
  ConsumerState<CaseFileScreen> createState() => _CaseFileScreenState();
}

class _CaseFileScreenState extends ConsumerState<CaseFileScreen> {
  final _title = TextEditingController();
  final _notes = TextEditingController();
  final _next = TextEditingController();

  CaseBook get _book => ref.read(caseBookProvider.notifier);

  @override
  void initState() {
    super.initState();
    final c = _book.current;
    _title.text = c.title;
    _notes.text = c.notes;
    _next.text = c.followUp;
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _edit(EntryKind kind, [CaseEntry? entry]) async {
    final c = _book.current;
    final result = await showDialog<CaseEntry>(
      context: context,
      builder: (_) => EntryDialog(caseFile: c, kind: kind, entry: entry),
    );
    if (result == null || !mounted) return;
    await _book.change((c) => c.put(result));
  }

  Future<void> _delete(CaseEntry e) async {
    await _book.change((c) => c.remove(e.id));
    if (mounted) showUndo(context, ref, 'Removed.');
  }

  Future<void> _paid(CaseEntry request) async {
    await _book.change((c) => c.payRequest(request.id, at: DateTime.now()));
    if (mounted) showUndo(context, ref, 'Moved to payments.');
  }

  Future<void> _returned(CaseEntry payment) async {
    final minor = await showDialog<int>(
      context: context,
      builder: (_) => ReturnDialog(payment: payment),
    );
    if (minor == null || !mounted) return;
    await _book.change(
      (c) => c.addReturn(
        payment.id,
        MoneyReturn(id: newId(), minor: minor, at: DateTime.now()),
      ),
    );
    if (mounted) showUndo(context, ref, 'Added.');
  }

  /// A new person is added to this case only if the user says they belong
  /// together. Names and numbers are never matched for them.
  Future<void> _addPerson() async {
    final name = TextEditingController();
    final same = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text('Someone new got money, or asked for it'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: name,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'A name you’ll recognize',
                counterText: '',
              ),
            ),
            const SizedBox(height: 14),
            const Text('Did the same person send you to them?'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('No, or not sure'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Yes, add here'),
          ),
        ],
      ),
    );
    final text = name.text.trim();
    WidgetsBinding.instance.addPostFrameCallback((_) => name.dispose());
    if (same == null || !mounted) return;
    if (!same) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Kept apart. Use a separate case for them.'),
          action: SnackBarAction(
            label: 'New case',
            onPressed: () {
              _book.startNew();
              if (mounted) context.pushReplacement('/case-file');
            },
          ),
        ),
      );
      return;
    }
    await _book.change(
      (c) => c.addRecipient(
        CaseRecipient(id: newId(), name: text.isEmpty ? 'Someone' : text),
      ),
    );
  }

  /// What forms ask about the other side: how they reached the user.
  Future<void> _details(CaseRecipient r) async {
    final text = TextEditingController(text: r.details);
    final value = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(r.name),
        content: TextField(
          controller: text,
          maxLength: 300,
          minLines: 2,
          maxLines: 6,
          decoration: const InputDecoration(
            labelText: 'How they reached you',
            helperText: 'Their phone, email, website or account. Not yours.',
            helperMaxLines: 3,
            counterText: '',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, text.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => text.dispose());
    if (value == null || !mounted) return;
    await _book.change((c) => c.putRecipient(r.withDetails(value)));
  }

  Future<void> _deleteCase() async {
    final saved = ref.read(caseBookProvider).isSaved;
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(saved ? 'Delete this case?' : 'Leave without saving?'),
        content: Text(
          saved
              ? 'It is removed from this phone, with its messages and any '
                    'reminder. Copies you shared or printed stay where they '
                    'are.'
              : 'Nothing you entered will be kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(saved ? 'Delete' : 'Leave'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    if (saved) {
      await _book.delete(_book.current.id);
    } else {
      _book.forget();
    }
    if (mounted) context.go('/');
  }

  void _openNext(OpenStep step) => switch (step) {
    OpenStep.secureAccounts ||
    OpenStep.contactProvider => context.push('/paid'),
    OpenStep.tryAnotherRoute => context.push('/contact'),
    OpenStep.sayWhatYouLearned => context.push('/wait'),
    OpenStep.checkRequest => context.push('/more-money'),
    OpenStep.followReport => context.push('/after-report'),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final book = ref.watch(caseBookProvider);
    final c = book.current ?? _book.current;
    final next = nextOpenAction(c, DateTime.now());
    final requests = c.entries.where((e) => e.kind == EntryKind.request);
    return PrivateView(
      child: Scaffold(
        appBar: AppBar(title: const Text('My case')),
        body: ListView(
          cacheExtent: 10000,
          padding: const EdgeInsets.all(20),
          children: [
            const WhatHappenedCard(),
            // Not when the advice below already starts with the same step.
            if (next.action != OpenStep.none &&
                next.action != OpenStep.sayWhatHappened &&
                !(next.action == OpenStep.contactProvider &&
                    adviseOnCase(c).first.action == NextAction.helpWithEarlier))
              SectionCard(
                title: 'Next step',
                icon: Icons.flag_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(next.text, style: textTheme.titleLarge),
                    const SizedBox(height: 12),
                    if (next.action == OpenStep.followUp)
                      BigButton(
                        label: 'Mark as done',
                        icon: Icons.check,
                        onPressed: () =>
                            _book.change((c) => c.copyWith(followUpDone: true)),
                      )
                    else
                      BigButton(
                        label: 'Do this now',
                        icon: Icons.arrow_forward,
                        onPressed: () => _openNext(next.action),
                      ),
                  ],
                ),
              ),
            AdviceView(caseFile: c),
            const SizedBox(height: 12),
            _money(c, textTheme),
            SectionCard(
              title: 'Asked for, not paid',
              icon: Icons.request_page_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (c.openRequests.isEmpty)
                    Text('Nothing right now.', style: textTheme.bodyLarge),
                  for (final e in requests)
                    if (e.paidAs == null)
                      _EntryRow(
                        entry: e,
                        caseFile: c,
                        actions: [
                          ('I paid this', () => _paid(e)),
                          ('Change', () => _edit(EntryKind.request, e)),
                          ('Remove', () => _delete(e)),
                        ],
                      ),
                  TextButton.icon(
                    onPressed: () => _edit(EntryKind.request),
                    icon: const Icon(Icons.add),
                    label: const Text('Add a new request'),
                  ),
                ],
              ),
            ),
            SectionCard(
              title: 'Who got the money',
              icon: Icons.people_outline,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, r) in c.recipients.indexed) ...[
                    Text('${i + 1}. ${r.name}', style: textTheme.titleMedium),
                    if (r.details.isNotEmpty)
                      Text(r.details, style: textTheme.bodyLarge),
                    Wrap(
                      children: [
                        TextButton(
                          onPressed: () => _details(r),
                          child: Text(
                            r.details.isEmpty
                                ? 'Add how they reached you'
                                : 'Change details',
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            await _book.change((c) => c.unlinkRecipient(r.id));
                            if (context.mounted) {
                              showUndo(context, ref, 'Taken off this case.');
                            }
                          },
                          child: const Text('Remove'),
                        ),
                      ],
                    ),
                  ],
                  TextButton.icon(
                    onPressed: _addPerson,
                    icon: const Icon(Icons.person_add_outlined),
                    label: const Text('Add a person or company'),
                  ),
                ],
              ),
            ),
            SectionCard(
              title: 'Notes and next step',
              icon: Icons.edit_note,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _next,
                    maxLength: 120,
                    style: textTheme.bodyLarge,
                    decoration: const InputDecoration(
                      labelText: 'Next step, like “Call back Monday”',
                      counterText: '',
                    ),
                    onChanged: (v) => _book.change(
                      (c) =>
                          c.copyWith(followUp: v.trim(), followUpDone: false),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _notes,
                    minLines: 3,
                    maxLines: 10,
                    maxLength: 4000,
                    style: textTheme.bodyLarge,
                    decoration: const InputDecoration(
                      labelText: 'Notes',
                      helperText:
                          'Never write a PIN, password, code or full card '
                          'number here.',
                      helperMaxLines: 4,
                      alignLabelWithHint: true,
                      counterText: '',
                    ),
                    onChanged: (v) => _book.change((c) => c.copyWith(notes: v)),
                  ),
                ],
              ),
            ),
            if (c.contacts.isNotEmpty) _contacts(c, textTheme),
            const SizedBox(height: 10),
            BigButton(
              label: c.reports.isEmpty
                  ? 'After the report'
                  : 'After the report (${c.reports.length})',
              icon: Icons.fact_check_outlined,
              filled: false,
              onPressed: () => context.push('/after-report'),
            ),
            const SizedBox(height: 10),
            BigButton(
              label: 'Facts for a report form',
              icon: Icons.assignment_outlined,
              filled: false,
              onPressed: () => context.push('/report-page'),
            ),
            const SizedBox(height: 10),
            BigButton(
              label: c.messages.isEmpty
                  ? 'Add messages to this case'
                  : 'Messages in this case (${c.messages.length})',
              icon: Icons.forum_outlined,
              filled: false,
              onPressed: () => context.push('/case'),
            ),
            const SizedBox(height: 10),
            BigButton(
              label: 'Make a summary to share',
              icon: Icons.description_outlined,
              filled: false,
              onPressed: () => context.push('/summary'),
            ),
            const GuideLink(),
            const KeepCaseCard(),
            if (book.isSaved)
              TextField(
                controller: _title,
                maxLength: 60,
                style: textTheme.bodyLarge,
                decoration: const InputDecoration(
                  labelText: 'Name for this case (optional)',
                  counterText: '',
                ),
                onChanged: (v) =>
                    _book.change((c) => c.copyWith(title: v.trim())),
              ),
            TextButton.icon(
              onPressed: _deleteCase,
              icon: const Icon(Icons.delete_outline),
              label: Text(
                book.isSaved ? 'Delete this case' : 'Leave without saving',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _money(CaseFile c, TextTheme textTheme) {
    final totals = c.totals;
    return SectionCard(
      title: 'Money I’ve sent',
      icon: Icons.payments_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'These are the amounts you entered.',
            style: textTheme.bodyLarge,
          ),
          for (final t in totals)
            if (t.sent > 0) ...[
              const SizedBox(height: 10),
              for (final (label, minor) in [
                ('Sent', t.sent),
                if (t.returned > 0) ('Came back', t.returned),
                if (t.returned > 0) ('Still missing', t.outstanding),
                if (t.disputed > 0) ('In dispute', t.disputed),
              ])
                _Line(label, formatMoney(minor, t.currency)),
            ],
          const SizedBox(height: 10),
          for (final p in c.payments)
            _EntryRow(
              entry: p,
              caseFile: c,
              actions: [
                if (p.minor != null && p.returnedMinor < p.minor!)
                  ('Money came back', () => _returned(p)),
                (
                  p.disputed ? 'Not in dispute' : 'I disputed this',
                  () => _book.change(
                    (c) => c.put(p.copyWith(disputed: !p.disputed)),
                  ),
                ),
                ('Change', () => _edit(EntryKind.payment, p)),
                ('Remove', () => _delete(p)),
              ],
            ),
          for (final t in totals)
            if (c.payments.any(
              (p) => p.previousTotal && p.currency == t.currency,
            ))
              TextButton.icon(
                onPressed: () async {
                  await _book.change((c) => c.itemizePreviousTotal(t.currency));
                  if (mounted) {
                    showUndo(context, ref, 'Only listed payments count now.');
                  }
                },
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Replace the total with my list'),
              ),
          TextButton.icon(
            onPressed: () => _edit(EntryKind.payment),
            icon: const Icon(Icons.add),
            label: const Text('Add a payment'),
          ),
        ],
      ),
    );
  }

  Widget _contacts(CaseFile c, TextTheme textTheme) => SectionCard(
    title: 'Who you’ve contacted',
    icon: Icons.history,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final a in c.contacts.reversed.take(10))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              '${DateFormat('MMM d, h:mm a').format(a.at)}: '
              '${switch (a.kind) {
                ContactKind.bank => 'Bank',
                ContactKind.provider => 'Payment company',
                ContactKind.trustedPerson => 'Someone you trust',
                ContactKind.knownContact => 'A number you had',
              }}. ${a.outcome.label}',
              style: textTheme.bodyLarge,
            ),
          ),
      ],
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleMedium;
    return MergeSemantics(
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 16,
        children: [
          Text(label, style: style),
          Text(value, style: style),
        ],
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({
    required this.entry,
    required this.caseFile,
    required this.actions,
  });

  final CaseEntry entry;
  final CaseFile caseFile;
  final List<(String, VoidCallback)> actions;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final e = entry;
    final index = caseFile.recipients.indexWhere((r) => r.id == e.recipientId);
    final details = [
      if (e.previousTotal) 'Total before this list',
      if (e.inPreviousTotal) 'Part of the earlier total',
      if (e.at case final at?) DateFormat('MMM d, y').format(at),
      ?e.method?.label,
      if (e.reference.isNotEmpty) 'number ${e.reference}',
      if (index >= 0) 'to ${index + 1}. ${caseFile.recipients[index].name}',
      if (e.returnedMinor > 0)
        '${formatMoney(e.returnedMinor, e.currency)} came back',
      if (e.disputed) 'in dispute',
    ].join(', ');
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: WireBrakeColors.surfaceHigh,
        borderRadius: BorderRadius.circular(WbRadius.sm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            e.minor == null
                ? 'Amount not entered'
                : '${e.approximate ? 'About ' : ''}'
                      '${formatMoney(e.minor!, e.currency)}',
            style: textTheme.titleMedium,
          ),
          if (details.isNotEmpty) Text(details, style: textTheme.bodyLarge),
          Wrap(
            children: [
              for (final (label, act) in actions)
                TextButton(onPressed: act, child: Text(label)),
            ],
          ),
        ],
      ),
    );
  }
}
