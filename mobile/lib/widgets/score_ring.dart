import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme.dart';

/// Warna progres per tingkat skor. Selalu disertai angka & label teks,
/// karena warna saja tidak cukup (skill ui-ux-pro-max, aksesibilitas).
Color scoreColor(BuildContext context, int score) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return switch (score) {
    >= 70 => dark ? AppColors.brandGreenDark : AppColors.brandGreen,
    >= 40 => dark ? AppColors.brandCyanDark : AppColors.brandCyan,
    _ => dark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
  };
}

/// Ring progres beranimasi (skill flutter-animations: animasi implisit
/// TweenAnimationBuilder, dilewati saat "kurangi animasi" aktif).
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    required this.color,
    required this.size,
    required this.strokeWidth,
    this.child,
  });

  /// 0.0 – 1.0
  final double value;
  final Color color;
  final double size;
  final double strokeWidth;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final track = Theme.of(context).colorScheme.surfaceContainerHighest;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.clamp(0, 1).toDouble()),
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, animated, child) => CustomPaint(
        size: Size.square(size),
        painter: _RingPainter(
          value: animated,
          color: color,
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
    required this.color,
    required this.track,
    required this.strokeWidth,
  });

  final double value;
  final Color color;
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
    if (value > 0) {
      canvas.drawArc(
        arcRect,
        -math.pi / 2,
        math.pi * 2 * value,
        false,
        base..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.track != track;
}

/// Ring besar Skor Sehat 0–100 di Beranda.
class ScoreRing extends StatelessWidget {
  const ScoreRing({super.key, required this.score, required this.label});

  final int score;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: 'Skor Sehat hari ini $score dari 100, $label',
      excludeSemantics: true,
      child: ProgressRing(
        value: score / 100,
        color: scoreColor(context, score),
        size: 168,
        strokeWidth: 16,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$score', style: theme.textTheme.displaySmall),
            Text(
              'dari 100',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ring kecil per metrik (langkah, air, tidur, mood, obat).
class MetricRing extends StatelessWidget {
  const MetricRing({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.progress,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final double progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = progress >= 1
        ? scoreColor(context, 100)
        : scoreColor(context, 50);
    return Semantics(
      button: onTap != null,
      label: '$label: $value',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ProgressRing(
                value: progress,
                color: color,
                size: 64,
                strokeWidth: 7,
                child: Icon(icon, color: theme.colorScheme.primary),
              ),
              const SizedBox(height: 6),
              Text(label, style: theme.textTheme.labelMedium),
              Text(
                value,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
