import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/core/api_client.dart';
import 'package:healthify/core/permission_service.dart';
import 'package:healthify/core/prefs_service.dart';
import 'package:healthify/models/app_user.dart';
import 'package:healthify/repositories/auth_repo.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Ukuran layar HP (Pixel: 411 x 914 dp), bukan 800 x 600 bawaan tes.
void usePhoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}

/// PrefsService di atas SharedPreferences versi memori (tanpa HP/emulator).
Future<PrefsService> createTestPrefs([Map<String, Object> data = const {}]) {
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.withData(Map.of(data));
  return PrefsService.create();
}

AppUser testUser({
  int id = 1,
  String name = 'Sari Wulandari',
  bool profileCompleted = false,
  DateTime? birthDate,
  int? heightCm,
  Gender? gender,
  double? initialWeightKg,
}) => AppUser(
  id: id,
  name: name,
  email: 'sari@example.com',
  birthDate: birthDate,
  heightCm: heightCm,
  gender: gender,
  profileCompleted: profileCompleted,
  initialWeightKg: initialWeightKg,
);

/// AuthRepository palsu: tidak menghubungi Google, Firebase, maupun server.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({AuthSession? session, AppUser? me})
    : session =
          session ??
          AuthSession(token: 'token-baru', user: testUser(), isNewUser: true),
      me = me ?? testUser(profileCompleted: true);

  AuthSession session;
  AppUser me;

  /// Jika diisi, signInWithGoogle melempar exception ini.
  Exception? signInError;
  Exception? fetchMeError;

  String? currentToken;
  void Function()? unauthorizedCallback;
  int signInCalls = 0;
  int signOutCalls = 0;
  Map<String, Object?>? lastProfileUpdate;

  @override
  set token(String? value) => currentToken = value;

  @override
  set onUnauthorized(void Function()? callback) =>
      unauthorizedCallback = callback;

  @override
  Future<AuthSession> signInWithGoogle() async {
    signInCalls++;
    if (signInError != null) throw signInError!;
    return session;
  }

  @override
  Future<AppUser> fetchMe() async {
    if (fetchMeError != null) throw fetchMeError!;
    return me;
  }

  @override
  Future<AppUser> updateProfile({
    String? name,
    DateTime? birthDate,
    Gender? gender,
    int? heightCm,
  }) async {
    lastProfileUpdate = {
      'birth_date': birthDate,
      'gender': gender,
      'height_cm': heightCm,
    };
    return AppUser(
      id: me.id,
      name: name ?? me.name,
      email: me.email,
      birthDate: birthDate,
      gender: gender,
      heightCm: heightCm,
      profileCompleted: birthDate != null && heightCm != null,
    );
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    currentToken = null;
  }

  /// Simulasi server membalas 401.
  void simulateUnauthorized() => unauthorizedCallback?.call();
}

/// PermissionService palsu: izin dikendalikan dari tes.
class FakePermissionService implements PermissionService {
  final Map<AppPermission, bool> granted = {
    for (final p in AppPermission.values) p: false,
  };
  final List<AppPermission> requested = [];

  @override
  Future<bool> isGranted(AppPermission permission) async =>
      granted[permission]!;

  @override
  Future<bool> request(AppPermission permission) async {
    requested.add(permission);
    return granted[permission] = true;
  }

  @override
  Future<bool> openSettings() async => true;
}

/// Error API umum untuk tes.
const offlineError = ApiException('Tidak bisa terhubung ke server.');
const unauthorizedError = ApiException('Sesi berakhir.', statusCode: 401);
