import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'core/api_client.dart';
import 'core/constants.dart';
import 'core/permission_service.dart';
import 'core/prefs_service.dart';
import 'providers/auth_provider.dart';
import 'providers/settings_provider.dart';
import 'repositories/auth_repo.dart';
import 'repositories/system_repo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Firebase membaca konfigurasi dari android/app/google-services.json.
  await Firebase.initializeApp();
  // SharedPreferences dimuat sekali ke memori sebelum aplikasi tampil.
  final prefs = await PrefsService.create();
  final api = ApiClient();

  runApp(
    HealthifyApp(
      prefs: prefs,
      authRepository: AuthRepository(api),
      systemRepository: SystemRepository(api),
    ),
  );
}

class HealthifyApp extends StatefulWidget {
  const HealthifyApp({
    super.key,
    required this.prefs,
    required this.authRepository,
    required this.systemRepository,
    this.permissionService = const PermissionService(),
    this.splashMinDuration = const Duration(milliseconds: 800),
  });

  final PrefsService prefs;
  final AuthRepository authRepository;
  final SystemRepository systemRepository;
  final PermissionService permissionService;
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

  @override
  void initState() {
    super.initState();
    _auth.init(); // Splash: cek token di SharedPreferences.
  }

  @override
  void dispose() {
    _router.dispose();
    _auth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Provider: semua ChangeNotifier didaftarkan di sini (PRD bagian 6).
    // HealthProvider, MedicationProvider, CircleProvider, dan
    // NotificationProvider menyusul di Fase 2–4.
    return MultiProvider(
      providers: [
        Provider<PermissionService>.value(value: widget.permissionService),
        ChangeNotifierProvider<AuthProvider>.value(value: _auth),
        // ProxyProvider: SettingsProvider ikut tahu saat user login/logout.
        ChangeNotifierProxyProvider<AuthProvider, SettingsProvider>(
          create: (_) => SettingsProvider(widget.prefs),
          update: (_, auth, settings) => settings!..updateAuth(auth),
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
