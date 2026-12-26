import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/services/family_link.dart';
import '../core/services/share_intake.dart';
import '../features/cases/case_book.dart';
import '../features/checker/verdict_screen.dart';
import '../features/family_live/family_status.dart';
import '../features/family_live/family_store.dart';
import 'providers.dart';
import 'router.dart';
import 'theme.dart';

class WireBrakeApp extends ConsumerStatefulWidget {
  const WireBrakeApp({super.key});

  @override
  ConsumerState<WireBrakeApp> createState() => _WireBrakeAppState();
}

class _WireBrakeAppState extends ConsumerState<WireBrakeApp> {
  late final GoRouter _router;
  final ShareIntake _shareIntake = ShareIntake();
  late final _device = ref.read(deviceServiceProvider);

  @override
  void initState() {
    super.initState();
    _router = buildRouter();
    // Never delays the first screen, and never fails out loud.
    unawaited(ref.read(safetyPackProvider.notifier).start());
    unawaited(ref.read(caseBookProvider.notifier).start());
    // Family alerts: nothing happens until a phone is linked.
    unawaited(ref.read(familyLiveProvider.notifier).start());
    // The home screen button or tile was tapped while the app was open.
    _device.onOpenRoute(_openRoute);
    // Keep the original task under the incoming review. Never put text in a URL.
    _shareIntake.onSharedText(_openCheckerWith);
    _shareIntake.initialSharedText().then((text) {
      if (text != null && text.trim().isNotEmpty) _openCheckerWith(text);
    });
  }

  void _openRoute(String route) {
    if (!mounted || _router.state.matchedLocation == route) return;
    _router.push(route);
  }

  /// An alert or answer that arrives while the app is open must be seen,
  /// whatever screen is showing.
  void _showNews(FamilyNews news) {
    final context = _router.routerDelegate.navigatorKey.currentContext;
    if (context == null) {
      // The first screen is still being built.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showNews(news);
      });
      WidgetsBinding.instance.ensureVisualUpdate();
      return;
    }
    final (link, event) = news;
    final (title, text) = familyNewsWords(link, event);
    unawaited(
      showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Text(text),
          actions: [
            FilledButton(
              onPressed: () {
                Navigator.pop(dialog);
                if (FamilyKinds.alerts.contains(event.kind)) {
                  _openRoute('/family-live');
                }
              },
              child: Text(
                FamilyKinds.alerts.contains(event.kind) ? 'Open' : 'OK',
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openCheckerWith(String text) {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final current = _router.state.extra;
      if (current is MessageDraft && current.shared) {
        final context = _router.routerDelegate.navigatorKey.currentContext;
        if (context != null) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            const SnackBar(
              content: Text(
                'Finish reviewing the open message, then share again.',
              ),
            ),
          );
        }
        return;
      }
      _router.push(
        '/checker',
        extra: MessageDraft(
          text: text,
          shared: true,
          previous: current is VerdictArgs ? current : null,
        ),
      );
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    _shareIntake.dispose();
    _device.onOpenRoute(null);
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    ref.listen(familyLiveProvider.select((s) => s.news), (_, news) {
      if (news != null) _showNews(news);
    });
    return MaterialApp.router(
      title: 'WireBrake',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(
        elderMode: settings.elderMode,
        reducedMotion: MediaQuery.disableAnimationsOf(context),
      ),
      routerConfig: _router,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final systemScale = media.textScaler.scale(1);
        // Elder mode: at least 1.3x text, never smaller than the system.
        final scale = settings.elderMode
            ? math.max(systemScale, 1.3)
            : systemScale;
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(scale)),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
