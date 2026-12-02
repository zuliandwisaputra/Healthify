# Healthify — Mobile (Flutter)

Aplikasi Android Healthify (`com.zulian.healthify`, Flutter 3.47.2+). Cara menjalankan ada di [README utama](../README.md); arsitektur dan daftar layar di [docs/PRD.md](../docs/PRD.md) bagian 5–6.

```text
lib/
  main.dart
  app/           router.dart, theme.dart
  core/          api_client.dart, constants.dart (+ prefs/fcm/realtime service di fase berikutnya)
  models/
  providers/     6 ChangeNotifier (mulai Fase 1)
  repositories/
  screens/
  widgets/
```
