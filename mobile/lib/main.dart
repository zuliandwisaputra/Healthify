import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'core/api_client.dart';
import 'core/constants.dart';
import 'core/fcm_service.dart';
import 'core/permission_service.dart';
import 'core/prefs_service.dart';
import 'core/realtime_service.dart';
import 'core/step_counter.dart';
import 'providers/auth_provider.dart';
import 'providers/circle_provider.dart';
import 'providers/health_provider.dart';
import 'providers/medication_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/settings_provider.dart';
import 'repositories/auth_repo.dart';
import 'repositories/challenge_repo.dart';
import 'repositories/circle_repo.dart';
import 'repositories/emergency_repo.dart';
import 'repositories/health_repo.dart';
import 'repositories/medication_repo.dart';
import 'repositories/notification_repo.dart';
import 'repositories/realtime_repo.dart';
import 'repositories/settings_repo.dart';
import 'repositories/system_repo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Firebase membaca konfigurasi dari android/app/google-services.json.
  await Firebase.initializeApp();
  // Format tanggal & angka bahasa Indonesia.
  Intl.defaultLocale = 'id';
  await initializeDateFormatting('id');
  // SharedPreferences dimuat sekali ke memori sebelum aplikasi tampil.
  final prefs = await PrefsService.create();
  final api = ApiClient();
  // FCM: siapkan channel notifikasi & listener sebelum aplikasi tampil agar
  // notifikasi yang membuka aplikasi (terminated) tidak terlewat.
  final push = FcmService();
  try {
    await push.init();
  } on Object catch (e) {
    // Mis. HP/emulator tanpa Google Play: aplikasi tetap jalan tanpa push.
    debugPrint('FCM tidak aktif: $e');
  }
  // WebSocket: satu koneksi Laravel Reverb per login; host = alamat API,
  // kunci publik & port diambil dari GET /api/realtime/config.
  final realtime = PusherRealtimeService(
    apiBaseUrl: api.baseUrl,
    loadConfig: RealtimeRepository(api).fetchConfig,
  );
  // Colek sudah tampil sebagai toast realtime → banner FCM tidak dobel.
  // Jika WebSocket putus, banner FCM tetap muncul.
  push.hideForeground = (message) =>
      message.type == 'nudge' && realtime.status == RealtimeStatus.connected;

  runApp(
    HealthifyApp(
      prefs: prefs,
      authRepository: AuthRepository(api),
      systemRepository: SystemRepository(api),
      healthRepository: HealthRepository(api),
      settingsRepository: SettingsRepository(api),
      medicationRepository: MedicationRepository(api),
      emergencyRepository: EmergencyRepository(api, prefs),
      circleRepository: CircleRepository(api),
      challengeRepository: ChallengeRepository(api),
      notificationRepository: NotificationRepository(api),
      pushService: push,
      realtimeService: realtime,
    ),
  );
}

class HealthifyApp extends StatefulWidget {
  const HealthifyApp({
    super.key,
    required this.prefs,
    required this.authRepository,
    required this.systemRepository,
    required this.healthRepository,
    required this.settingsRepository,
    required this.medicationRepository,
    required this.emergencyRepository,
    required this.circleRepository,
    required this.challengeRepository,
    required this.notificationRepository,
    required this.pushService,
    this.realtimeService = const OfflineRealtimeService(),
    this.permissionService = const PermissionService(),
    this.stepCounter = const StepCounter(),
    this.splashMinDuration = const Duration(milliseconds: 800),
  });

  final PrefsService prefs;
  final AuthRepository authRepository;
  final SystemRepository systemRepository;
  final HealthRepository healthRepository;
  final SettingsRepository settingsRepository;
  final MedicationRepository medicationRepository;
  final EmergencyRepository emergencyRepository;
  final CircleRepository circleRepository;
  final ChallengeRepository challengeRepository;
  final NotificationRepository notificationRepository;
  final PushService pushService;
  final RealtimeService realtimeService;
  final PermissionService permissionService;
  final StepCounter stepCounter;
  final Duration splashMinDuration;

  @override
  State<HealthifyApp> createState() => _HealthifyAppState();
}

class _HealthifyAppState extends State<HealthifyApp> {
  late final AuthProvider _auth = AuthProvider(
    repository: widget.authRepository,
    prefs: widget.prefs,
    splashMinDuration: widget.splashMinDuration,
  );

