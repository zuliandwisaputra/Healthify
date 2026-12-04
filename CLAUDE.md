# CLAUDE.md — Healthify

Panduan untuk Claude Code saat bekerja di repo ini. Spesifikasi lengkap: **`docs/PRD.md`** (baca seluruhnya sebelum menulis kode).

## Peran & konteks
Kamu adalah senior engineer Flutter + Laravel yang membantu membangun "Healthify" untuk Tugas Besar Pemrograman Mobile 1.
- Pemilik: mahasiswa D4 Rekayasa Perangkat Lunak, **Windows 11**, sudah bisa Laravel & dasar Flutter, masih pemula di terminal.
- MySQL lewat Laragon/XAMPP. Testing di emulator Android dan HP Android fisik.
- Bahasa komunikasi: **Indonesia**.

## Struktur repo (monorepo)
```
docs/PRD.md                 spesifikasi produk
design-system/healthify/    design system (ui-ux-pro-max) — baca MASTER.md sebelum membuat UI
mobile/                     aplikasi Flutter (applicationId com.zulian.healthify)
backend/                    Laravel 13 REST API + Sanctum (+ Reverb di Fase 5)
.claude/skills/             skill yang dipakai proyek ini
```

## Keputusan yang sudah diambil (2 Des 2026)
- **Laravel 13** (bukan 12 seperti tertulis di PRD) — butuh PHP ≥ 8.3.
- **Flutter minimal 3.47.2 / Dart 3.13** (versi di laptop pemilik). `pubspec.yaml` memakai `sdk: ^3.13.0`; jangan pakai paket yang butuh Flutter > 3.47.
- **Desain** mengikuti `design-system/healthify/MASTER.md`, termasuk bagian "Penyesuaian Healthify" (gaya **"Daun" / Opsi E**: hijau hutan `#1F5C46`, krem `#F7F5EE`, aksen lime `#D9F99D`, font Plus Jakarta Sans). Detail di bagian "Keputusan desain" di bawah.
- **minSdk 24** (bukan 23 seperti PRD): Flutter 3.47 tidak lagi mendukung API 23.
- **Zona waktu server** `APP_TIMEZONE=Asia/Jakarta` (jadwal obat/air memakai jam lokal).
- **Laravel Boost** terpasang (dev) di `backend/`: `backend/CLAUDE.md` + skill `laravel-best-practices`, `testing-best-practices`. Jika aturan Boost bertentangan dengan dokumen ini, **dokumen ini yang menang**, khususnya:
  - komentar singkat bahasa Indonesia di kode fitur yang dinilai **tetap wajib** (aturan 6), walau Boost menyarankan PHPDoc saja;
  - endpoint mengikuti PRD bagian 7 **tanpa versi** (`/api/...`, bukan `/api/v1/...`).

### Keputusan Fase 1 (Auth + SharedPreferences)
- SharedPreferences memakai **`SharedPreferencesWithCache`** dengan allowList 8 key PRD (`lib/core/prefs_service.dart`); API lama `SharedPreferences.getInstance()` jangan dipakai.
- Logout menghapus semua key user **kecuali `theme_mode`** (dihapus lewat "Reset pengaturan").
- Onboarding: tinggi/tanggal lahir/jenis kelamin → `PUT /api/me`; target → `daily_goals` (lokal); berat badan → `AppUser.initialWeightKg` (lokal). **Fase 2 wajib menyinkronkan** `daily_goals` ke `user_settings` dan `initialWeightKg` ke `daily_logs`.
- `users.profile_completed` (birth_date + height_cm terisi) menentukan apakah user lama melewati onboarding saat login ulang.
- Firebase Android memakai plugin Gradle `com.google.gms.google-services` 4.4.4 + `google-services.json` (tanpa FlutterFire CLI / `firebase_options.dart`).
- **compileSdk maksimal 36** (batas Android Gradle Plugin 9.1.0 bawaan Flutter 3.47). Paket yang menuntut compileSdk 37 tidak boleh dipakai; karena itu `permission_handler` dikunci di **12.x** (13.x butuh SDK 37). Cek `compileSdk` plugin Android sebelum menambah paket.
- Server: `FirebaseTokenVerifier` (interface) agar tes memakai verifier palsu; endpoint login dibatasi 10x/menit/IP; pesan validasi & error API berbahasa Indonesia (`lang/id`).
- Tes widget memakai `usePhoneScreen(tester)` (test/helpers/fakes.dart) agar ukuran layar seperti HP.

