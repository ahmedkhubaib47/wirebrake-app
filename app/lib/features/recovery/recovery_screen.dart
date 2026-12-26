import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart'
    show RecoveryMethod, formatMoney;

import '../../app/providers.dart';
import '../../core/services/counters.dart';
import '../../core/services/family_link.dart';
import '../../core/services/outside.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/private_view.dart';
import '../brake/brake_screen.dart';
import '../cases/case_book.dart';
import '../cases/case_widgets.dart';
import '../family_live/family_status.dart';
import '../family_live/family_store.dart';
import '../help/ask_family_screen.dart';
import '../help/my_bank_screen.dart';
import 'first_call.dart';
import 'incident_report.dart';
import 'recovery_steps.dart';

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
        'Contact whoever moved the money as soon as you can. You are not '
        'in trouble for reporting.',
    steps: [
      'Call your bank or card company right now, on the number on your card. Ask whether the payment can be stopped or reversed.',
      'If it was a wire, ask the bank whether the wire can be reversed. If you used a wire company, call that company.',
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
        'Tell the company the card was used in a scam, and ask for your '
        'money back.',
    steps: [
      'Call the gift card company (number on the back of the card). Say the card was used in a scam and ask for a refund.',
      'Keep the cards and receipts; the numbers on them are evidence.',
      'Report it at reportfraud.ftc.gov and tell the store where you bought the cards.',
    ],
  ),
];

/// Shown on every recovery screen: the second-scam warning.
class RecoveryScamBanner extends StatelessWidget {
  const RecoveryScamBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      label:
          'Warning: beware recovery scams. Nobody legitimate charges '
          'a fee to get your money back.',
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: WireBrakeColors.amberLight,
          borderRadius: BorderRadius.circular(WbRadius.lg),
          border: Border.all(color: WireBrakeColors.amber, width: 1.6),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: WireBrakeColors.amber,
              size: 30,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Beware the second scam: people may contact you '
                'offering to recover your money for a fee. That is '
                'another scam. Real help (your bank, the FTC, the '
                'Elder Fraud Hotline) never charges a recovery fee.',
                style: textTheme.bodyLarge,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The Golden Hour recovery plan: what to do in the first hours after
/// money was sent. Entry asks how they paid and when, then shows
/// ordered, sourced steps for that rail. (Route name stays /recovery.)
class RecoveryScreen extends ConsumerStatefulWidget {
  const RecoveryScreen({super.key});

  @override
  ConsumerState<RecoveryScreen> createState() => _RecoveryScreenState();
}

class _RecoveryScreenState extends ConsumerState<RecoveryScreen> {
  PaymentType? _rail;
  DateTime? _paidAt;
  bool _started = false;
  RecoveryStepsData? _stepsData;
  final Set<String> _doneStepIds = {};
  Timer? _ticker;
  DateTime _now = DateTime.now();

  final _amountController = TextEditingController();
  final _payeeController = TextEditingController();
  final _transactionIdsController = TextEditingController();
  final _callRefsController = TextEditingController();
  final _timelineController = TextEditingController();
  bool _pdfBusy = false;
  String? _pdfNote;

  @override
  void initState() {
    super.initState();
    _restore();
    loadRecoverySteps()
        .then((data) {
          if (mounted) setState(() => _stepsData = data);
        })
        .catchError((_) {
          // Playbooks below still work without the asset.
        });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _amountController.dispose();
    _payeeController.dispose();
    _transactionIdsController.dispose();
    _callRefsController.dispose();
    _timelineController.dispose();
    super.dispose();
  }

  // When nothing opens, the link stays on screen to type by hand.
  Future<void> _open(String url) =>
      ref.read(outsideProvider).open(Uri.parse(url));

  CaseBook get _book => ref.read(caseBookProvider.notifier);

