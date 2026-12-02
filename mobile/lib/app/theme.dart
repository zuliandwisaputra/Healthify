import 'package:flutter/material.dart';

/// Warna brand Healthify dari `design-system/healthify/MASTER.md`
/// (skill ui-ux-pro-max, kategori "Healthcare App").
///
/// Warna brand asli kontrasnya hanya ~3.7:1 terhadap putih, jadi
/// **hanya untuk elemen grafis** (ring progres, grafik, ikon besar).
/// Untuk teks/tombol pakai warna dari [ColorScheme] (sudah lolos 4.5:1).
abstract final class AppColors {
  static const brandCyan = Color(0xFF0891B2);
  static const brandGreen = Color(0xFF059669);
  static const brandCyanDark = Color(0xFF22D3EE);
  static const brandGreenDark = Color(0xFF34D399);

  static const _lightBackground = Color(0xFFECFEFF);
  static const _darkBackground = Color(0xFF0F172A);

  /// Skema terang. Rasio kontras dicek di test/app/theme_test.dart.
  static const light = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF0E7490),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFCFFAFE),
    onPrimaryContainer: Color(0xFF164E63),
    secondary: Color(0xFF22D3EE),
    onSecondary: Color(0xFF0F172A),
    secondaryContainer: Color(0xFFCFFAFE),
    onSecondaryContainer: Color(0xFF164E63),
    tertiary: Color(0xFF047857),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFD1FAE5),
    onTertiaryContainer: Color(0xFF064E3B),
    error: Color(0xFFDC2626),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFEE2E2),
    onErrorContainer: Color(0xFF7F1D1D),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF164E63),
    onSurfaceVariant: Color(0xFF475569),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF5FDFF),
    surfaceContainer: Color(0xFFE8F1F6),
    surfaceContainerHigh: Color(0xFFE0EEF4),
    surfaceContainerHighest: Color(0xFFD7E8F0),
    outline: Color(0xFF64748B),
    outlineVariant: Color(0xFFA5F3FC),
  );

  /// Skema gelap (slate + cyan/emerald terang).
  static const dark = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF22D3EE),
    onPrimary: Color(0xFF0F172A),
    primaryContainer: Color(0xFF164E63),
    onPrimaryContainer: Color(0xFFCFFAFE),
    secondary: Color(0xFF67E8F9),
    onSecondary: Color(0xFF0F172A),
    secondaryContainer: Color(0xFF155E75),
    onSecondaryContainer: Color(0xFFCFFAFE),
    tertiary: Color(0xFF34D399),
    onTertiary: Color(0xFF0F172A),
    tertiaryContainer: Color(0xFF065F46),
    onTertiaryContainer: Color(0xFFD1FAE5),
    error: Color(0xFFF87171),
    onError: Color(0xFF0F172A),
    errorContainer: Color(0xFF7F1D1D),
    onErrorContainer: Color(0xFFFEE2E2),
    surface: Color(0xFF1E293B),
    onSurface: Color(0xFFE2E8F0),
    onSurfaceVariant: Color(0xFF94A3B8),
    surfaceContainerLowest: Color(0xFF0F172A),
    surfaceContainerLow: Color(0xFF1A2436),
    surfaceContainer: Color(0xFF1E293B),
    surfaceContainerHigh: Color(0xFF273449),
    surfaceContainerHighest: Color(0xFF334155),
    outline: Color(0xFF64748B),
    outlineVariant: Color(0xFF334155),
  );
}

/// Tema Material 3 Healthify (gaya "Accessible & Ethical").
abstract final class AppTheme {
  static const fontFamily = 'AtkinsonHyperlegible';

  /// Target sentuh minimal 48 dp (PRD bagian 9, ramah orang tua).
  static const minTouchTarget = 48.0;
  static const radius = 16.0;

  static ThemeData get light =>
      _build(AppColors.light, AppColors._lightBackground);

  static ThemeData get dark =>
      _build(AppColors.dark, AppColors._darkBackground);

  static ThemeData _build(ColorScheme scheme, Color background) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
    );
    const buttonSize = Size(64, minTouchTarget);
    const buttonPadding = EdgeInsets.symmetric(horizontal: 24, vertical: 12);
    const buttonText = TextStyle(
      fontFamily: fontFamily,
      fontSize: 16,
      fontWeight: FontWeight.w700,
    );

    return ThemeData(
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: background,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      textTheme: _textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: shape.copyWith(side: BorderSide(color: scheme.outlineVariant)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonSize,
          padding: buttonPadding,
          textStyle: buttonText,
          shape: shape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonSize,
          padding: buttonPadding,
          textStyle: buttonText,
          shape: shape,
          side: BorderSide(color: scheme.outline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: buttonSize,
          textStyle: buttonText,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outline),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.secondaryContainer,
        height: 72,
        labelTextStyle: const WidgetStatePropertyAll(
          TextStyle(fontFamily: fontFamily, fontSize: 13),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Skala: display 40, headline 28, title 20, body 16, label 14.
  static const _textTheme = TextTheme(
    displaySmall: TextStyle(fontSize: 40, fontWeight: FontWeight.w700),
    headlineMedium: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
    headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
    titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
    titleMedium: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
    bodyLarge: TextStyle(fontSize: 18, height: 1.5),
    bodyMedium: TextStyle(fontSize: 16, height: 1.5),
    bodySmall: TextStyle(fontSize: 14, height: 1.4),
    labelLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    labelMedium: TextStyle(fontSize: 14),
  );
}
