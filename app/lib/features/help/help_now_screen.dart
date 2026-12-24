import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/services/family_link.dart';
import '../../core/services/phone_actions.dart';
import '../../core/widgets/common.dart';
import '../family_live/family_status.dart';
import '../family_live/family_store.dart';
import 'my_bank_screen.dart';

/// "Help me now": one page for the worst minute. Three steps, large
/// words, no questions to answer first. Opened from home, the home screen
/// button, the quick settings tile, or a call warning.
class HelpNowScreen extends ConsumerStatefulWidget {
  const HelpNowScreen({super.key});

  @override
  ConsumerState<HelpNowScreen> createState() => _HelpNowScreenState();
}

class _HelpNowScreenState extends ConsumerState<HelpNowScreen> {
  Timer? _timer;
  bool _onCall = false;
  bool _hungUp = false;

  @override
  void initState() {
    super.initState();
    _look();
    // Only if the user turned automatic alerts on.
    unawaited(
      ref.read(familyLiveProvider.notifier).autoAlert(FamilyKinds.help),
    );
    // Only while this page is open: notices when the call has ended.
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _look());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _look() async {
    final onCall = await ref.read(deviceServiceProvider).onCall();
    if (!mounted || onCall == _onCall) return;
    setState(() {
      _hungUp = _onCall && !onCall;
      _onCall = onCall;
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final contacts = ref.watch(contactsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Help me now')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          if (_onCall || _hungUp)
            Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.all(18),
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: _onCall
                      ? WireBrakeColors.dangerLight
                      : WireBrakeColors.tealLight,
                  borderRadius: BorderRadius.circular(WbRadius.md),
                  border: Border.all(
                    color: _onCall
                        ? WireBrakeColors.danger
                        : WireBrakeColors.steel,
                    width: 2,
                  ),
                ),
                child: Text(
                  _onCall
                      ? 'You are on a call. Hang up now.'
                      : 'Good. The call has ended. Do not answer if they '
                            'call back.',
                  style: textTheme.titleLarge,
                ),
              ),
            ),
          const FamilyStatus(kind: FamilyKinds.help),
          const _Step(
            number: 1,
            title: 'Hang up, or stop typing',
            text:
                'You do not owe them a goodbye. If it is real, it will '
                'still be real in an hour.',
          ),
          _Step(
            number: 2,
            title: 'Do not pay. Do not read out a code.',
            text:
                'No real bank, police officer, or family member will mind '
                'if you wait.',
            child: BigButton(
              label: 'I already paid',
              icon: Icons.receipt_long_outlined,
              filled: false,
              onPressed: () => context.push('/recovery'),
            ),
          ),
          _Step(
            number: 3,
            title: 'Call someone you know',
            text: 'Use a number from here, not one they gave you.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final contact in contacts.take(3)) ...[
                  BigButton(
                    label: 'Call ${contact.name}',
                    icon: Icons.call_outlined,
                    onPressed: () => openDialer(context, ref, contact.phone),
                  ),
                  const SizedBox(height: 10),
                ],
                BigButton(
                  label: contacts.isEmpty
                      ? 'Add someone I trust'
                      : 'Text my family for help',
                  icon: contacts.isEmpty
                      ? Icons.person_add_outlined
                      : Icons.sms_outlined,
                  filled: false,
                  onPressed: () => context.push(
                    contacts.isEmpty ? '/family' : '/ask-family',
                  ),
                ),
                const SizedBox(height: 10),
                const CallMyBank(),
                const SizedBox(height: 10),
                BigButton(
                  label: 'Official numbers',
                  icon: Icons.phone_forwarded_outlined,
                  filled: false,
                  onPressed: () => context.push('/official'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'If anyone is in danger, call 911.',
            style: textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          if (!context.canPop())
            BigButton(
              label: 'Open WireBrake',
              icon: Icons.home_outlined,
              filled: false,
              onPressed: () => context.go('/'),
            ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.title,
    required this.text,
    this.child,
  });

  final int number;
  final String title;
  final String text;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StepNumber(number),
                const SizedBox(width: 12),
                Expanded(child: Text(title, style: textTheme.headlineSmall)),
              ],
            ),
            const SizedBox(height: 8),
            Text(text, style: textTheme.bodyLarge),
            if (child != null) ...[const SizedBox(height: 14), child!],
          ],
        ),
      ),
    );
  }
}
