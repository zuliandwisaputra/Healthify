import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../widgets/brand_mark.dart';

/// S1 Splash: tampil saat AuthProvider membaca token dari SharedPreferences.
/// Router otomatis pindah ke Login / Onboarding / Beranda setelahnya.
/// Latar hijau hutan + lingkaran lime, sama dengan panel Login.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Skill flutter-animations: animasi implisit, dilewati jika
    // pengaturan "kurangi animasi" aktif.
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final p = AppPalette.of(context);
    final theme = Theme.of(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: p.header,
            ),
          ),
          child: Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutCubic,
              builder: (context, value, child) => Opacity(
                opacity: value,
                child: Transform.scale(
                  scale: 0.94 + 0.06 * value,
                  child: child,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 128,
                    height: 128,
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
                  const SizedBox(height: 24),
                  Semantics(
                    header: true,
                    child: Text(
                      'Healthify',
                      style: theme.textTheme.displaySmall?.copyWith(
                        color: p.onHeader,
                      ),
                    ),
                  ),
                  const SizedBox(height: 36),
                  SizedBox.square(
                    dimension: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      strokeCap: StrokeCap.round,
                      color: p.lime,
                      semanticsLabel: 'Memuat',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
