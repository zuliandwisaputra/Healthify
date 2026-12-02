import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/app/theme.dart';

/// Rasio kontras WCAG 2.x.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  // Mengunci keputusan design-system/healthify/MASTER.md:
  // teks >= 4.5:1, elemen grafis >= 3:1.
  for (final (name, scheme) in [
    ('terang', AppColors.light),
    ('gelap', AppColors.dark),
  ]) {
    group('kontras tema $name', () {
      final textPairs = <String, (Color, Color)>{
        'onPrimary/primary': (scheme.onPrimary, scheme.primary),
        'onSecondary/secondary': (scheme.onSecondary, scheme.secondary),
        'onTertiary/tertiary': (scheme.onTertiary, scheme.tertiary),
        'onError/error': (scheme.onError, scheme.error),
        'onSurface/surface': (scheme.onSurface, scheme.surface),
        'onSurfaceVariant/surface': (scheme.onSurfaceVariant, scheme.surface),
        'primary/surface (teks tautan)': (scheme.primary, scheme.surface),
        'onPrimaryContainer/primaryContainer': (
          scheme.onPrimaryContainer,
          scheme.primaryContainer,
        ),
        'onSecondaryContainer/secondaryContainer': (
          scheme.onSecondaryContainer,
          scheme.secondaryContainer,
        ),
        'onTertiaryContainer/tertiaryContainer': (
          scheme.onTertiaryContainer,
          scheme.tertiaryContainer,
        ),
        'onErrorContainer/errorContainer': (
          scheme.onErrorContainer,
          scheme.errorContainer,
        ),
      };

      textPairs.forEach((label, pair) {
        test('$label >= 4.5:1', () {
          expect(_contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5));
        });
      });
    });
  }

  test('warna brand untuk grafik >= 3:1 terhadap permukaan', () {
    expect(
      _contrast(AppColors.brandCyan, AppColors.light.surface),
      greaterThanOrEqualTo(3),
    );
    expect(
      _contrast(AppColors.brandGreen, AppColors.light.surface),
      greaterThanOrEqualTo(3),
    );
    expect(
      _contrast(AppColors.brandCyanDark, AppColors.dark.surface),
      greaterThanOrEqualTo(3),
    );
    expect(
      _contrast(AppColors.brandGreenDark, AppColors.dark.surface),
      greaterThanOrEqualTo(3),
    );
  });

  test('tombol memakai tinggi minimal 48 dp', () {
    final style = AppTheme.light.filledButtonTheme.style!;
    final size = style.minimumSize!.resolve(<WidgetState>{})!;
    expect(size.height, greaterThanOrEqualTo(AppTheme.minTouchTarget));
  });
}
