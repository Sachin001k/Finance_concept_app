import 'package:flutter/material.dart';

/// EconPlay's look: friendly teal (money/growth) with a warm amber accent.
///
/// Material 3 builds the whole colour palette from one "seed" colour, in both
/// light and dark mode, with readable contrast built in.
class AppTheme {
  const AppTheme._();

  static const Color seed = Color(0xFF0F766E); // teal
  static const Color accent = Color(0xFFF59E0B); // amber

  /// Colours for win / lose results. Always shown with an icon and a word too,
  /// because colour must never be the only signal.
  static const Color win = Color(0xFF15803D);
  static const Color lose = Color(0xFFB91C1C);

  /// Gold for coins and rewards.
  static const Color coin = Color(0xFFF59E0B);

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness, tertiary: accent);
    final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        shape: rounded,
        margin: EdgeInsets.zero,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52), // ≥ 48 dp tap target
          shape: rounded,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size(64, 52), shape: rounded),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }
}

/// Money is shown with ₹ and no decimals (DESIGN.md §9.3).
String formatRupees(double value) => '₹${value.round()}';

/// Percentages are shown to one decimal place.
String formatPercent(double value) => '${value.toStringAsFixed(1)}%';
