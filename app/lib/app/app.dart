import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/services/share_intake.dart';
import '../features/checker/verdict_screen.dart';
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
