import 'package:go_router/go_router.dart';

import '../models/emergency_card.dart';

import '../providers/auth_provider.dart';
import '../repositories/system_repo.dart';
import '../screens/auth/login_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/onboarding/onboarding_screen.dart';
import '../screens/caregiver/caregiver_screen.dart';
import '../screens/challenge/challenge_form_screen.dart';
import '../screens/challenge/challenge_screen.dart';
import '../screens/circle/circle_detail_screen.dart';
import '../screens/circle/circle_form_screen.dart';
import '../screens/circle/circle_screen.dart';
import '../screens/circle/join_circle_screen.dart';
import '../screens/emergency/emergency_card_form_screen.dart';
import '../screens/emergency/emergency_card_screen.dart';
import '../screens/home/history_screen.dart';
import '../screens/log/log_screen.dart';
import '../screens/medication/medication_form_screen.dart';
import '../screens/medication/medication_screen.dart';
import '../screens/notifications/notifications_screen.dart';
import '../screens/profile/fasting_screen.dart';
import '../screens/profile/goals_edit_screen.dart';
import '../screens/profile/profile_edit_screen.dart';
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

  /// Cek koneksi yang bisa dibuka dari layar Login (tanpa login).
  static const serverCheckPublic = '/server-check';

  // Nama rute untuk context.goNamed(...).
  static const serverCheck = 'server-check';
  static const historyName = 'history';
  static const notificationsName = 'notifications';
  static const medicationNewName = 'medication-new';
  static const medicationEditName = 'medication-edit';
  static const emergencyName = 'emergency-card';
  static const emergencyEditName = 'emergency-card-edit';
  static const profileEditName = 'profile-edit';
  static const goalsName = 'goals';
  static const fastingName = 'fasting';
  static const circleNewName = 'circle-new';
  static const circleJoinName = 'circle-join';
  static const circleDetailName = 'circle-detail';
  static const circleEditName = 'circle-edit';
  static const challengeNewName = 'challenge-new';
  static const challengeName = 'challenge';
  static const challengeEditName = 'challenge-edit';
  static const caregiverName = 'caregiver';
}

int _idParam(GoRouterState state, String name) =>
    int.tryParse(state.pathParameters[name] ?? '') ?? 0;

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
  // Alat bantu cek koneksi boleh dibuka kapan saja (untuk diagnosis).
  if (location == AppRoutes.serverCheckPublic) return null;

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
        path: AppRoutes.serverCheckPublic,
        builder: (context, state) =>
            SetupCheckScreen(repository: systemRepository),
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
                routes: [
                  // S6 Riwayat
                  GoRoute(
                    path: 'history',
                    name: AppRoutes.historyName,
                    builder: (context, state) => const HistoryScreen(),
                  ),
                  // S15 Kotak Notifikasi (lonceng di Beranda)
                  GoRoute(
                    path: 'notifications',
                    name: AppRoutes.notificationsName,
                    builder: (context, state) => const NotificationsScreen(),
                  ),
                ],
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
                // Notifikasi colek membuka /circle?select={id} (circle pengirim).
                builder: (context, state) => CircleScreen(
                  selectCircleId: int.tryParse(
                    state.uri.queryParameters['select'] ?? '',
                  ),
                ),
                // Rute statis ditulis sebelum ':id' agar tidak tertangkap.
                routes: [
                  GoRoute(
                    path: 'new',
                    name: AppRoutes.circleNewName,
                    builder: (context, state) => const CircleFormScreen(),
                  ),
                  GoRoute(
                    path: 'join',
                    name: AppRoutes.circleJoinName,
                    builder: (context, state) => const JoinCircleScreen(),
                  ),
                  // S9 Tantangan & leaderboard (juga tujuan notifikasi Fase 4)
                  GoRoute(
                    path: 'challenge/:challengeId',
                    name: AppRoutes.challengeName,
                    builder: (context, state) => ChallengeScreen(
                      challengeId: _idParam(state, 'challengeId'),
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        name: AppRoutes.challengeEditName,
                        builder: (context, state) => ChallengeFormScreen(
                          challengeId: _idParam(state, 'challengeId'),
                        ),
                      ),
                    ],
                  ),
                  // S12 Pendampingan obat
                  GoRoute(
                    path: 'caregiver/:userId',
                    name: AppRoutes.caregiverName,
                    builder: (context, state) =>
                        CaregiverScreen(patientId: _idParam(state, 'userId')),
                  ),
                  // S8 Detail circle
                  GoRoute(
                    path: ':id',
                    name: AppRoutes.circleDetailName,
                    builder: (context, state) =>
                        CircleDetailScreen(circleId: _idParam(state, 'id')),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        name: AppRoutes.circleEditName,
                        builder: (context, state) =>
                            CircleFormScreen(circleId: _idParam(state, 'id')),
                      ),
                      GoRoute(
                        path: 'challenge/new',
                        name: AppRoutes.challengeNewName,
                        builder: (context, state) => ChallengeFormScreen(
                          circleId: _idParam(state, 'id'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.medication,
                name: 'medication',
                builder: (context, state) => const MedicationScreen(),
                routes: [
                  // S11 Form Obat (tambah & ubah)
                  GoRoute(
                    path: 'new',
                    name: AppRoutes.medicationNewName,
                    builder: (context, state) => const MedicationFormScreen(),
                  ),
                  GoRoute(
                    path: ':id/edit',
                    name: AppRoutes.medicationEditName,
                    builder: (context, state) => MedicationFormScreen(
                      medicationId: int.tryParse(state.pathParameters['id']!),
                    ),
                  ),
                ],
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
                    path: 'edit',
                    name: AppRoutes.profileEditName,
                    builder: (context, state) => const ProfileEditScreen(),
                  ),
                  GoRoute(
                    path: 'goals',
                    name: AppRoutes.goalsName,
                    builder: (context, state) => const GoalsEditScreen(),
                  ),
                  // Mode Puasa (PRD M7)
                  GoRoute(
                    path: 'fasting',
                    name: AppRoutes.fastingName,
                    builder: (context, state) => const FastingScreen(),
                  ),
                  // S13 Kartu Darurat (juga dibuka dari shortcut Beranda)
                  GoRoute(
                    path: 'emergency-card',
                    name: AppRoutes.emergencyName,
                    builder: (context, state) => const EmergencyCardScreen(),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        name: AppRoutes.emergencyEditName,
                        builder: (context, state) => EmergencyCardFormScreen(
                          initial: state.extra as EmergencyCard?,
                        ),
                      ),
                    ],
                  ),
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
