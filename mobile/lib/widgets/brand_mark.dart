import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme.dart';

/// Logo Healthify: tiga lingkaran lime yang saling bertumpuk di atas ubin
/// hijau hutan, lambang "Health Circle" (kamu & orang tersayang). Digambar
/// sendiri tanpa aset gambar, jadi tajam di semua ukuran.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 80, this.shadow = true});

  final double size;
  final bool shadow;

  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2A6B53), Color(0xFF17493A)],
  );

  static const lime = Color(0xFFD9F99D);

  @override
  Widget build(BuildContext context) {
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(size * 0.27),
    );
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: shape,
          gradient: gradient,
          shadows: shadow
              ? [
                  BoxShadow(
                    color: const Color(0xFF0F3D2E).withValues(alpha: 0.35),
                    blurRadius: size * 0.4,
                    spreadRadius: -size * 0.14,
                    offset: Offset(0, size * 0.16),
                  ),
                ]
              : null,
        ),
        child: CustomPaint(
          size: Size.square(size),
          painter: BloomPainter(shape: shape, color: lime),
        ),
      ),
    );
  }
}

/// Tiga lingkaran transparan; bagian yang bertumpuk tampak lebih pekat.
/// Juga dipakai untuk ikon peluncur Android.
class BloomPainter extends CustomPainter {
  const BloomPainter({this.shape, this.scale = 1, this.color = Colors.white});

  /// Warna lingkaran (putih di atas ubin hijau, hijau tua di atas lime).
  final Color color;

  /// Bentuk ubin untuk garis tepi kaca; null = tanpa garis tepi (ikon adaptif).
  final ShapeBorder? shape;

  /// Ukuran bunga relatif terhadap kanvas.
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    if (shape != null) {
      // Tepi ubin: kilau tipis di kiri atas.
      final rect = (Offset.zero & size).deflate(w * 0.006);
      canvas.drawPath(
        shape!.getOuterPath(rect),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.012
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.55),
              Colors.white.withValues(alpha: 0),
              Colors.white.withValues(alpha: 0.12),
            ],
            stops: const [0, 0.5, 1],
          ).createShader(rect),
      );
    }

    final center = Offset(w / 2, w / 2 + w * 0.02 * scale);
    final r = w * 0.205 * scale;
    final d = w * 0.122 * scale;
    for (var i = 0; i < 3; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / 3;
      final c = center + Offset(math.cos(a) * d, math.sin(a) * d);
      final rect = Rect.fromCircle(center: c, radius: r);
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              color.withValues(alpha: 0.66),
              color.withValues(alpha: 0.36),
            ],
          ).createShader(rect),
      );
      // Garis tepi kaca: terang di kiri atas, memudar di tengah.
      canvas.drawCircle(
        c,
        r - w * 0.006 * scale,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.012 * scale
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.95),
              Colors.white.withValues(alpha: 0.05),
              Colors.white.withValues(alpha: 0.5),
            ],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(BloomPainter oldDelegate) =>
      oldDelegate.shape != shape ||
      oldDelegate.scale != scale ||
      oldDelegate.color != color;
}

/// Logo + nama aplikasi + subjudul, dipakai di Splash & Login.
class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, this.subtitle, this.logoSize = 80});

  final String? subtitle;
  final double logoSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrandMark(size: logoSize),
        const SizedBox(height: 20),
        Semantics(
          header: true,
          child: Text('Healthify', style: theme.textTheme.displaySmall),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(
            subtitle!,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(color: p.label2),
          ),
        ],
      ],
    );
  }
}
