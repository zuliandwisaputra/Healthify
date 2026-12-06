import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/brand_mark.dart';
import '../../widgets/surface.dart';
import '../../widgets/medical_disclaimer.dart';

/// S2 Login: panel ilustrasi, satu kalimat, satu tombol "Masuk dengan
/// Google" (PRD FR-1.1). Sengaja minim teks agar terlihat profesional.
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Provider: layar membaca state dari AuthProvider dan ikut rebuild
    // saat isBusy / errorMessage berubah.
    final auth = context.watch<AuthProvider>();
    final theme = Theme.of(context);
    final p = AppPalette.of(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Ikon status bar putih di atas panel hijau.
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: LayoutBuilder(
          builder: (context, constraints) {
            final panelHeight = math.max(320.0, constraints.maxHeight * 0.54);
            final bottomInset = MediaQuery.paddingOf(context).bottom;
            // Isi mengisi layar; tombol menempel di bawah. Di layar pendek /
            // teks besar, halaman bisa digulir.
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _HeroPanel(height: panelHeight),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            24,
                            28,
                            24,
                            bottomInset + 16,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Semantics(
                                header: true,
                                child: Text.rich(
                                  TextSpan(
                                    text: 'Sehat bareng\n',
                                    children: [
                                      TextSpan(
                                        text: 'orang tersayang',
                                        style: TextStyle(color: p.greenText),
                                      ),
                                    ],
                                  ),
                                  style: theme.textTheme.displaySmall?.copyWith(
                                    height: 1.12,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Catat kebiasaan sehat, saling semangati.',
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  color: p.label2,
                                ),
                              ),
                              const SizedBox(height: 24),
                              const Spacer(),
                              if (auth.errorMessage != null) ...[
                                _ErrorBanner(message: auth.errorMessage!),
                                // Bantu diagnosis: lihat alamat server & tes
                                // koneksi.
                                TextButton.icon(
                                  onPressed: () =>
                                      context.push(AppRoutes.serverCheckPublic),
                                  icon: const Icon(
                                    Icons.wifi_tethering_rounded,
                                  ),
                                  label: const Text('Cek koneksi server'),
                                ),
                                const SizedBox(height: 8),
                              ],
                              _GoogleButton(
                                busy: auth.isBusy,
                                // Google Sign-In: alurnya ada di AuthProvider
                                // → AuthRepository (Google → Firebase →
                                // Laravel).
                                onPressed: () => context
                                    .read<AuthProvider>()
                                    .signInWithGoogle(),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                MedicalDisclaimer.text,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Panel hijau melengkung: lingkaran lime berisi logo, dikelilingi empat
/// ikon kebiasaan (langkah, air, tidur, mood). Dekoratif saja, jadi
/// disembunyikan dari pembaca layar.
class _HeroPanel extends StatelessWidget {
  const _HeroPanel({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    // Warna ikon kebiasaan selalu versi terang (di atas kotak krem).
    const chips = AppPalette.light;
    final top = MediaQuery.paddingOf(context).top;
    const shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(44)),
    );

    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        child: ClipPath(
          clipper: const ShapeBorderClipper(shape: shape),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: p.header,
              ),
            ),
            child: LayoutBuilder(
              builder: (context, box) {
                final w = box.maxWidth;
                final h = box.maxHeight;
                final center = Offset(w / 2, top + (h - top) / 2);
                final disc = math.min(150.0, (h - top) * 0.42);
                final spread = disc * 0.95;

                Widget at(Offset o, double size, Widget child) => Positioned(
                  left: o.dx - size / 2,
                  top: o.dy - size / 2,
                  width: size,
                  height: size,
                  child: child,
                );

                Widget chip(Offset d, double angle, IconData icon, Color col) =>
                    at(
                      center + d * spread,
                      56,
                      Transform.rotate(
                        angle: angle * math.pi / 180,
                        child: _IconChip(icon: icon, color: col),
                      ),
                    );

                return Stack(
                  children: [
                    // Bentuk lengkung lembut di latar (seperti daun).
                    at(Offset(w * 0.1, h * 0.12), w * 0.95, const _Blob(0.07)),
                    at(Offset(w * 1.0, h * 1.02), w * 1.1, const _Blob(0.06)),
                    // Halo + lingkaran lime + logo.
                    at(center, disc * 1.6, const _Blob(0.08)),
                    at(
                      center,
                      disc,
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: p.lime,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 40,
                              offset: const Offset(0, 16),
                            ),
                          ],
                        ),
                        child: CustomPaint(
                          painter: BloomPainter(color: p.forest, scale: 1.05),
                        ),
                      ),
                    ),
                    chip(
                      const Offset(-1.05, -0.62),
                      -8,
                      Icons.directions_walk_rounded,
                      chips.steps,
                    ),
                    chip(
                      const Offset(1.08, -0.5),
                      7,
                      Icons.water_drop_rounded,
                      chips.water,
                    ),
                    chip(
                      const Offset(-0.95, 0.7),
                      6,
                      Icons.bedtime_rounded,
                      chips.sleep,
                    ),
                    chip(
                      const Offset(1.0, 0.78),
                      -7,
                      Icons.sentiment_satisfied_rounded,
                      chips.mood,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Lingkaran putih transparan untuk dekorasi latar panel.
class _Blob extends StatelessWidget {
  const _Blob(this.alpha);

  final double alpha;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white.withValues(alpha: alpha),
    ),
  );
}

/// Kotak ikon putih kecil yang "melayang" di panel.
class _IconChip extends StatelessWidget {
  const _IconChip({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      color: const Color(0xFFF7F5EE),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(18)),
      shadows: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.2),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Icon(icon, color: color, size: 28),
  );
}

/// Tombol hijau hutan (lime di tema gelap) dengan logo "G" Google.
class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: p.button,
        foregroundColor: p.onButton,
        disabledBackgroundColor: p.button.withValues(alpha: 0.85),
        disabledForegroundColor: p.onButton,
        minimumSize: const Size.fromHeight(60),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        elevation: 0,
      ),
      onPressed: busy ? null : onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Logo G di lingkaran putih agar warnanya tetap benar.
          Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: busy
                ? SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: p.forest,
                    ),
                  )
                : const CustomPaint(
                    size: Size.square(18),
                    painter: _GoogleGPainter(),
                  ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              busy ? 'Sedang masuk…' : 'Masuk dengan Google',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Logo "G" Google empat warna, digambar dari busur (tanpa aset).
class _GoogleGPainter extends CustomPainter {
  const _GoogleGPainter();

  static const _blue = Color(0xFF4285F4);
  static const _green = Color(0xFF34A853);
  static const _yellow = Color(0xFFFBBC05);
  static const _red = Color(0xFFEA4335);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = s * 0.2;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, s - stroke, s - stroke);
    double rad(double deg) => deg * math.pi / 180;
    void arc(double from, double to, Color color) => canvas.drawArc(
      rect,
      rad(from),
      rad(to - from),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = color,
    );

    arc(0, 45, _blue);
    arc(45, 135, _green);
    arc(135, 215, _yellow);
    arc(215, 318, _red);
    // Batang horizontal biru.
    canvas.drawRect(
      Rect.fromLTWH(s * 0.5, s * 0.5 - stroke / 2, s * 0.5, stroke),
      Paint()..color = _blue,
    );
  }

  @override
  bool shouldRepaint(_GoogleGPainter oldDelegate) => false;
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            TintIcon(icon: Icons.error_rounded, color: scheme.error, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
