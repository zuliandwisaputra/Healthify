// Membuat gambar sumber ikon aplikasi & splash dari logo "bloom" (BloomPainter)
// agar ikon peluncur sama persis dengan logo di aplikasi.
//
// Jalankan dari folder mobile/ (hanya jika logo berubah):
//   flutter test tool/brand_assets_test.dart
//   dart run flutter_launcher_icons
//   dart run flutter_native_splash:create
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/widgets/brand_mark.dart';

const _forest = Color(0xFF1F5C46);

/// Gambar [paint] ke kanvas [size]×[size] lalu simpan sebagai PNG.
Future<void> _render(
  WidgetTester tester,
  String name,
  int size,
  void Function(Canvas canvas, Size size) paint,
) async {
  await tester.runAsync(() async {
    final recorder = ui.PictureRecorder();
    final s = Size.square(size.toDouble());
    paint(Canvas(recorder), s);
    final image = await recorder.endRecording().toImage(size, size);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('assets/brand/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

/// Lingkaran lime + bunga hijau, sama dengan Splash di aplikasi (128 dp).
void _limeBadge(Canvas canvas, Size size, double diameter) {
  final rect = Rect.fromCenter(
    center: size.center(Offset.zero),
    width: diameter,
    height: diameter,
  );
  canvas.drawOval(rect, Paint()..color = BrandMark.lime);
  canvas.save();
  canvas.translate(rect.left, rect.top);
  const BloomPainter(
    color: _forest,
    scale: 1.05,
  ).paint(canvas, Size.square(diameter));
  canvas.restore();
}

void main() {
  testWidgets('render aset ikon & splash', (tester) async {
    // Ikon lama (Android 7): ubin hijau membulat seperti BrandMark.
    await _render(tester, 'icon', 1024, (canvas, size) {
      final tile = (Offset.zero & size).deflate(size.width * 0.04);
      final shape = RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(tile.width * 0.27),
      );
      canvas.drawPath(
        shape.getOuterPath(tile),
        Paint()..shader = BrandMark.gradient.createShader(tile),
      );
      canvas.save();
      canvas.translate(tile.left, tile.top);
      BloomPainter(
        shape: shape,
        color: BrandMark.lime,
      ).paint(canvas, tile.size);
      canvas.restore();
    });

    // Ikon adaptif (Android 8+): latar gradien + bunga di zona aman
    // (72 dp dari kanvas 108 dp → skala 2/3).
    await _render(tester, 'icon_background', 1024, (canvas, size) {
      final rect = Offset.zero & size;
      canvas.drawRect(
        rect,
        Paint()..shader = BrandMark.gradient.createShader(rect),
      );
    });
    await _render(tester, 'icon_foreground', 1024, (canvas, size) {
      const BloomPainter(
        color: BrandMark.lime,
        scale: 2 / 3,
      ).paint(canvas, size);
    });
    // Ikon bertema (Android 13+): hanya bentuk, warnanya dari sistem.
    await _render(tester, 'icon_monochrome', 1024, (canvas, size) {
      const BloomPainter(scale: 2 / 3).paint(canvas, size);
    });

    // Splash bawaan Android (≤ 11): 512 px = 128 dp pada xxxhdpi.
    await _render(tester, 'splash_logo', 512, (canvas, size) {
      _limeBadge(canvas, size, 512);
    });
    // Splash Android 12+: kanvas 1152 px, isi harus di dalam lingkaran 768 px.
    await _render(tester, 'splash_android12', 1152, (canvas, size) {
      _limeBadge(canvas, size, 512);
    });
  });
}
