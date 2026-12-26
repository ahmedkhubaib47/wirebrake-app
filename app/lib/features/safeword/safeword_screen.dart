import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/services/device_service.dart';
import '../../core/services/outside.dart';
import '../../core/storage/storage.dart';
import '../../core/widgets/common.dart';

/// The fridge card text. It deliberately never contains the safe word
/// itself, so it is safe to print, photograph, or share.
String fridgeCardText() =>
    'OUR FAMILY SAFE WORD RULES\n'
    '\n'
    '1. If someone calls saying they are family and need money, '
    'ask for our family safe word.\n'
    '2. Real family says the safe word first, before asking for anything.\n'
    '3. Never text or email the safe word. Say it in person or not at all.\n'
    '4. No safe word? Hang up and call them back on the number '
    'already saved in your phone.\n'
    '5. A familiar voice is not proof. Voices can be copied.\n'
    '\n'
    'Put a brake on the scam before the money moves. - WireBrake';

const callbackLadderSteps = <String>[
  'Hang up. It is always OK to hang up, even on someone who sounds like family or a bank.',
  'Do not call back the number that called you, and do not use a number in the message.',
  'Call the person or bank on the number already saved in your phone, or on the back of your bank card.',
  'Ask for the family safe word. Real family says it first.',
  'Tell another family member what happened before sending any money.',
  'If you cannot reach anyone, wait. A real emergency can survive a 30-minute pause; a scam usually cannot.',
];

class SafeWordScreen extends ConsumerStatefulWidget {
  const SafeWordScreen({super.key});

  @override
  ConsumerState<SafeWordScreen> createState() => _SafeWordScreenState();
}

class _SafeWordScreenState extends ConsumerState<SafeWordScreen> {
  String? _phrase;
  String? _whoKnows;
  bool _loaded = false;
  bool _revealed = false;
  final GlobalKey _cardKey = GlobalKey();
  // Read once: ref cannot be used in dispose.
  late final DeviceService _device = ref.read(deviceServiceProvider);

  @override
  void initState() {
    super.initState();
    // A caller watching a shared screen must not see the safe word.
    _device.secureScreen(true);
    _load();
  }

  @override
  void dispose() {
    _device.secureScreen(false);
    super.dispose();
  }

  Future<void> _load() async {
    final vault = ref.read(vaultProvider);
    final phrase = await vault.read(VaultKeys.safeWordPhrase);
    final who = await vault.read(VaultKeys.safeWordWhoKnows);
    if (!mounted) return;
    setState(() {
      _phrase = phrase;
      _whoKnows = who;
      _loaded = true;
    });
  }

  Future<void> _shareCardText() =>
      ref.read(outsideProvider).shareText(fridgeCardText());

  Future<void> _shareCardImage() async {
    try {
      final boundary =
          _cardKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) throw StateError('no image bytes');
      await ref
          .read(outsideProvider)
          .shareFile(
            byteData.buffer.asUint8List(),
            name: 'wirebrake-fridge-card.png',
            type: 'image/png',
            subject:
                'Our family safe word rules (the word itself is not on the '
                'card).',
          );
    } catch (_) {
      await _shareCardText();
    }
  }

  Future<void> _confirmReveal() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Show the safe word?'),
        content: const Text(
          'Make sure nobody is watching your screen. The word will show '
          'only while you press and hold the button.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('I understand'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      setState(() => _revealed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Family safe word')),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              cacheExtent: 10000,
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'Voices can be copied. A safe word cannot. Agree on a '
                  'word or short phrase that only your family knows.',
                  style: textTheme.bodyLarge,
                ),
                const SizedBox(height: 16),
                if (_phrase == null || _phrase!.isEmpty)
                  _SetupWizard(
                    onSaved: () {
                      ref.invalidate(safeWordSetProvider);
                      _load();
                    },
                  )
                else ...[
                  SectionCard(
                    title: 'Your safe word is set up',
                    icon: Icons.key_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_whoKnows != null && _whoKnows!.isNotEmpty)
                          Text(
                            'Who knows it: $_whoKnows',
                            style: textTheme.bodyLarge,
                          ),
                        const SizedBox(height: 12),
                        if (!_revealed)
                          BigButton(
                            label: 'Show the safe word',
                            icon: Icons.visibility_outlined,
                            filled: false,
                            onPressed: _confirmReveal,
                          )
                        else
                          _HoldToReveal(phrase: _phrase!),
                        const SizedBox(height: 8),
                        Text(
                          'The word is stored only in this phone\'s secure '
                          'storage. It is never sent anywhere.',
                          style: textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  _RulesCard(),
                  _CallbackLadder(),
                  SectionCard(
                    title: 'Fridge card',
                    icon: Icons.kitchen_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RepaintBoundary(
                          key: _cardKey,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: WireBrakeColors.tealLight,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: WireBrakeColors.teal,
                                width: 2,
                              ),
                            ),
                            child: Text(
                              fridgeCardText(),
                              style: textTheme.bodyLarge,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'The card never shows the word itself, so it is '
                          'safe to print or share with family.',
                          style: textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 12),
                        BigButton(
                          label: 'Share the fridge card',
                          icon: Icons.share_outlined,
                          onPressed: _shareCardImage,
                        ),
                        const SizedBox(height: 8),
                        BigButton(
                          label: 'Share as text',
                          icon: Icons.text_snippet_outlined,
                          filled: false,
                          onPressed: _shareCardText,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () async {
                      await ref
                          .read(vaultProvider)
                          .delete(VaultKeys.safeWordPhrase);
                      await ref
                          .read(vaultProvider)
                          .delete(VaultKeys.safeWordWhoKnows);
                      ref.invalidate(safeWordSetProvider);
                      if (mounted) {
                        setState(() {
                          _phrase = null;
                          _whoKnows = null;
                          _revealed = false;
                        });
                      }
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Remove the safe word'),
                  ),
                ],
              ],
            ),
    );
  }
}

