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

/// "Help me now": one page for the worst minute. What to do is said first,
/// and nothing has to be answered. No account, checker, saved number or
/// internet is needed. Opened from home, the home screen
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
                      ? 'You are on a call. Hang up if it is safe.'
                      : 'The call has ended. You don’t have to answer if '
                            'they call back.',
                  style: textTheme.titleLarge,
                ),
              ),
            ),
          Text(
            'End the call if you can. Keep your money where it is. Check '
            'with someone you choose.',
            style: textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          for (final (i, (icon, label, route)) in const [
            (
              Icons.request_page_outlined,
              'They want more money',
              '/more-money',
            ),
            (Icons.receipt_long_outlined, 'I already paid', '/paid'),
            (Icons.badge_outlined, 'Show bank staff', '/teller'),
            (Icons.account_balance_outlined, 'Contact my bank', '/contact'),
            (Icons.people_outline, 'Ask someone I trust', '/ask-family'),
          ].indexed) ...[
            if (i > 0) const SizedBox(height: 10),
            BigButton(
              label: label,
              icon: icon,
              filled: i == 0,
              onPressed: () => context.push(route),
            ),
          ],
          const FamilyStatus(kind: FamilyKinds.help),
          if (contacts.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text('People you saved', style: textTheme.titleLarge),
            const SizedBox(height: 10),
            for (final contact in contacts.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: BigButton(
                  label: 'Call ${contact.name}',
                  icon: Icons.call_outlined,
                  filled: false,
                  onPressed: () => openDialer(context, ref, contact.phone),
                ),
              ),
          ],
          const SizedBox(height: 10),
          BigButton(
            label: 'Official numbers',
            icon: Icons.phone_forwarded_outlined,
            filled: false,
            onPressed: () => context.push('/official'),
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
