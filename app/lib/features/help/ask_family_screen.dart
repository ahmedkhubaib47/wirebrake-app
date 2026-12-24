import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/services/family_link.dart';
import '../../core/services/phone_actions.dart';
import '../../core/storage/storage.dart';
import '../../core/widgets/common.dart';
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

/// The text a trusted person receives. It asks for one of two clear
/// answers, because "looks ok?" gets a quick "sure".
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
  late final _text = TextEditingController(text: familyQuestion(widget.args));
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
      appBar: AppBar(title: const Text('Ask my family')),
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
              'You have not added anyone yet. Choose someone who would tell '
              'you the truth.',
              style: textTheme.bodyLarge,
            ),
            const SizedBox(height: 12),
            BigButton(
              label: 'Add someone I trust',
              icon: Icons.person_add_outlined,
              onPressed: () => context.push('/family'),
            ),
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
                  onSelected: (_) => setState(() => _answer = value),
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
                'Good. Make sure it was their usual number and their own '
                    'voice telling you something only they would know.',
              _ =>
                'Then the answer is to wait. Call them, or text someone '
                    'else. A real bill can wait for a phone call.',
            }, style: textTheme.bodyLarge),
          ],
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