  /// Everything already entered in the open case is used here, so nothing
  /// is asked twice. Saving the case keeps the place.
  void _restore() {
    final c = _book.current;
    _rail = c.methods.map(_railFor).whereType<PaymentType>().firstOrNull;
    _paidAt = c.paidAt;
    _doneStepIds.addAll(c.doneSteps);
    final sent = [
      for (final t in c.totals)
        if (t.sent > 0) formatMoney(t.sent, t.currency),
    ];
    // More than one payment is a total, and each currency stays apart.
    _amountController.text = sent.join(' and ').replaceFirst(r'$', '');
    _payeeController.text = c.recipients.map((r) => r.name).join(', ');
    _started = _rail != null && c.doneSteps.contains(planStarted);
    if (_started) _startTicker();
  }

  static PaymentType? _railFor(RecoveryMethod m) => switch (m) {
    RecoveryMethod.moneyTransfer => PaymentType.wire,
    RecoveryMethod.zelle => PaymentType.p2p,
    RecoveryMethod.debitCard => PaymentType.creditCard,
    RecoveryMethod.shippedCash => PaymentType.overnightMail,
    _ =>
      PaymentType.values.where((t) => methodForRail(t.name) == m).firstOrNull,
  };

  void _save() {
    if (!_started) return;
    final rail = _rail;
    unawaited(
      _book.change(
        (c) => c.copyWith(
          methods: rail == null || c.methods.any((m) => _railFor(m) == rail)
              ? c.methods
              : {...c.methods, ?methodForRail(rail.name)},
          paidAt: _paidAt,
          doneSteps: {planStarted, ..._doneStepIds},
        ),
      ),
    );
  }

  void _startOver() {
    _ticker?.cancel();
    final planSteps = {
      planStarted,
      if (_stepsData case final data?)
        for (final steps in data.byRail.values)
          for (final step in steps) step.id,
    };
    unawaited(
      _book.change(
        (c) => c.copyWith(doneSteps: c.doneSteps.difference(planSteps)),
      ),
    );
    setState(() {
      _started = false;
      _rail = null;
      _paidAt = null;
      _doneStepIds.clear();
    });
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  Future<void> _copy(String text, String said) async {
    await ref.read(outsideProvider).copy(text);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(said)));
  }

  void _startRecovery() {
    setState(() {
      _started = true;
      _now = DateTime.now();
    });
    _startTicker();
    _save();
    unawaited(
      ref
          .read(familyLiveProvider.notifier)
          .autoAlert(FamilyKinds.paid, rail: _rail?.name),
    );
    unawaited(
      ref
          .read(counterServiceProvider)
          .record(
            ref.read(settingsProvider),
            CounterEvent(
              eventType: CounterEvents.recoveryStarted,
              rail: _rail?.name,
            ),
          ),
    );
  }

  void _setPaidAt(DateTime at) {
    setState(() => _paidAt = at);
    _save();
  }