### Keputusan Fase 2 (CRUD inti)
- **Skor Sehat** ada di dua tempat yang harus identik: `mobile/lib/core/health_score.dart` dan `backend/app/Support/HealthScore.php` (dipakai data demo). Kasus ujinya sama persis di `test/core/health_score_test.dart` & `tests/Unit/HealthScoreTest.php` — ubah keduanya bersamaan. Tidur < 7 jam: jam/7; > 9 jam: 9/jam. Komponen belum dicatat = 0. Skor dihitung di aplikasi lalu dikirim lewat `PUT /daily-logs/{date}` (`health_score`), hanya untuk hari ini.
- **Langkah**: sensor (`pedometer`) memberi total sejak HP menyala; aplikasi menghitung selisih selama aplikasi terbuka lalu `POST /steps/sync {steps_delta}` tiap 15 menit & saat aplikasi ke latar. Emulator tidak punya sensor → isi manual.
- **Tanggal tanpa jam** (`log_date`, `start_date`, `end_date`) memakai cast `App\Casts\DateOnly` (disimpan `Y-m-d`) agar query & unique sama di MySQL dan SQLite tes.
- Tambahan kolom di luar PRD: `daily_logs.bed_time/wake_time` (agar tidur bisa diedit), `medication_logs.reminded_at` (untuk scheduler Fase 4).
- **Dosis** (`medication_logs`) dibuat oleh `App\Services\MedicationScheduler` (idempoten); obat baru tidak membuat dosis yang jamnya sudah lewat. Fase 4 memakai service yang sama.
- Data milik user lain → **404** (`Response::denyAsNotFound()` di policy), bukan 403.
- **Kartu Darurat** tidak punya ChangeNotifier sendiri (PRD hanya 6): layar memakai `EmergencyRepository` lewat `Provider<EmergencyRepository>`; cache offline di `emergency_card_cache`.
- ChangeNotifier terpasang: Auth, Settings, Health (ProxyProvider3), Medication. Sisa: Circle (Fase 3), Notification (Fase 4).
- Data demo: `php artisan healthify:demo-data email@akun.com` (7 hari) atau `php artisan db:seed` (akun demo@healthify.test).
- Tes widget aplikasi penuh: tab lain tetap hidup di latar (StatefulShellRoute) → scroll pakai `Scrollable` yang `hitTestable()`, dan buka tab lewat `AppTabBar` (lihat helper `_openTab` di `test/app/phase2_screens_test.dart`).

### Keputusan desain "Daun" (4 Des 2026)
- Pemilik memilih **Opsi E "Daun"** untuk seluruh aplikasi (menggantikan desain cyan + Atkinson Hyperlegible dan percobaan "Kaca iOS" yang tidak jadi dipakai).
- Font **Plus Jakarta Sans** (OFL) dibundel di `mobile/assets/fonts` (statis 400–800, subset Latin). Tema memakai `textTheme.apply(fontFamily: ...)` agar judul AppBar/dialog ikut font ini.
- Warna & token ada di `AppPalette` (`lib/app/theme.dart`, `AppPalette.of(context)`); jangan menulis warna hex langsung di layar kecuali dekorasi khusus (Login, kartu Minum air).
- Komponen dasar di `lib/widgets/surface.dart`: `AppPage`, `LeafHeader`, `HeaderBar`, `HeaderButton`, `OverlapUp`, `AppCard`, `CardList`/`ListRow`, `TintIcon`, `SoftBar`, `SectionHeader`, `pagePadding`/`bodyPadding`. Tab bar: `AppTabBar` di `lib/screens/shell/home_shell.dart`.
- Layar tab (Beranda, Catat, Circle, Obat, Profil) memakai `LeafHeader` + `AppPage(headerStatusBar: true)`; sub-layar memakai `Scaffold` + `AppBar` biasa dengan `pagePadding(context, hasAppBar: true)` (tab bar melayang menutupi isi tanpa padding ini).
- **Logo = tiga lingkaran "bloom"** (`BloomPainter` di `lib/widgets/brand_mark.dart`), **bukan hati** (pemilik: terlalu terasa aplikasi medis).
- Kontras warna dikunci `test/app/theme_test.dart`; target sentuh & kontras layar diuji `meetsGuideline` di `test/app/phase2_screens_test.dart`.

