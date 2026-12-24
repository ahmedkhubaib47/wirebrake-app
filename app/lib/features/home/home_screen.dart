import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../core/widgets/accessible.dart';
import '../../core/widgets/common.dart';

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
      'How can we help? Choose Help me now, I am about to pay, I already paid, '
      'I shared a code or personal details, or Check a message. '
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
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final compact = scale > 1.35 || MediaQuery.sizeOf(context).width < 350;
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
              ReadingBar(
                onReadAloud: _listen,
                speaking: _reading,
                onTextSize: () => ref
                    .read(settingsProvider.notifier)
                    .setElderMode(!settings.elderMode),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'How can we help?',
                        style: Theme.of(context).textTheme.headlineMedium,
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
                          "I'm about to pay",
                          '/brake',
                          WireBrakeColors.amberLight,
                        ),
                        (
                          Icons.receipt_long_outlined,
                          'I already paid',
                          '/recovery',
                          WireBrakeColors.dangerLight,
                        ),
                        (
                          Icons.key_outlined,
                          'I shared a code or personal details',
                          '/exposure',
                          WireBrakeColors.surfaceHigh,
                        ),
                        (
                          Icons.forum_outlined,
                          'Check a message',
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
                                          if (item.$3 == '/checker')
                                            const Text(
                                              'WhatsApp, texts or email',
                                              style: TextStyle(
                                                fontSize: 16,
                                                color: WireBrakeColors
                                                    .textSecondary,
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
                      Wrap(
                        alignment: WrapAlignment.spaceEvenly,
                        spacing: 6,
                        runSpacing: 8,
                        children: [
                          TextButton(
                            onPressed: () => _open('/platform'),
                            child: const Text('Check an investment or app'),
                          ),
                          TextButton(
                            onPressed: () => _open('/official'),
                            child: const Text('Official numbers'),
                          ),
                          TextButton(
                            onPressed: () => _open('/family'),
                            child: const Text('People I trust'),
                          ),
                          TextButton(
                            onPressed: () => _open('/money-out'),
                            child: const Text('Money I have sent'),
                          ),
                          TextButton(
                            onPressed: () => _open('/drills'),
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