  Future<void> _pickWhen() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _paidAt ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_paidAt ?? now),
    );
    if (!mounted) return;
    _setPaidAt(
      DateTime(
        date.year,
        date.month,
        date.day,
        time?.hour ?? 12,
        time?.minute ?? 0,
      ),
    );
  }

  String _sincePaymentLabel() {
    final paidAt = _paidAt;
    if (paidAt == null) return '';
    final elapsed = _now.difference(paidAt);
    if (elapsed.isNegative || elapsed.inMinutes < 2) {
      return 'You paid just now. Contact them now.';
    }
    if (elapsed.inMinutes < 60) {
      return 'It has been about ${elapsed.inMinutes} minutes since '
          'the payment. Start with the first step.';
    }
    if (elapsed.inHours < 24) {
      return 'It has been about ${elapsed.inHours} '
          '${elapsed.inHours == 1 ? 'hour' : 'hours'} since the '
          'payment. Start with the first step.';
    }
    return 'It has been about ${elapsed.inDays} '
        '${elapsed.inDays == 1 ? 'day' : 'days'} since the payment. '
        'It is still worth asking, reporting, and protecting your '
        'accounts.';
  }

  IncidentReportData get _reportData => IncidentReportData(
    railLabel: _rail == null ? '' : paymentLabel(_rail!),
    paidAt: _paidAt,
    amount: _amountController.text,
    payee: _payeeController.text,
    transactionIds: _transactionIdsController.text,
    callReferenceNumbers: _callRefsController.text,
    timeline: _timelineController.text,
  );

  Future<void> _sharePdf() async {
    setState(() {
      _pdfBusy = true;
      _pdfNote = null;
    });
    try {
      final bytes = await buildIncidentReportPdf(_reportData);
      await ref
          .read(outsideProvider)
          .shareFile(
            bytes,
            name: 'wirebrake-incident-report.pdf',
            type: 'application/pdf',
            subject: 'WireBrake incident report',
          );
      if (mounted) {
        setState(() => _pdfNote = 'Incident report PDF ready to share.');
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _pdfNote =
              'Sharing the PDF did not work on this phone. '
              'You can still print it below.',
        );
      }
    } finally {
      if (mounted) setState(() => _pdfBusy = false);
    }
  }

  Future<void> _printPdf() async {
    setState(() {
      _pdfBusy = true;
      _pdfNote = null;
    });
    try {
      await ref
          .read(outsideProvider)
          .printPdf(
            () => buildIncidentReportPdf(_reportData),
            'wirebrake-incident-report.pdf',
          );
    } catch (_) {
      if (mounted) {
        setState(() => _pdfNote = 'Printing is not available on this phone.');
      }
    } finally {
      if (mounted) setState(() => _pdfBusy = false);
    }
  }

  Widget _firstCallCard(PaymentType rail) {
    final textTheme = Theme.of(context).textTheme;
    final first = firstCall(rail);
    final script = callScript(
      type: rail,
      paidAt: _paidAt,
      amount: _amountController.text,
    );
    return SectionCard(
      title: first.who,
      icon: Icons.phone_in_talk_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(first.where, style: textTheme.bodyLarge),
          if (first.bank) ...[
            const SizedBox(height: 12),
            const CallMyBank(filled: true),
          ],
          const SizedBox(height: 16),
          Text('Read this out', style: textTheme.titleMedium),
          const SizedBox(height: 6),
          Text('"$script"', style: textTheme.bodyLarge),
          TextButton.icon(
            onPressed: () => _copy(script, 'Copied.'),
            icon: const Icon(Icons.copy_outlined),
            label: const Text('Copy these words'),
          ),
          const SizedBox(height: 8),
          BigButton(
            label: 'Tell someone I trust',
            icon: Icons.sms_outlined,
            filled: false,
            onPressed: () => context.push(
              '/ask-family',
              extra: const AskFamilyArgs(alreadyPaid: true),
            ),
          ),
          TextButton.icon(
            onPressed: _startOver,
            icon: const Icon(Icons.restart_alt),
            label: const Text('Start over'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final steps = (_started && _rail != null && _stepsData != null)
        ? _stepsData!.stepsForRail(_rail!.name)
        : const <RecoveryStep>[];

    return PrivateView(
      child: Scaffold(
        appBar: AppBar(title: const Text('Golden Hour recovery plan')),
        body: ListView(
          cacheExtent: 10000,
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Contact them as soon as you can',
              style: textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'It is not your fault. This plan goes step by step. No one can '
              'promise the money comes back.',
              style: textTheme.bodyLarge,
            ),
            const SizedBox(height: 12),
            const RecoveryScamBanner(),
            const SizedBox(height: 12),
            const Text(
              'Do not send more money to get money back. Anyone asking '
              'for a fee to recover your money is running a second scam. '
              'First action: call your bank or the payment company '
              'using a number you already know, and ask whether the '
              'payment can be stopped or reversed.',
              style: TextStyle(
                fontSize: 21,
                height: 1.4,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Main source: Federal Trade Commission, consumer.ftc.gov, '
              'read December 25, 2026. Hotline details were last checked '
              'December 19, 2026.',
            ),
            SectionCard(
              title: 'I already paid',
              icon: Icons.healing_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('How did you pay?', style: textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final type in PaymentType.values)
                        ChoiceChip(
                          label: Text(paymentLabel(type)),
                          selected: _rail == type,
                          onSelected: (_) {
                            setState(() => _rail = type);
                            _save();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text('When did you pay?', style: textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Just now'),
                        selected:
                            _paidAt != null &&
                            DateTime.now().difference(_paidAt!).inMinutes < 15,
                        onSelected: (_) => _setPaidAt(DateTime.now()),
                      ),
                      ChoiceChip(
                        label: const Text('About an hour ago'),
                        selected: false,
                        onSelected: (_) => _setPaidAt(
                          DateTime.now().subtract(const Duration(hours: 1)),
                        ),
                      ),
                      ChoiceChip(
                        label: const Text('Earlier today'),
                        selected: false,
                        onSelected: (_) => _setPaidAt(
                          DateTime.now().subtract(const Duration(hours: 6)),
                        ),
                      ),
                      ChoiceChip(
                        label: const Text('Yesterday or earlier'),
                        selected: false,
                        onSelected: (_) => _setPaidAt(
                          DateTime.now().subtract(const Duration(days: 1)),
                        ),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.schedule_outlined),
                        label: const Text('Pick date and time'),
                        onPressed: _pickWhen,
                      ),
                    ],
                  ),
                  if (_paidAt != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Paid: '
                      '${DateFormat('MMM d, h:mm a').format(_paidAt!)}',
                      style: textTheme.bodyLarge,
                    ),
                  ],
                  const SizedBox(height: 14),
                  BigButton(
                    label: 'Show my recovery steps',
                    icon: Icons.checklist_outlined,
                    onPressed: _rail == null ? null : _startRecovery,
                  ),
                  if (_rail == null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Choose how you paid first.',
                        style: textTheme.bodyMedium,
                      ),
                    ),
                ],
              ),
            ),
            if (_started && _rail != null) ...[
              const RecoveryScamBanner(),
              _firstCallCard(_rail!),
              const KeepCaseCard(),
              FamilyStatus(kind: FamilyKinds.paid, rail: _rail!.name),
              SectionCard(
                title: 'Your recovery steps',
                icon: Icons.flag_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      liveRegion: true,
                      label: _sincePaymentLabel(),
                      child: Text(
                        _sincePaymentLabel(),
                        style: textTheme.bodyLarge,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_stepsData == null)
                      Text(
                        'Loading steps... If they do not appear, use '
                        'the playbooks below and call your bank now.',
                        style: textTheme.bodyLarge,
                      )
                    else
                      for (var i = 0; i < steps.length; i++)
                        _RecoveryStepTile(
                          index: i,
                          step: steps[i],
                          done: _doneStepIds.contains(steps[i].id),
                          onDoneChanged: (done) {
                            setState(() {
                              if (done) {
                                _doneStepIds.add(steps[i].id);
                              } else {
                                _doneStepIds.remove(steps[i].id);
                              }
                            });
                            _save();
                            if (done) {
                              unawaited(
                                ref
                                    .read(counterServiceProvider)
                                    .record(
                                      ref.read(settingsProvider),
                                      CounterEvent(
                                        eventType:
                                            CounterEvents.recoveryStepDone,
                                        rail: _rail?.name,
                                      ),
                                    ),
                              );
                            }
                          },
                          onOpenSource: () => _open(steps[i].sourceUrl),
                          onCall: steps[i].phone == null
                              ? null
                              : () => _open('tel:${steps[i].phone}'),
                        ),
                    if (_stepsData != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Step sources last checked '
                          '${_stepsData!.lastChecked}.',
                          style: textTheme.bodyMedium,
                        ),
                      ),
                  ],
                ),
              ),
              SectionCard(
                title: 'Incident report',
                icon: Icons.description_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Gather the facts in one PDF for your bank, '
                      'police, or family. It is made on this phone '
                      'only; nothing is uploaded.',
                      style: textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 12),
                    _ReportField(
                      controller: _amountController,
                      label: 'Amount paid',
                      onChanged: (_) => setState(() {}),
                    ),
                    _ReportField(
                      controller: _payeeController,
                      label: 'Payee / who received it',
                    ),
                    _ReportField(
                      controller: _transactionIdsController,
                      label: 'Transaction IDs',
                    ),
                    _ReportField(
                      controller: _callRefsController,
                      label: 'Call reference numbers',
                    ),
                    _ReportField(
                      controller: _timelineController,
                      label: 'Timeline of what happened',
                      minLines: 3,
                      maxLines: 8,
                    ),
                    BigButton(
                      label: 'Copy as text',
                      icon: Icons.copy_outlined,
                      filled: false,
                      onPressed: () => _copy(
                        incidentReportText(_reportData),
                        'Copied. Paste it into a report form or email.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    BigButton(
                      label: 'Share incident report PDF',
                      icon: Icons.share_outlined,
                      onPressed: _pdfBusy ? null : _sharePdf,
                    ),
                    const SizedBox(height: 12),
                    BigButton(
                      label: 'Print incident report',
                      icon: Icons.print_outlined,
                      filled: false,
                      onPressed: _pdfBusy ? null : _printPdf,
                    ),
                    if (_pdfNote != null) ...[
                      const SizedBox(height: 8),
                      Text(_pdfNote!, style: textTheme.bodyLarge),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text('Other situations', style: textTheme.titleLarge),
            const SizedBox(height: 4),
            for (final playbook in playbooks)
              Card(
                margin: const EdgeInsets.symmetric(vertical: 6),
                child: ExpansionTile(
                  title: Text(playbook.title, style: textTheme.titleLarge),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const RecoveryScamBanner(),
                    const SizedBox(height: 10),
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
                  const RecoveryScamBanner(),
                  const SizedBox(height: 8),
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
                  _HelpLink(
                    label: 'AARP Fraud Watch Network',
                    detail: '1-877-908-3360 (tap to call)',
                    onTap: () => _open('tel:1-877-908-3360'),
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
      ),
    );
  }
}

class _ReportField extends StatelessWidget {
  const _ReportField({
    required this.controller,
    required this.label,
    this.minLines = 1,
    this.maxLines = 3,
    this.onChanged,
  });

  final ValueChanged<String>? onChanged;

  final TextEditingController controller;
  final String label;
  final int minLines;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        minLines: minLines,
        maxLines: maxLines,
        style: Theme.of(context).textTheme.bodyLarge,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }
}

