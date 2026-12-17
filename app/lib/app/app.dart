import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/services/share_intake.dart';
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

  @override
  void initState() {
    super.initState();
    _router = buildRouter();
    // Text shared in from another app goes straight to the checker.
    _shareIntake.onSharedText(_openCheckerWith);
    _shareIntake.initialSharedText().then((text) {
      if (text != null && text.trim().isNotEmpty) _openCheckerWith(text);
    });
  }

  void _openCheckerWith(String text) {
    _router.go('/checker?text=${Uri.encodeQueryComponent(text)}');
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