  // Router dibuat sekali saja agar posisi navigasi tidak hilang saat rebuild.
  late final GoRouter _router = createRouter(
    auth: _auth,
    systemRepository: widget.systemRepository,
  );

  late final AppLifecycleListener _lifecycle;
  HealthProvider? _health;
  NotificationProvider? _notifications;
  String? _realtimeToken;

  @override
  void initState() {
    super.initState();
    _auth.init(); // Splash: cek token di SharedPreferences.
    _auth.addListener(_syncRealtime);
    _lifecycle = AppLifecycleListener(
      // Aplikasi ke latar belakang → kirim langkah sensor yang tertunda.
      onPause: () => _health?.flushSteps(),
      onResume: () {
        // Kembali dibuka → perbarui badge notifikasi yang masuk selama di
        // latar, dan sambungkan lagi WebSocket jika sempat terputus.
        _notifications?.refresh();
        widget.realtimeService.resume();
      },
    );
  }

  /// WebSocket: buka koneksi saat login, tutup saat logout.
  void _syncRealtime() {
    final token = _auth.isAuthenticated ? widget.prefs.authToken : null;
    // AuthProvider memberi tahu berkali-kali (mis. profil diperbarui);
    // koneksi hanya diubah saat token login benar-benar berganti.
    if (token == _realtimeToken) return;
    _realtimeToken = token;
    unawaited(
      token == null
          ? widget.realtimeService.disconnect()
          : widget.realtimeService.connect(token),
    );
  }

  @override
  void dispose() {
    _auth.removeListener(_syncRealtime);
    unawaited(widget.realtimeService.disconnect());
    _lifecycle.dispose();
    _router.dispose();
    _auth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Provider: 6 ChangeNotifier didaftarkan di sini (PRD bagian 6).
    return MultiProvider(
      providers: [
        // Repository & service biasa (bukan ChangeNotifier).
        Provider<PermissionService>.value(value: widget.permissionService),
        Provider<EmergencyRepository>.value(value: widget.emergencyRepository),

        // #1 AuthProvider: status login & user aktif.
        ChangeNotifierProvider<AuthProvider>.value(value: _auth),

        // #2 SettingsProvider: ikut tahu saat user login/logout.
        ChangeNotifierProxyProvider<AuthProvider, SettingsProvider>(
          create: (_) => SettingsProvider(
            widget.prefs,
            repository: widget.settingsRepository,
          ),
          update: (_, auth, settings) => settings!..updateAuth(auth),
        ),

        // #4 MedicationProvider: obat & dosis hari ini.
        ChangeNotifierProxyProvider<AuthProvider, MedicationProvider>(
          create: (_) => MedicationProvider(
            repository: widget.medicationRepository,
            realtime: widget.realtimeService,
          ),
          update: (_, auth, meds) => meds!..updateAuth(auth),
        ),

        // #5 CircleProvider: circle, anggota, feed, colek, tantangan.
        ChangeNotifierProxyProvider<AuthProvider, CircleProvider>(
          create: (_) => CircleProvider(
            circleRepository: widget.circleRepository,
            challengeRepository: widget.challengeRepository,
            realtime: widget.realtimeService,
          ),
          update: (_, auth, circles) => circles!..updateAuth(auth),
        ),

        // #6 NotificationProvider: Kotak Notifikasi, badge, FID FCM, deep link.
        ChangeNotifierProxyProvider<AuthProvider, NotificationProvider>(
          create: (_) => _notifications = NotificationProvider(
            repository: widget.notificationRepository,
            push: widget.pushService,
          ),
          update: (_, auth, notifications) => notifications!..updateAuth(auth),
        ),

        // #3 HealthProvider: bergantung pada user, target harian, dan
        // kepatuhan obat untuk menghitung Skor Sehat.
        ChangeNotifierProxyProvider3<
          AuthProvider,
          SettingsProvider,
          MedicationProvider,
          HealthProvider
        >(
          create: (_) => _health = HealthProvider(
            repository: widget.healthRepository,
            prefs: widget.prefs,
            stepCounter: widget.stepCounter,
          ),
          update: (_, auth, settings, meds, health) => health!
            ..updateDependencies(
              auth: auth,
              settings: settings,
              medications: meds,
            ),
        ),
      ],
      child: Selector<SettingsProvider, ThemeMode>(
        selector: (_, settings) => settings.themeMode,
        builder: (context, themeMode, _) => MaterialApp.router(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeMode,
          locale: const Locale('id'),
          supportedLocales: const [Locale('id'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: _router,
        ),
      ),
    );
  }
}
