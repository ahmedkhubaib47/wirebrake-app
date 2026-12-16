import 'package:flutter/material.dart';

import '../core/widgets/common.dart';

/// Material 3 theme: deep navy and teal, calm and trustworthy. Amber and
/// red appear only for risk. Elder mode raises contrast, text size (via
/// the text scaler in app.dart) and touch targets to at least 56dp.
ThemeData buildTheme({required bool elderMode}) {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: WireBrakeColors.teal,
        brightness: Brightness.light,
      ).copyWith(
        primary: WireBrakeColors.teal,
        onPrimary: Colors.white,
        secondary: WireBrakeColors.navy,
        surface: elderMode ? Colors.white : null,
        onSurface: elderMode ? Colors.black : WireBrakeColors.navy,
        error: WireBrakeColors.danger,
      );

  final minTarget = elderMode ? 56.0 : 48.0;
  final baseText = elderMode ? 19.0 : 17.0;

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: elderMode ? Colors.white : const Color(0xFFF6F8F8),
    appBarTheme: const AppBarTheme(
      backgroundColor: WireBrakeColors.navy,
      foregroundColor: Colors.white,
      centerTitle: false,
    ),
    textTheme: TextTheme(
      headlineMedium: TextStyle(
        fontSize: baseText + 11,
        fontWeight: FontWeight.bold,
        color: WireBrakeColors.navy,
        height: 1.25,
      ),
      titleLarge: TextStyle(
        fontSize: baseText + 4,
        fontWeight: FontWeight.bold,
        color: WireBrakeColors.navy,
        height: 1.3,
      ),
      titleMedium: TextStyle(
        fontSize: baseText + 1,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      bodyLarge: TextStyle(fontSize: baseText, height: 1.45),
      bodyMedium: TextStyle(fontSize: baseText - 1, height: 1.45),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: Size(64, minTarget),
        textStyle: TextStyle(
          fontSize: baseText + 1,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: Size(64, minTarget),
        textStyle: TextStyle(
          fontSize: baseText + 1,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    listTileTheme: ListTileThemeData(
      minTileHeight: minTarget,
      titleTextStyle: TextStyle(fontSize: baseText, height: 1.35),
      subtitleTextStyle: TextStyle(fontSize: baseText - 2, height: 1.35),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? Colors.white : null,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: elderMode
              ? Colors.black54
              : WireBrakeColors.teal.withValues(alpha: 0.25),
          width: elderMode ? 1.5 : 1,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      contentPadding: const EdgeInsets.all(16),
    ),
  );
}
