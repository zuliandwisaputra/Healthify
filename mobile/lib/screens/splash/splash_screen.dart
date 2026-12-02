import 'package:flutter/material.dart';

import '../../widgets/brand_mark.dart';

/// S1 Splash: tampil saat AuthProvider membaca token dari SharedPreferences.
/// Router otomatis pindah ke Login / Onboarding / Beranda setelahnya.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Skill flutter-animations: animasi implisit, dilewati jika
    // pengaturan "kurangi animasi" aktif.
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      body: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOutCubic,
          builder: (context, value, child) => Opacity(
            opacity: value,
            child: Transform.scale(scale: 0.94 + 0.06 * value, child: child),
          ),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BrandHeader(subtitle: 'Sehat bareng orang terdekat'),
              SizedBox(height: 32),
              SizedBox.square(
                dimension: 32,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  semanticsLabel: 'Memuat',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
