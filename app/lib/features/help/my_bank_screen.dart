import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/providers.dart';
import '../../core/services/phone_actions.dart';
import '../../core/storage/storage.dart';
import '../../core/widgets/common.dart';

/// One button per saved bank, or a way to save one. Used wherever a
/// warning tells people to call their bank.
class CallMyBank extends ConsumerWidget {
  const CallMyBank({super.key, this.filled = false});

  final bool filled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final banks = ref.watch(banksProvider);
    if (banks.isEmpty) {
      return BigButton(
        label: "Save my bank's number",
        icon: Icons.account_balance_outlined,
        filled: filled,
        onPressed: () => context.push('/my-bank'),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, bank) in banks.indexed) ...[
          if (i > 0) const SizedBox(height: 10),
          BigButton(
            label: 'Call ${bank.name}',
            icon: Icons.call_outlined,
            filled: filled && i == 0,
            onPressed: () => openDialer(context, ref, bank.phone),
          ),
        ],
      ],
    );
  }
}

/// Save the bank's real number once, calmly, before it is needed.
class MyBankScreen extends ConsumerStatefulWidget {
  const MyBankScreen({super.key});

  @override
  ConsumerState<MyBankScreen> createState() => _MyBankScreenState();
}

class _MyBankScreenState extends ConsumerState<MyBankScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _fromCard = false;
  String? _error;
  String? _note;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final ten = normalizeUsNumber(_phone.text);
    final check = NumberChecker(
      pack: ref.read(safetyPackProvider),
    ).check(_phone.text);
    String? error;
    if (name.isEmpty) {
      error = "Type your bank's name.";
    } else if (ten == null) {
      error = 'Type the ten-digit number on your card.';
    } else if (check.needsPause) {
      error =
          'This does not look like a bank number. ${check.reasons.first.text}';
    } else if (!_fromCard) {
      error = 'Check the box if you copied it from your card or statement.';
    }
    if (error != null) {
      setState(() {
        _error = error;
        _note = null;
      });
      return;
    }
    await ref
        .read(banksProvider.notifier)
        .add(
          SavedBank(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            name: name,
            phone: ten!,
            savedAt: DateTime.now(),
          ),
        );
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _name.clear();
      _phone.clear();
      _fromCard = false;
      _error = null;
      _note = check.status == CheckStatus.official
          ? 'Saved. It matches the number listed for ${check.organization}.'
          : 'Saved. Compare it with your card one more time.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final banks = ref.watch(banksProvider);
    return Scaffold(
      appBar: AppBar(title: const Text("My bank's number")),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Save it now, while nothing is wrong. Then you can call the '
            'real bank from any warning in this app.',
            style: textTheme.bodyLarge,
          ),
          for (final bank in banks)
            SectionCard(
              title: bank.name,
              icon: Icons.account_balance_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(showPhone(bank.phone), style: textTheme.titleLarge),
                  const SizedBox(height: 12),
                  BigButton(
                    label: 'Call ${bank.name}',
                    icon: Icons.call_outlined,
                    onPressed: () => openDialer(context, ref, bank.phone),
                  ),
                  TextButton.icon(
                    onPressed: () =>
                        ref.read(banksProvider.notifier).remove(bank.id),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Remove this number'),
                  ),
                ],
              ),
            ),
          SectionCard(
            title: 'Add a bank or card',
            icon: Icons.credit_card_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Use the number on the back of your card or on a paper '
                  'statement. Never use one from a call, a text, or a web '
                  'search.',
                  style: textTheme.bodyLarge,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _name,
                  maxLength: 40,
                  textCapitalization: TextCapitalization.words,
                  style: textTheme.bodyLarge,
                  decoration: const InputDecoration(
                    labelText: 'Bank name',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  maxLength: 20,
                  style: textTheme.bodyLarge,
                  decoration: const InputDecoration(
                    labelText: 'Phone number',
                    counterText: '',
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _fromCard,
                  onChanged: (v) => setState(() => _fromCard = v ?? false),
                  title: const Text('I copied this from my card or statement'),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      _error!,
                      style: textTheme.bodyLarge?.copyWith(
                        color: WireBrakeColors.danger,
                      ),
                    ),
                  ),
                if (_note != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(_note!, style: textTheme.bodyLarge),
                  ),
                BigButton(
                  label: 'Save this number',
                  icon: Icons.save_outlined,
                  onPressed: _save,
                ),
              ],
            ),
          ),
          Text(
            'Only the name and phone number are saved, on this phone. Never '
            'type your card or account number here.',
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
