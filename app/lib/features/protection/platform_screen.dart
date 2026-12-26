import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/providers.dart';
import '../../core/widgets/common.dart';
import 'check_result_view.dart';

/// Fake trading, crypto, betting, and job app check.
class PlatformScreen extends ConsumerStatefulWidget {
  const PlatformScreen({super.key});

  @override
  ConsumerState<PlatformScreen> createState() => _PlatformScreenState();
}

class _PlatformScreenState extends ConsumerState<PlatformScreen> {
  static const _questions = [
    'Do they want a fee, tax, or deposit before you can take money out?',
    'Did you try to take money out and could not?',
    'Did someone you met online, or a chat group, tell you about it?',
    'Did they promise or guarantee a profit?',
    'Did you install it from a link instead of the app store?',
    'Do you pay in with crypto?',
    'Did they show you a registration, license or certificate as proof?',
  ];

  final _name = TextEditingController();
  final List<bool?> _answers = List.filled(_questions.length, null);
  final _resultKey = GlobalKey();
  CheckResult? _result;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _check() {
    if (_name.text.trim().isEmpty && !_answers.contains(true)) {
      setState(
        () => _error = 'Type the name or website, or answer a question.',
      );
      return;
    }
    final checker = PlatformChecker(pack: ref.read(safetyPackProvider));
    setState(() {
      _error = null;
      _result = checker.check(
        _name.text,
        PlatformAnswers(
          payToWithdraw: _answers[0],
          cannotWithdraw: _answers[1],
          metOnline: _answers[2],
          guaranteed: _answers[3],
          installedFromLink: _answers[4],
          paysInCrypto: _answers[5],
          shownPapers: _answers[6],
        ),
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _resultKey.currentContext;
      if (target != null) Scrollable.ensureVisible(target);
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Check an investment or app')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Fake trading, crypto, and betting sites show money that is not '
            'there. Check before you put money in, or before you pay to take '
            'it out.',
            style: textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _name,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            maxLength: 200,
            style: textTheme.bodyLarge,
            decoration: const InputDecoration(
              labelText: 'Name or website',
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < _questions.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_questions[i], style: textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 10,
                    children: [
                      for (final (label, value) in const [
                        ('Yes', true),
                        ('No', false),
                      ])
                        PickChip(
                          label: Text(label),
                          selected: _answers[i] == value,
                          onSelected: (on) => setState(() {
                            _answers[i] = on ? value : null;
                            _result = null;
                          }),
                        ),
                    ],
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
          BigButton(
            label: 'Check this platform',
            icon: Icons.shield_outlined,
            onPressed: _check,
          ),
          if (_result != null) ...[
            const SizedBox(height: 20),
            CheckResultView(key: _resultKey, result: _result!),
            const SizedBox(height: 12),
            BigButton(
              label: 'I already paid',
              icon: Icons.receipt_long_outlined,
              onPressed: () => context.push('/recovery'),
            ),
            const SizedBox(height: 12),
            BigButton(
              label: 'Ask for a second look',
              icon: Icons.people_outline,
              filled: false,
              onPressed: () => context.push('/second-look'),
            ),
          ],
        ],
      ),
    );
  }
}
