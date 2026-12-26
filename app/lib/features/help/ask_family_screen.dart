import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/providers.dart';
import '../../core/services/family_link.dart';
import '../../core/services/phone_actions.dart';
import '../../core/storage/storage.dart';
import '../../core/widgets/common.dart';
import '../cases/case_book.dart';
import '../cases/case_widgets.dart';
import '../family_live/family_status.dart';

/// What the family text is about. Never holds the scammer's message.
class AskFamilyArgs {
  const AskFamilyArgs({
    this.story,
    this.amount,
    this.way,
    this.level,
    this.alreadyPaid = false,
  });

  /// The money has gone: ask for help, not for permission.
  final bool alreadyPaid;

  /// Finishes "They say it is about ...".
  final String? story;
  final double? amount;

  /// How the money would go, for example "with gift cards".
  final String? way;

  /// Risk level name from a check, if there was one.
  final String? level;
}

/// The text a trusted person receives. No amount, story, name or result:
/// the phone may be shared, and details can wait for the call.
String privateFamilyText({bool alreadyPaid = false}) =>
    '${alreadyPaid ? 'I sent someone money and I need help.' : 'Someone is asking me to send money.'}'
    ' Please call me on the number you already have for me.';

/// The same request with details, only if the user turns them on.
String familyQuestion(AskFamilyArgs args) {
  if (args.alreadyPaid) {
    return 'I think I was tricked into sending money. I am calling the '
        'company now to try to stop it. Please call me and help me with '
        'the next steps.';
  }
  final amount = args.amount;
  final what = [
    if (amount != null && amount > 0)
      '\$${amount.round()}'
    else if (args.way != null)
      'me to pay',
    if (args.way != null) args.way!.replaceAll('my card', 'a card'),
  ].join(' ');
  return [
    'I need your help before I pay someone.',
    if (args.story != null) 'They say it is about ${args.story}.',
    if (what.isNotEmpty) 'They want $what.',
    if (args.level == 'danger')
      'WireBrake says it looks like a scam.'
    else if (args.level == 'suspicious')
      'WireBrake found warning signs.',
    'Please reply STOP or call me now.',
    'Do not say it is fine until we have talked.',
  ].join(' ');
}

enum _Answer { none, stop, called, waiting }

/// Text one trusted person, then wait for a real answer.
class AskFamilyScreen extends ConsumerStatefulWidget {
  const AskFamilyScreen({super.key, this.args = const AskFamilyArgs()});

  final AskFamilyArgs args;

  @override
  ConsumerState<AskFamilyScreen> createState() => _AskFamilyScreenState();
}

class _AskFamilyScreenState extends ConsumerState<AskFamilyScreen> {
  late final _text = TextEditingController(
    text: privateFamilyText(alreadyPaid: widget.args.alreadyPaid),
  );
  bool _details = false;

  /// One attempt per message opened, so a changed answer is not a new one.
  String? _attempt;

  void _setDetails(bool on) => setState(() {
    _details = on;
    _text.text = on
        ? familyQuestion(widget.args)
        : privateFamilyText(alreadyPaid: widget.args.alreadyPaid);
  });

  void _answered(_Answer answer) {
    setState(() => _answer = answer);
    final id = _attempt;
    if (id == null) return;
    ref
        .read(caseBookProvider.notifier)
        .change(
          (c) => c.putContact(
            ContactAttempt(
              id: id,
              kind: ContactKind.trustedPerson,
              at: DateTime.now(),
              outcome: answer == _Answer.waiting
                  ? ContactOutcome.noAnswer
                  : ContactOutcome.reached,
            ),
          ),
        );
  }

  TrustedContact? _asked;
  _Answer _answer = _Answer.none;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _ask(TrustedContact contact) async {
    final body = _text.text.trim();
    if (body.isEmpty) {
      setState(() => _error = 'Write a message first.');
      return;
    }
    final opened = await openText(ref, contact.phone, body);
    if (!mounted) return;
    if (!opened) {
      setState(
        () => _error =
            'Could not open your texting app. Call ${contact.name} instead.',
      );
      return;
    }
    _attempt = newId();
    setState(() {
      _asked = contact;
      _answer = _Answer.none;
      _error = null;
    });
    await ref
        .read(alertsProvider.notifier)
        .record(
          AlertRecord(
            at: DateTime.now(),
            level: widget.args.level ?? 'asked for help',
            contactName: contact.name,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final contacts = ref.watch(contactsProvider);
    final asked = _asked;
    return Scaffold(
      appBar: AppBar(title: const Text('Ask someone I trust')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          FamilyStatus(
            kind: widget.args.alreadyPaid ? FamilyKinds.paid : FamilyKinds.help,
            amount: widget.args.amount,
          ),
          if (asked != null) _waiting(asked),
          SectionCard(
            title: 'Your message',
            icon: Icons.sms_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _text,
                  minLines: 4,
                  maxLines: 10,
                  maxLength: 600,
                  style: textTheme.bodyLarge,
                  decoration: const InputDecoration(
                    labelText: 'You can change this',
                    alignLabelWithHint: true,
                    counterText: '',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Add details'),
                  subtitle: const Text('Other people may see their phone.'),
                  value: _details,
                  onChanged: _setDetails,
                ),
                const SizedBox(height: 8),
                Text(
                  'Your texting app opens with this written. Nothing goes '
                  'out until you press send there.',
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          if (_error != null)
            Text(
              _error!,
              style: textTheme.bodyLarge?.copyWith(
                color: WireBrakeColors.danger,
              ),
            ),
          const SizedBox(height: 12),
          if (contacts.isEmpty) ...[
            Text(
              'You haven’t added anyone yet. You can also call someone '
              'yourself, from your own contacts.',
              style: textTheme.bodyLarge,
            ),
            const SizedBox(height: 12),
            BigButton(
              label: 'Add someone I trust',
              icon: Icons.person_add_outlined,
              onPressed: () => context.push('/family'),
            ),
            const ActionButton(NextAction.contactBank, filled: false),
          ] else
            for (final (i, contact) in contacts.indexed) ...[
              BigButton(
                label: 'Text ${contact.name}',
                icon: Icons.sms_outlined,
                filled: i == 0,
                onPressed: () => _ask(contact),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }

  Widget _waiting(TrustedContact contact) {
    final textTheme = Theme.of(context).textTheme;
    return SectionCard(
      title: widget.args.alreadyPaid
          ? 'Do not send any more money'
          : 'Do not pay while you wait',
      icon: Icons.hourglass_top_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('What did ${contact.name} say?', style: textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (value, label) in const [
                (_Answer.stop, 'They said stop'),
                (_Answer.called, 'We talked'),
                (_Answer.waiting, 'No answer yet'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _answer == value,
                  onSelected: (_) => _answered(value),
                ),
            ],
          ),
          if (_answer != _Answer.none) ...[
            const SizedBox(height: 12),
            Text(switch (_answer) {
              _Answer.stop =>
                'Listen to them. Do not pay, and stop answering the person '
                    'who asked for money.',
              _Answer.called =>
                'Talking it over helps. It doesn’t show that the request is '
                    'real. Check that with the bank or company yourself.',
              _ =>
                'No answer isn’t a yes. Call them, ask someone else, or '
                    'contact your bank.',
            }, style: textTheme.bodyLarge),
          ],
          if (_answer == _Answer.waiting)
            const ActionButton(NextAction.contactBank),
          const SizedBox(height: 12),
          BigButton(
            label: 'Call ${contact.name}',
            icon: Icons.call_outlined,
            onPressed: () => openDialer(context, ref, contact.phone),
          ),
        ],
      ),
    );
  }
}
