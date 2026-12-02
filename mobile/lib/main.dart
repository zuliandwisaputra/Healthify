import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'core/api_client.dart';
import 'core/constants.dart';
import 'repositories/system_repo.dart';

void main() {
  final api = ApiClient();
  runApp(HealthifyApp(systemRepository: SystemRepository(api)));
}

class HealthifyApp extends StatefulWidget {
  const HealthifyApp({super.key, required this.systemRepository});

  final SystemRepository systemRepository;

  @override
  State<HealthifyApp> createState() => _HealthifyAppState();
}

class _HealthifyAppState extends State<HealthifyApp> {
  // Router dibuat sekali saja agar posisi navigasi tidak hilang saat rebuild.
  late final GoRouter _router = createRouter(
    systemRepository: widget.systemRepository,
  );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      routerConfig: _router,
    );
  }
}
