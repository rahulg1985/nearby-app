import 'package:flutter/material.dart';

/// Design tokens (§14.1). One violet accent (matching the approved mockups),
/// dark mode from day one, system font so Dynamic Type works natively.
/// Tokens live here so a rename/rebrand is a token change, not a rewrite.
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.accent,
    required this.accentPressed,
    required this.surface,
    required this.surfaceMuted,
    required this.textSecondary,
    required this.success,
    required this.warning,
    required this.danger,
  });

  final Color accent;
  final Color accentPressed;
  final Color surface;
  final Color surfaceMuted;
  final Color textSecondary;
  final Color success;
  final Color warning;
  final Color danger;

  static const dark = AppTokens(
    accent: Color(0xFF7C5CFF),
    accentPressed: Color(0xFF6647E0),
    surface: Color(0xFF1A1A21),
    surfaceMuted: Color(0xFF23232C),
    textSecondary: Color(0xFFA3A3AE),
    success: Color(0xFF1F9D66),
    warning: Color(0xFFE8A13A),
    danger: Color(0xFFD64545),
  );

  static const light = AppTokens(
    accent: Color(0xFF6A4AE0),
    accentPressed: Color(0xFF573BC0),
    surface: Color(0xFFF6F6F8),
    surfaceMuted: Color(0xFFECECF1),
    textSecondary: Color(0xFF6B6B76),
    success: Color(0xFF1F9D66),
    warning: Color(0xFFE8A13A),
    danger: Color(0xFFD64545),
  );

  @override
  AppTokens copyWith() => this;

  @override
  AppTokens lerp(AppTokens? other, double t) => t < 0.5 ? this : (other ?? this);
}

extension TokensX on BuildContext {
  AppTokens get tokens => Theme.of(this).extension<AppTokens>()!;
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final tokens = dark ? AppTokens.dark : AppTokens.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: tokens.accent,
    brightness: brightness,
  ).copyWith(
    primary: tokens.accent,
    surface: dark ? const Color(0xFF0E0E12) : Colors.white,
    onSurface: dark ? const Color(0xFFF4F4F7) : const Color(0xFF14141A),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    extensions: [tokens],
    textTheme: const TextTheme(
      displaySmall: TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
      titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
      titleMedium: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      bodyMedium: TextStyle(fontSize: 15),
      bodySmall: TextStyle(fontSize: 13),
      labelSmall: TextStyle(
          fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.8),
    ),
    cardTheme: CardThemeData(
      color: tokens.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
            color: dark ? const Color(0xFF26262F) : const Color(0xFFE4E4EA)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: tokens.accent,
        foregroundColor: Colors.white,
        minimumSize: const Size(44, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: tokens.surfaceMuted,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: tokens.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    ),
  );
}
