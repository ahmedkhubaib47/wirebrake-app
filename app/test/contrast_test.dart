import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wirebrake/app/theme.dart';
import 'package:wirebrake/core/widgets/common.dart';

/// WCAG contrast ratio between two colors.
double contrastRatio(Color a, Color b) {
  double luminance(Color c) {
    double channel(double v) => v <= 0.03928
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * channel(c.r) +
        0.7152 * channel(c.g) +
        0.0722 * channel(c.b);
  }

  final la = luminance(a);
  final lb = luminance(b);
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('contrast: no white-on-white, AA text in both modes', () {
    for (final elder in [false, true]) {
      final mode = elder ? 'elder' : 'standard';
      final theme = buildTheme(elderMode: elder);
      final bg = theme.scaffoldBackgroundColor;
      final card = theme.cardTheme.color!;

      test('$mode: every text style is explicit and AA on bg and card', () {
        final styles = <String, TextStyle?>{
          'displaySmall': theme.textTheme.displaySmall,
          'headlineMedium': theme.textTheme.headlineMedium,
          'headlineSmall': theme.textTheme.headlineSmall,
          'titleLarge': theme.textTheme.titleLarge,
          'titleMedium': theme.textTheme.titleMedium,
          'titleSmall': theme.textTheme.titleSmall,
          'bodyLarge': theme.textTheme.bodyLarge,
          'bodyMedium': theme.textTheme.bodyMedium,
          'bodySmall': theme.textTheme.bodySmall,
          'labelLarge': theme.textTheme.labelLarge,
          'labelMedium': theme.textTheme.labelMedium,
          'labelSmall': theme.textTheme.labelSmall,
        };
        for (final entry in styles.entries) {
          final color = entry.value?.color;
          expect(color, isNotNull, reason: '$mode ${entry.key} has no color');
          expect(
            contrastRatio(color!, bg),
            greaterThanOrEqualTo(4.5),
            reason: '$mode ${entry.key} on scaffold',
          );
          expect(
            contrastRatio(color, card),
            greaterThanOrEqualTo(4.5),
            reason: '$mode ${entry.key} on card',
          );
        }
      });

      test('$mode: component foregrounds are AA on their backgrounds', () {
        final scheme = theme.colorScheme;
        final pairs = <String, (Color, Color)>{
          'onPrimary/primary': (scheme.onPrimary, scheme.primary),
          'onSurface/surface': (scheme.onSurface, scheme.surface),
          'onSurfaceVariant/surface': (scheme.onSurfaceVariant, scheme.surface),
          'appBar fg/bg': (
            theme.appBarTheme.foregroundColor!,
            theme.appBarTheme.backgroundColor!,
          ),
          'input label/fill': (
            theme.inputDecorationTheme.labelStyle!.color!,
            theme.inputDecorationTheme.fillColor!,
          ),
          'input hint/fill': (
            theme.inputDecorationTheme.hintStyle!.color!,
            theme.inputDecorationTheme.fillColor!,
          ),
          'listTile title/card': (
            theme.listTileTheme.titleTextStyle!.color!,
            card,
          ),
          'listTile subtitle/card': (
            theme.listTileTheme.subtitleTextStyle!.color!,
            card,
          ),
          'dialog content/bg': (
            theme.dialogTheme.contentTextStyle!.color!,
            theme.dialogTheme.backgroundColor!,
          ),
          'snackBar content/bg': (
            theme.snackBarTheme.contentTextStyle!.color!,
            theme.snackBarTheme.backgroundColor!,
          ),
          'evidence text/amber tint': (
            WireBrakeColors.textPrimary,
            WireBrakeColors.amberLight,
          ),
          'risk danger text/tint': (
            WireBrakeColors.danger,
            WireBrakeColors.dangerLight,
          ),
          'risk amber text/tint': (
            WireBrakeColors.amber,
            WireBrakeColors.amberLight,
          ),
          'risk safe text/tint': (
            WireBrakeColors.safe,
            WireBrakeColors.safeLight,
          ),
          // v0.4 audit pairs: verdict states and filled/accent
          // surfaces that the theme-level pairs above do not cover.
          "can't-tell label/surfaceHigh": (
            WireBrakeColors.textSecondary,
            WireBrakeColors.surfaceHigh,
          ),
          "can't-tell headline/surfaceHigh": (
            WireBrakeColors.textPrimary,
            WireBrakeColors.surfaceHigh,
          ),
          'white/brakeDeep filled tile': (
            Colors.white,
            WireBrakeColors.brakeDeep,
          ),
          'steel/tealLight accent': (
            WireBrakeColors.steel,
            WireBrakeColors.tealLight,
          ),
          'evidence text/amber tint (elder)': (
            WireBrakeColors.textPrimary,
            WireBrakeColors.amberLight,
          ),
        };
        for (final entry in pairs.entries) {
          expect(
            contrastRatio(entry.value.$1, entry.value.$2),
            greaterThanOrEqualTo(4.5),
            reason: '$mode ${entry.key}',
          );
        }
      });
    }
  });

  testWidgets('home renders at 1.3x text scale without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(elderMode: true),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: Scaffold(
          body: ListView(
            children: [
              SectionCard(
                title: 'Family safe word',
                icon: Icons.key_outlined,
                child: Text('Your safe word is set up.'),
              ),
              EvidenceQuote(text: 'pay with a gift card now'),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
