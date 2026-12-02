import 'package:go_router/go_router.dart';

import '../providers/auth_provider.dart';
import '../repositories/system_repo.dart';
import '../screens/auth/login_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/onboarding/onboarding_screen.dart';
import '../screens/placeholder_tabs.dart';
import '../screens/profile/profile_screen.dart';
import '../screens/setup/setup_check_screen.dart';
import '../screens/shell/home_shell.dart';
import '../screens/splash/splash_screen.dart';

/// Path & nama rute. Nama dipakai juga untuk deep link notifikasi (Fase 4).
abstract final class AppRoutes {
  static const splash = '/splash';
  static const login = '/login';
  static const onboarding = '/onboarding';
  static const home = '/home';
  static const log = '/log';
  static const circle = '/circle';
  static const medication = '/medication';
  static const profile = '/profile';

  static const serverCheck = 'server-check';
}

/// Guard rute (PRD bagian 5):
/// - status belum diketahui → Splash,
/// - tanpa token → Login,
/// - token ada tapi onboarding belum selesai → Onboarding,
/// - sudah login & onboarding selesai → tidak boleh kembali ke Splash/Login.
///
/// Dibuat sebagai fungsi murni agar mudah diuji (test/app/router_test.dart).
String? authRedirect({
  required AuthStatus status,
  required bool onboardingDone,
  required String location,
}) {
  switch (status) {
    case AuthStatus.unknown:
      return location == AppRoutes.splash ? null : AppRoutes.splash;
    case AuthStatus.unauthenticated:
      return location == AppRoutes.login ? null : AppRoutes.login;
    case AuthStatus.authenticated:
      if (!onboardingDone) {
        return location == AppRoutes.onboarding ? null : AppRoutes.onboarding;
      }
      const entryPages = {
        AppRoutes.splash,
        AppRoutes.login,
        AppRoutes.onboarding,
      };
      return entryPages.contains(location) ? AppRoutes.home : null;
  }
}

GoRouter createRouter({
  required AuthProvider auth,
  required SystemRepository systemRepository,
}) {
  return GoRouter(
    initialLocation: AppRoutes.splash,
    // Router menilai ulang guard setiap AuthProvider memanggil notifyListeners().
    refreshListenable: auth,
    redirect: (context, state) => authRedirect(
      status: auth.status,
      onboardingDone: auth.onboardingDone,
      location: state.matchedLocation,
    ),
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        name: 'splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        name: 'login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        name: 'onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => HomeShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                name: 'home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.log,
                name: 'log',
                builder: (context, state) => const LogScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.circle,
                name: 'circle',
                builder: (context, state) => const CircleScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.medication,
                name: 'medication',
                builder: (context, state) => const MedicationScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profile,
                name: 'profile',
                builder: (context, state) => const ProfileScreen(),
                routes: [
                  GoRoute(
                    path: AppRoutes.serverCheck,
                    name: AppRoutes.serverCheck,
                    builder: (context, state) =>
                        SetupCheckScreen(repository: systemRepository),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
