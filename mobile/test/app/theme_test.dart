import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/app/theme.dart';
import 'package:healthify/widgets/week_chart.dart';

/// Rasio kontras WCAG 2.x.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  // Mengunci keputusan design-system/healthify/MASTER.md (gaya "Daun"):
  // teks >= 4.5:1, elemen grafis >= 3:1.
  for (final (name, theme, p) in [
    ('terang', AppTheme.light, AppPalette.light),
    ('gelap', AppTheme.dark, AppPalette.dark),
  ]) {
    final scheme = theme.colorScheme;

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
        'onTertiaryContainer/tertiaryContainer': (
          scheme.onTertiaryContainer,
          scheme.tertiaryContainer,
        ),
        'onErrorContainer/errorContainer': (
          scheme.onErrorContainer,
          scheme.errorContainer,
        ),
        // Teks di kartu & latar krem.
        'label/card': (p.label, p.card),
        'label2/card': (p.label2, p.card),
        'label2/background': (p.label2, p.background),
        // Teks di header hijau.
        'onHeader/header': (p.onHeader, p.header.last),
        'onHeader2/header': (p.onHeader2, p.header.first),
        // Pill lime, tombol utama, tab aktif.
        'onLime/lime': (p.onLime, p.lime),
        'onButton/button': (p.onButton, p.button),
        'onSelectedPill/selectedPill': (p.onSelectedPill, p.selectedPill),
        // Warna teks tiap kategori di kartu.
        'stepsText/card': (p.stepsText, p.card),
        'waterText/card': (p.waterText, p.card),
        'sleepText/card': (p.sleepText, p.card),
        'moodText/card': (p.moodText, p.card),
        'medText/card': (p.medText, p.card),
        'greenText/card': (p.greenText, p.card),
      };

      textPairs.forEach((label, pair) {
        test('$label >= 4.5:1', () {
          expect(_contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5));
        });
      });

      // Ikon & batang progres (elemen grafis) di kartu.
      final graphics = <String, Color>{
        'steps': p.steps,
        'water': p.water,
        'sleep': p.sleep,
        'mood': p.mood,
        'med': p.med,
        'green': p.green,
      };
      graphics.forEach((label, color) {
        test('grafik $label/card >= 3:1', () {
          expect(_contrast(color, p.card), greaterThanOrEqualTo(3));
        });
      });

      // Batang grafik 7 hari: hari ini (kuat) & hari lain (redup).
      for (final metric in WeekMetric.values) {
        test('grafik 7 hari ${metric.name}/card >= 3:1', () {
          final colors = weekChartColors(p, metric);
          expect(_contrast(colors.strong, p.card), greaterThanOrEqualTo(3));
          expect(_contrast(colors.muted, p.card), greaterThanOrEqualTo(3));
        });
      }
    });
  }

  test('tombol memakai tinggi minimal 48 dp', () {
    final style = AppTheme.light.filledButtonTheme.style!;
    final size = style.minimumSize!.resolve(<WidgetState>{})!;
    expect(size.height, greaterThanOrEqualTo(AppTheme.minTouchTarget));
  });

  test('font Plus Jakarta Sans dipakai di semua gaya teks', () {
    final t = AppTheme.light.textTheme;
    for (final style in [t.displaySmall, t.titleLarge, t.bodyMedium]) {
      expect(style?.fontFamily, AppTheme.fontFamily);
    }
    expect(
      AppTheme.light.appBarTheme.titleTextStyle?.fontFamily,
      AppTheme.fontFamily,
    );
  });
}
