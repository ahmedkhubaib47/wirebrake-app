import 'package:flutter/material.dart';

import '../core/widgets/common.dart';

/// WireBrake theme: deep ink-navy dark system, signal-red primary.
///
/// Contrast rule (the white-on-white fix): every text style and every
/// component theme below carries an explicit foreground color chosen
/// against its explicit background. Nothing inherits an assumed color
/// from the platform, the seed scheme, or a parent widget.
///
/// Elder mode: pure-black background, pure-white primary text, thicker
/// borders, larger type (scaler in app.dart) and >=56dp touch targets.
ThemeData buildTheme({required bool elderMode, bool reducedMotion = false}) {
  const ink = WireBrakeColors.ink;
  const surface = WireBrakeColors.surface;
  const surfaceHigh = WireBrakeColors.surfaceHigh;
  const outline = WireBrakeColors.outline;
  final bg = elderMode ? Colors.black : ink;
  final cardBg = elderMode ? const Color(0xFF0E1420) : surface;
  final text = elderMode ? Colors.white : WireBrakeColors.textPrimary;
  final text2 = elderMode
      ? const Color(0xFFD9E2F2)
      : WireBrakeColors.textSecondary;
  final border = elderMode ? const Color(0xFF5A6E96) : outline;
  final borderWidth = elderMode ? 1.6 : 1.0;

  final scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: WireBrakeColors.brakeDeep,
    onPrimary: Colors.white,
    primaryContainer: WireBrakeColors.dangerLight,
    onPrimaryContainer: WireBrakeColors.textPrimary,
    secondary: WireBrakeColors.amber,
    onSecondary: const Color(0xFF231600),
    secondaryContainer: WireBrakeColors.amberLight,
    onSecondaryContainer: WireBrakeColors.textPrimary,
    tertiary: WireBrakeColors.steel,
    onTertiary: const Color(0xFF06182E),
    tertiaryContainer: WireBrakeColors.tealLight,
    onTertiaryContainer: WireBrakeColors.textPrimary,
    error: WireBrakeColors.danger,
    onError: const Color(0xFF2A0505),
    errorContainer: WireBrakeColors.dangerLight,
    onErrorContainer: WireBrakeColors.textPrimary,
    surface: cardBg,
    onSurface: text,
    surfaceContainerLowest: bg,
    surfaceContainerLow: cardBg,
    surfaceContainer: cardBg,
    surfaceContainerHigh: surfaceHigh,
    surfaceContainerHighest: surfaceHigh,
    onSurfaceVariant: text2,
    outline: border,
    outlineVariant: outline,
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: WireBrakeColors.textPrimary,
    onInverseSurface: ink,
    inversePrimary: WireBrakeColors.brake,
  );

  final minTarget = elderMode ? 60.0 : 54.0;
  final base = elderMode ? 19.0 : 17.0;

  TextStyle style(
    double size,
    FontWeight weight, {
    Color? color,
    double height = 1.4,
    double spacing = 0,
  }) => TextStyle(
    fontSize: size,
    fontWeight: weight,
    color: color ?? text,
    height: height,
    letterSpacing: spacing,
  );

  final textTheme = TextTheme(
    displaySmall: style(
      base + 17,
      FontWeight.w800,
      height: 1.15,
      spacing: -0.6,
    ),
    headlineMedium: style(
      base + 11,
      FontWeight.w800,
      height: 1.2,
      spacing: -0.4,
    ),
    headlineSmall: style(
      base + 7,
      FontWeight.w800,
      height: 1.25,
      spacing: -0.3,
    ),
    titleLarge: style(base + 4, FontWeight.w700, height: 1.3, spacing: -0.2),
    titleMedium: style(base + 1, FontWeight.w700, height: 1.35),
    titleSmall: style(base - 1, FontWeight.w700, height: 1.35),
    bodyLarge: style(base, FontWeight.w400, height: 1.5),
    bodyMedium: style(base - 1.5, FontWeight.w400, color: text2, height: 1.5),
    bodySmall: style(base - 3, FontWeight.w400, color: text2, height: 1.45),
    labelLarge: style(base, FontWeight.w700, height: 1.3),
    labelMedium: style(base - 2, FontWeight.w700, color: text2, height: 1.3),
    labelSmall: style(base - 3.5, FontWeight.w700, color: text2, height: 1.3),
  );

  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(WbRadius.md),
  );

  return ThemeData(
    useMaterial3: true,
    // Respect the system reduced-motion setting: no page-transition
    // animation when the user asked the OS to disable animations.
    pageTransitionsTheme: reducedMotion
        ? const PageTransitionsTheme(
            builders: {
              TargetPlatform.android: _NoAnimationPageTransitionsBuilder(),
              TargetPlatform.iOS: _NoAnimationPageTransitionsBuilder(),
              TargetPlatform.macOS: _NoAnimationPageTransitionsBuilder(),
              TargetPlatform.windows: _NoAnimationPageTransitionsBuilder(),
              TargetPlatform.linux: _NoAnimationPageTransitionsBuilder(),
              TargetPlatform.fuchsia: _NoAnimationPageTransitionsBuilder(),
            },
          )
        : null,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    canvasColor: bg,
    cardColor: cardBg,
    dividerColor: border,
    textTheme: textTheme,
    primaryTextTheme: textTheme,
    iconTheme: IconThemeData(color: text, size: 24),
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      foregroundColor: text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: style(base + 3, FontWeight.w800, spacing: -0.3),
      iconTheme: IconThemeData(color: text, size: 26),
      actionsIconTheme: IconThemeData(color: text, size: 26),
      shape: Border(
        bottom: BorderSide(color: border, width: borderWidth),
      ),
    ),
    cardTheme: CardThemeData(
      color: cardBg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(WbRadius.lg),
        side: BorderSide(color: border, width: borderWidth),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: WireBrakeColors.brakeDeep,
        foregroundColor: Colors.white,
        disabledBackgroundColor: surfaceHigh,
        disabledForegroundColor: text2,
        minimumSize: Size(64, minTarget),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        textStyle: style(base + 1, FontWeight.w700, color: Colors.white),
        shape: buttonShape,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: cardBg,
        foregroundColor: text,
        disabledForegroundColor: text2,
        minimumSize: Size(64, minTarget),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        textStyle: style(base + 1, FontWeight.w700),
        side: BorderSide(color: border, width: elderMode ? 1.8 : 1.4),
        shape: buttonShape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: WireBrakeColors.steel,
        minimumSize: Size(48, elderMode ? 56 : 48),
        textStyle: style(base, FontWeight.w700, color: WireBrakeColors.steel),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(WbRadius.sm),
        ),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: cardBg,
        foregroundColor: text2,
        selectedBackgroundColor: WireBrakeColors.brakeDeep,
        selectedForegroundColor: Colors.white,
        disabledForegroundColor: text2,
        side: BorderSide(color: border, width: borderWidth),
        textStyle: style(base - 1, FontWeight.w700),
        minimumSize: Size(64, elderMode ? 60 : 52),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(WbRadius.md),
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: cardBg,
      selectedColor: WireBrakeColors.brakeDeep,
      disabledColor: surfaceHigh,
      labelStyle: style(base - 1, FontWeight.w600),
      secondaryLabelStyle: style(
        base - 1,
        FontWeight.w700,
        color: Colors.white,
      ),
      side: BorderSide(color: border, width: borderWidth),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      checkmarkColor: Colors.white,
      iconTheme: IconThemeData(color: text, size: 20),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: WireBrakeColors.steel,
      textColor: text,
      tileColor: Colors.transparent,
      selectedTileColor: surfaceHigh,
      minTileHeight: elderMode ? 64 : 56,
      titleTextStyle: style(base, FontWeight.w600, height: 1.35),
      subtitleTextStyle: style(
        base - 2,
        FontWeight.w400,
        color: text2,
        height: 1.4,
      ),
      leadingAndTrailingTextStyle: style(
        base - 2,
        FontWeight.w600,
        color: text2,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(WbRadius.md),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cardBg,
      labelStyle: style(base, FontWeight.w600, color: text2),
      floatingLabelStyle: style(
        base - 1,
        FontWeight.w700,
        color: WireBrakeColors.steel,
      ),
      hintStyle: style(base, FontWeight.w400, color: text2),
      helperStyle: style(base - 2.5, FontWeight.w400, color: text2),
      errorStyle: style(
        base - 2,
        FontWeight.w600,
        color: WireBrakeColors.danger,
      ),
      prefixStyle: style(base, FontWeight.w600),
      suffixStyle: style(base, FontWeight.w600, color: text2),
      contentPadding: const EdgeInsets.all(18),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(WbRadius.md),
        borderSide: BorderSide(color: border, width: borderWidth),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(WbRadius.md),
        borderSide: BorderSide(color: border, width: borderWidth),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(WbRadius.md),
        borderSide: const BorderSide(color: WireBrakeColors.steel, width: 2.2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(WbRadius.md),
        borderSide: const BorderSide(color: WireBrakeColors.danger, width: 1.8),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(WbRadius.md),
        borderSide: const BorderSide(color: WireBrakeColors.danger, width: 2.2),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? Colors.white : text2,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? WireBrakeColors.brakeDeep
            : surfaceHigh,
      ),
      trackOutlineColor: WidgetStateProperty.all(border),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? WireBrakeColors.brakeDeep
            : Colors.transparent,
      ),
      checkColor: WidgetStateProperty.all(Colors.white),
      side: BorderSide(color: text2, width: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? WireBrakeColors.brake
            : text2,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: cardBg,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: style(base + 3, FontWeight.w800),
      contentTextStyle: style(base, FontWeight.w400, height: 1.5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(WbRadius.lg),
        side: BorderSide(color: border, width: borderWidth),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: cardBg,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(WbRadius.lg)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: surfaceHigh,
      contentTextStyle: style(base - 1, FontWeight.w600),
      actionTextColor: WireBrakeColors.amber,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(WbRadius.md),
        side: BorderSide(color: border),
      ),
      behavior: SnackBarBehavior.floating,
    ),
    expansionTileTheme: ExpansionTileThemeData(
      backgroundColor: Colors.transparent,
      collapsedBackgroundColor: Colors.transparent,
      textColor: text,
      collapsedTextColor: text,
      iconColor: WireBrakeColors.steel,
      collapsedIconColor: text2,
      shape: const Border(),
      collapsedShape: const Border(),
    ),
    dividerTheme: DividerThemeData(color: border, thickness: borderWidth),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: WireBrakeColors.brake,
      linearTrackColor: surfaceHigh,
      circularTrackColor: surfaceHigh,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: surfaceHigh,
        borderRadius: BorderRadius.circular(WbRadius.sm),
        border: Border.all(color: border),
      ),
      textStyle: style(base - 2, FontWeight.w600),
    ),
  );
}

class _NoAnimationPageTransitionsBuilder extends PageTransitionsBuilder {
  const _NoAnimationPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