class _RecoveryStepTile extends StatelessWidget {
  const _RecoveryStepTile({
    required this.index,
    required this.step,
    required this.done,
    required this.onDoneChanged,
    required this.onOpenSource,
    required this.onCall,
  });

  final int index;
  final RecoveryStep step;
  final bool done;
  final ValueChanged<bool> onDoneChanged;
  final VoidCallback onOpenSource;
  final VoidCallback? onCall;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: step.urgent
            ? WireBrakeColors.dangerLight
            : WireBrakeColors.surfaceHigh,
        borderRadius: BorderRadius.circular(WbRadius.md),
        border: Border.all(
          color: step.urgent ? WireBrakeColors.danger : WireBrakeColors.outline,
          width: step.urgent ? 1.6 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: WireBrakeColors.surface,
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(
                    color: WireBrakeColors.steel,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  step.urgent ? 'URGENT: ${step.title}' : step.title,
                  style: textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(step.detail, style: textTheme.bodyLarge),
          const SizedBox(height: 6),
          Text(
            'Source: ${step.sourceLabel} '
            '(checked ${step.lastChecked})',
            style: textTheme.bodyMedium,
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton.icon(
                onPressed: onOpenSource,
                icon: const Icon(Icons.open_in_new),
                label: const Text('Open source'),
              ),
              if (onCall != null)
                TextButton.icon(
                  onPressed: onCall,
                  icon: const Icon(Icons.call_outlined),
                  label: Text('Call ${step.phone}'),
                ),
            ],
          ),
          Material(
            color: Colors.transparent,
            child: CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: done,
              onChanged: (value) => onDoneChanged(value ?? false),
              title: const Text('Done'),
              controlAffinity: ListTileControlAffinity.leading,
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
