import 'package:go_router/go_router.dart';

import '../repositories/system_repo.dart';
import '../screens/setup/setup_check_screen.dart';

/// Nama rute, dipakai juga untuk deep link dari notifikasi (Fase 4).
abstract final class AppRoutes {
  static const setupCheck = 'setup-check';
}

/// Router aplikasi (go_router).
///
/// Fase 0 hanya punya layar cek koneksi. Mulai Fase 1 rute ini diganti
/// Splash/Login/Onboarding + bottom navigation 5 tab (StatefulShellRoute)
/// dengan guard login sesuai PRD bagian 5.
GoRouter createRouter({required SystemRepository systemRepository}) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        name: AppRoutes.setupCheck,
        builder: (context, state) =>
            SetupCheckScreen(repository: systemRepository),
      ),
    ],
  );
}