class _HoldToReveal extends StatefulWidget {
  const _HoldToReveal({required this.phrase});

  final String phrase;

  @override
  State<_HoldToReveal> createState() => _HoldToRevealState();
}

class _HoldToRevealState extends State<_HoldToReveal> {
  bool _holding = false;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      label: 'Press and hold to show the safe word',
      button: true,
      child: GestureDetector(
        onLongPressStart: (_) => setState(() => _holding = true),
        onLongPressEnd: (_) => setState(() => _holding = false),
        onLongPressCancel: () => setState(() => _holding = false),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: WireBrakeColors.surfaceHigh,
            borderRadius: BorderRadius.circular(WbRadius.md),
            border: Border.all(color: WireBrakeColors.outline, width: 1.5),
          ),
          child: Text(
            _holding ? widget.phrase : 'Press and hold to see the word',
            textAlign: TextAlign.center,
            style: textTheme.titleLarge,
          ),
        ),
      ),
    );
  }
}

class _RulesCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    const rules = [
      'The caller says the safe word first, before asking for money or help.',
      'Never text or email the safe word. Agree on it in person.',
      'Do not use a pet name, birthday, or anything on social media.',
      'If the caller cannot say it, hang up and call back on a saved number.',
    ];
    return SectionCard(
      title: 'The rules',
      icon: Icons.rule_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final rule in rules)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    color: WireBrakeColors.teal,
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(rule, style: textTheme.bodyLarge)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CallbackLadder extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SectionCard(
      title: 'The callback ladder',
      icon: Icons.call_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'When a call or message asks for money, climb these steps '
            'in order:',
            style: textTheme.bodyLarge,
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < callbackLadderSteps.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 16,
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
                      callbackLadderSteps[i],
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

/// Three-step setup: choose a phrase, say who knows it, agree to rules.
class _SetupWizard extends ConsumerStatefulWidget {
  const _SetupWizard({required this.onSaved});

  final VoidCallback onSaved;

  @override
  ConsumerState<_SetupWizard> createState() => _SetupWizardState();
}

class _SetupWizardState extends ConsumerState<_SetupWizard> {
  int _step = 0;
  final _phraseController = TextEditingController();
  final _confirmController = TextEditingController();
  final _whoController = TextEditingController();
  bool _ruleCallerFirst = false;
  bool _ruleNeverText = false;
  bool _ruleCallback = false;
  String? _error;

  @override
  void dispose() {
    _phraseController.dispose();
    _confirmController.dispose();
    _whoController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final vault = ref.read(vaultProvider);
    await vault.write(VaultKeys.safeWordPhrase, _phraseController.text.trim());
    await vault.write(VaultKeys.safeWordWhoKnows, _whoController.text.trim());
    widget.onSaved();
  }

  void _next() {
    setState(() => _error = null);
    if (_step == 0) {
      final phrase = _phraseController.text.trim();
      if (phrase.length < 3) {
        setState(() => _error = 'Choose a word or short phrase first.');
        return;
      }
      if (phrase != _confirmController.text.trim()) {
        setState(() => _error = 'The two entries do not match. Try again.');
        return;
      }
    }
    if (_step == 2) {
      if (!_ruleCallerFirst || !_ruleNeverText || !_ruleCallback) {
        setState(() => _error = 'Please agree to all three rules to finish.');
        return;
      }
      _save();
      return;
    }
    setState(() => _step++);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SectionCard(
      title: 'Set up your safe word (step ${_step + 1} of 3)',
      icon: Icons.key_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_step == 0) ...[
            Text(
              'Pick a word or short phrase only your family would know. '
              'Something odd works best, like "purple mailbox". Avoid pet '
              'names and birthdays.',
              style: textTheme.bodyLarge,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phraseController,
              obscureText: true,
              style: textTheme.bodyLarge,
              decoration: const InputDecoration(labelText: 'Safe word'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _confirmController,
              obscureText: true,
              style: textTheme.bodyLarge,
              decoration: const InputDecoration(labelText: 'Type it again'),
            ),
          ],
          if (_step == 1) ...[
            Text(
              'Who knows the safe word? Agree on it in person or on a '
              'call you started, never by text.',
              style: textTheme.bodyLarge,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _whoController,
              style: textTheme.bodyLarge,
              decoration: const InputDecoration(
                labelText: 'Who knows it (for example: my daughter Sara)',
              ),
            ),
          ],
          if (_step == 2) ...[
            Text('Agree to the rules:', style: textTheme.bodyLarge),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _ruleCallerFirst,
              onChanged: (v) => setState(() => _ruleCallerFirst = v ?? false),
              title: const Text(
                'The caller says the safe word first, before asking '
                'for anything.',
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _ruleNeverText,
              onChanged: (v) => setState(() => _ruleNeverText = v ?? false),
              title: const Text('We will never text or email the safe word.'),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _ruleCallback,
              onChanged: (v) => setState(() => _ruleCallback = v ?? false),
              title: const Text(
                'No safe word means hang up and call back on a saved '
                'number.',
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: textTheme.bodyLarge?.copyWith(
                color: WireBrakeColors.danger,
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              if (_step > 0)
                Expanded(
                  child: BigButton(
                    label: 'Back',
                    icon: Icons.arrow_back,
                    filled: false,
                    onPressed: () => setState(() => _step--),
                  ),
                ),
              if (_step > 0) const SizedBox(width: 12),
              Expanded(
                child: BigButton(
                  label: _step == 2 ? 'Save safe word' : 'Next',
                  icon: _step == 2 ? Icons.save_outlined : Icons.arrow_forward,
                  onPressed: _next,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
