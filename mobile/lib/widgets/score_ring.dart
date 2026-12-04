import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme.dart';

/// Ring progres bergradasi & beranimasi (skill flutter-animations: animasi
/// implisit TweenAnimationBuilder, dilewati saat "kurangi animasi" aktif).
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    required this.colors,
    required this.size,
    required this.strokeWidth,
    this.child,
    this.fromZero = false,
    this.duration = const Duration(milliseconds: 900),
    this.trackColor,
  });

  /// Warna jalur ring; default jalur netral tema.
  final Color? trackColor;

  /// 0.0 – 1.0
  final double value;

  /// true: saat pertama tampil ring tumbuh dari 0 (dipakai di Login).
  final bool fromZero;
  final Duration duration;

  /// Satu warna (polos) atau dua warna (gradasi sepanjang ring).
  final List<Color> colors;
  final double size;
  final double strokeWidth;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final track = trackColor ?? AppPalette.of(context).track;
    return TweenAnimationBuilder<double>(
      tween: Tween(
        begin: fromZero && !reduceMotion ? 0 : null,
        end: value.clamp(0, 1).toDouble(),
      ),
      duration: reduceMotion ? Duration.zero : duration,
      curve: Curves.easeOutCubic,
      builder: (context, animated, child) => CustomPaint(
        size: Size.square(size),
        painter: _RingPainter(
          value: animated,
          colors: colors,
          track: track,
          strokeWidth: strokeWidth,
        ),
        child: child,
      ),
      child: SizedBox.square(
        dimension: size,
        child: Center(child: child),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.value,
    required this.colors,
    required this.track,
    required this.strokeWidth,
  });

  final double value;
  final List<Color> colors;
  final Color track;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(strokeWidth / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arcRect, 0, math.pi * 2, false, base..color = track);
    if (value <= 0) return;

    final sweep = math.pi * 2 * value;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    if (colors.length == 1) {
      paint.color = colors.single;
    } else {
      // Gradasi mengikuti panjang busur, dimulai dari jam 12. Digeser
      // selebar ujung bulat agar ujung awal tidak memakai warna akhir.
      final cap = (strokeWidth / 2) / (arcRect.width / 2);
      paint.shader = SweepGradient(
        colors: colors,
        endAngle: math.min(sweep + cap * 2, math.pi * 2),
        transform: GradientRotation(-math.pi / 2 - cap),
      ).createShader(rect);
    }
    canvas.drawArc(arcRect, -math.pi / 2, sweep, false, paint);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.colors != colors || old.track != track;
}

/// Ring besar Skor Sehat 0–100 di header hijau Beranda: ring lime di atas
/// jalur putih transparan, angka putih.
class ScoreRing extends StatelessWidget {
  const ScoreRing({
    super.key,
    required this.score,
    required this.label,
    this.size = 130,
  });

  final int score;
  final String label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Semantics(
      label: 'Skor Sehat hari ini $score dari 100, $label',
      excludeSemantics: true,
      child: ProgressRing(
        value: score / 100,
        colors: [p.lime],
        trackColor: Colors.white.withValues(alpha: 0.14),
        size: size,
        strokeWidth: size * 0.11,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$score',
              style: theme.textTheme.displayLarge?.copyWith(
                fontSize: size * 0.32,
                color: p.onHeader,
                height: 1,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              'dari 100',
              style: theme.textTheme.labelSmall?.copyWith(color: p.onHeader2),
            ),
          ],
        ),
      ),
    );
  }
}
