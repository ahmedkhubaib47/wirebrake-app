import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../core/widgets/accessible.dart';
import '../../core/widgets/common.dart';
import '../cases/case_book.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeState();
}

class _HomeState extends ConsumerState<HomeScreen> {
  bool _reading = false;
  Timer? _reset;
  late final _speech = ref.read(speechServiceProvider);

  void _stop() {
    _reset?.cancel();
    if (_reading) {
      unawaited(_speech.stop());
      setState(() => _reading = false);
    }
  }

  Future<void> _listen() async {
    if (_reading) {
      _stop();
      return;
    }
    setState(() => _reading = true);
    final started = await _speech.speak(
      'How can we help? Choose Help me now, Before I pay, '
      'I already paid or shared something, or Check a message, link or call. '
      'If you are worried about someone else, choose I’m worried about someone. '
      'To check a WhatsApp or text message, select it, choose Share and then WireBrake, or copy and paste it. '
      'If someone is pressuring you right now, choose Help me now.',
    );
    if (!mounted || !_reading) return;
    if (!started) {
      _stop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Reading aloud is unavailable on this device.'),
        ),
      );
    } else {
      _reset = Timer(const Duration(seconds: 30), () {
        if (mounted) _stop();
      });
    }
  }

  @override
  void dispose() {
    _reset?.cancel();
    if (_reading) unawaited(_speech.stop());
    super.dispose();
  }

  /// White on the dark "Help me now" row, dark on the pale ones.
  Color _ink(String route) =>
      route == '/help' ? Colors.white : WireBrakeColors.textPrimary;

  void _open(String route) {
    _stop();
    context.push(route);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    // Only that a case exists. Never its name or an amount.
    final hasCase = ref.watch(
      caseBookProvider.select((b) => b.saved.isNotEmpty),
    );
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final compact = scale > 1.35 || MediaQuery.sizeOf(context).width < 350;
    final reading = ReadingBar(
      onReadAloud: _listen,
      speaking: _reading,
      onTextSize: () =>
          ref.read(settingsProvider.notifier).setElderMode(!settings.elderMode),
    );
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              ColoredBox(
                color: WireBrakeColors.navyHeader,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      if (!compact)
                        const Padding(
                          padding: EdgeInsets.only(right: 10),
                          child: ExcludeSemantics(child: BrakeMark(size: 38)),
                        ),
                      const Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'WireBrake',
                            style: TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _open('/more'),
                        icon: const Icon(Icons.menu, color: Colors.white),
                        label: const Text(
                          'More',
                          style: TextStyle(color: Colors.white, fontSize: 18),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Settings',
                        onPressed: () => _open('/settings'),
                        icon: const Icon(
                          Icons.settings_outlined,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Large text: the choices come before the reading tools.
              if (!compact) reading,
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'How can we help?',
                        style: compact
                            ? Theme.of(context).textTheme.titleMedium
                            : Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 14),
                      for (final item in const [
                        (
                          Icons.pan_tool_outlined,
                          'Help me now',
                          '/help',
                          WireBrakeColors.navyHeader,
                        ),
                        (
                          Icons.account_balance_wallet_outlined,
                          'Before I pay',
                          '/before',
                          WireBrakeColors.amberLight,
                        ),
                        (
                          Icons.receipt_long_outlined,
                          'I already paid or shared something',
                          '/paid',
                          WireBrakeColors.dangerLight,
                        ),
                        (
                          Icons.forum_outlined,
                          'Check a message, link or call',
                          '/checker',
                          WireBrakeColors.tealLight,
                        ),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Material(
                            color: item.$4,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                              side: const BorderSide(
                                color: WireBrakeColors.textSecondary,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => _open(item.$3),
                              child: Container(
                                constraints: const BoxConstraints(
                                  minHeight: 76,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                child: Row(
                                  children: [
                                    if (!compact) ...[
                                      Icon(
                                        item.$1,
                                        color: _ink(item.$3),
                                        size: 34,
                                      ),
                                      const SizedBox(width: 14),
                                    ],
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.$2,
                                            style: TextStyle(
                                              fontSize: 22,
                                              height: 1.17,
                                              fontWeight: FontWeight.bold,
                                              color: _ink(item.$3),
                                            ),
                                          ),
                                          if (item.$3 == '/help')
                                            const Text(
                                              'Someone is pressuring me',
                                              style: TextStyle(
                                                fontSize: 16,
                                                color: Colors.white,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      Icons.chevron_right,
                                      color: _ink(item.$3),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (compact) reading,
                      if (hasCase)
                        TextButton.icon(
                          onPressed: () => _open('/cases'),
                          icon: const Icon(Icons.bookmark_outline),
                          label: const Text('Continue a saved case'),
                        ),
                      TextButton.icon(
                        onPressed: () => _open('/worried'),
                        icon: const Icon(Icons.volunteer_activism_outlined),
                        label: const Text('I’m worried about someone'),
                      ),
                      Wrap(
                        alignment: WrapAlignment.spaceEvenly,
                        spacing: 6,
                        runSpacing: 8,
                        children: [
                          TextButton(
                            onPressed: () => _open('/family'),
                            child: const Text('People I trust'),
                          ),
                          TextButton(
                            onPressed: () => _open('/practice'),
                            child: const Text('Practice'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