## Aturan kerja
1. Kerjakan **per fase** sesuai PRD bagian 10, jangan lompat. Di awal setiap fase tulis rencana singkat (file yang dibuat/diubah), lalu tunggu pemilik bilang **"lanjut"**.
2. Sebelum menambah package, cek versi stabil terbaru dan API-nya (terutama google_sign_in, firebase_messaging, flutter_local_notifications, dart_pusher_channels, laravel/reverb, kreait/laravel-firebase). Jangan pakai API deprecated.
3. Wajib ada (kriteria nilai): provider (6 ChangeNotifier sesuai PRD), shared_preferences (simpan, ambil, hapus), CRUD MySQL lewat Laravel API, Google Sign-In via Firebase Auth, FCM otomatis dari server, WebSocket (Laravel Reverb) di 3 layar.
4. Lapisan: `screens -> providers -> repositories -> core/api_client`. **Widget tidak boleh memanggil HTTP langsung.**
5. Jangan taruh secret di kode. `google-services.json`, service account Firebase, dan `.env` masuk `.gitignore`; sediakan `.env.example`.
6. Beri komentar singkat **bahasa Indonesia** di kode yang menerapkan SharedPreferences, CRUD, Google Sign-In, FCM, Provider, dan WebSocket (akan dikutip di laporan).
7. Di akhir setiap fase: jalankan `flutter analyze`, `flutter test`, dan `php artisan test`, perbaiki error, lalu berikan:
   a. ringkasan perubahan, b. perintah Windows langkah demi langkah, c. langkah manual Firebase Console (jika ada), d. daftar screenshot untuk laporan, e. pesan commit Git.
8. Kalau ada yang ambigu di PRD, **tanya dulu**, jangan menebak.

## Skill proyek (`.claude/skills/`)
| Skill | Kapan dipakai |
|---|---|
| `ui-ux-pro-max` | Setiap membuat/mengubah layar: cek `design-system/healthify/MASTER.md`, lalu `python .claude/skills/ui-ux-pro-max/scripts/search.py "<query>" --stack flutter` |
| `flutter-animations` | Animasi (ring skor, transisi, daftar), wajib hormati reduced motion |
| `flutter-apply-architecture-best-practices` | Struktur provider/repository |
| `flutter-setup-declarative-routing` | go_router, StatefulShellRoute, deep link notifikasi |
| `flutter-implement-json-serialization` | Model `fromJson`/`toJson` |
| `flutter-build-responsive-layout`, `flutter-fix-layout-issues` | Layout & overflow |
| `flutter-add-widget-test`, `dart-add-unit-test` | Tes widget & unit (rumus Skor Sehat, dll.) |
| `dart-run-static-analysis`, `dart-resolve-package-conflicts` | `flutter analyze`, konflik versi paket |
| `backend/.claude/skills/laravel-best-practices` | Migrasi, model, Form Request, policy, scheduler (Laravel Boost) |
| `backend/.claude/skills/testing-best-practices` | Feature test endpoint API (Laravel Boost) |

Sumber skill: ui-ux-pro-max (github.com/nextlevelbuilder/ui-ux-pro-max-skill, MIT), flutter-animations (github.com/madteacher/mad-agents-skills, MIT), skill `flutter-*`/`dart-*` (github.com/flutter/skills, BSD), Laravel Boost (laravel/boost, MIT).

## Perintah umum
```bash
# Backend (dari folder backend/)
php artisan serve --host=0.0.0.0 --port=8000
php artisan test

# Mobile (dari folder mobile/)
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```
Emulator mengakses laptop lewat `10.0.2.2`; HP fisik lewat IP laptop di Wi-Fi yang sama.
