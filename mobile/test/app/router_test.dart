import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/app/router.dart';
import 'package:healthify/providers/auth_provider.dart';

void main() {
  String? redirect(
    AuthStatus status,
    String location, {
    bool onboarding = true,
  }) => authRedirect(
    status: status,
    onboardingDone: onboarding,
    location: location,
  );

  group('status belum diketahui', () {
    test('semua rute diarahkan ke Splash', () {
      expect(redirect(AuthStatus.unknown, '/home'), '/splash');
      expect(redirect(AuthStatus.unknown, '/login'), '/splash');
      expect(redirect(AuthStatus.unknown, '/splash'), isNull);
    });
  });

  group('belum login', () {
    test('rute apa pun diarahkan ke Login', () {
      expect(redirect(AuthStatus.unauthenticated, '/home'), '/login');
      expect(redirect(AuthStatus.unauthenticated, '/profile'), '/login');
      expect(redirect(AuthStatus.unauthenticated, '/splash'), '/login');
      expect(redirect(AuthStatus.unauthenticated, '/login'), isNull);
    });
  });

  group('sudah login', () {
    test('onboarding belum selesai → Onboarding', () {
      expect(
        redirect(AuthStatus.authenticated, '/home', onboarding: false),
        '/onboarding',
      );
      expect(
        redirect(AuthStatus.authenticated, '/onboarding', onboarding: false),
        isNull,
      );
    });

    test('onboarding selesai → tidak bisa kembali ke Splash/Login', () {
      expect(redirect(AuthStatus.authenticated, '/splash'), '/home');
      expect(redirect(AuthStatus.authenticated, '/login'), '/home');
      expect(redirect(AuthStatus.authenticated, '/onboarding'), '/home');
    });

    test('rute di dalam aplikasi dibiarkan', () {
      expect(redirect(AuthStatus.authenticated, '/home'), isNull);
      expect(redirect(AuthStatus.authenticated, '/circle'), isNull);
      expect(
        redirect(AuthStatus.authenticated, '/profile/server-check'),
        isNull,
      );
    });
  });

  test('cek koneksi server bisa dibuka tanpa login', () {
    expect(redirect(AuthStatus.unauthenticated, '/server-check'), isNull);
    expect(redirect(AuthStatus.unknown, '/server-check'), isNull);
    expect(redirect(AuthStatus.authenticated, '/server-check'), isNull);
  });
}
