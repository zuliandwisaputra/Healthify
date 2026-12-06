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
- ChangeNotifier terpasang (lengkap 6): Auth, Settings, Health (ProxyProvider3), Medication, Circle (Fase 3), Notification (Fase 4).
- Data demo: `php artisan healthify:demo-data email@akun.com` (7 hari) atau `php artisan db:seed` (akun demo@healthify.test).
- Tes widget aplikasi penuh: tab lain tetap hidup di latar (StatefulShellRoute) → scroll pakai `Scrollable` yang `hitTestable()`, dan buka tab lewat `AppTabBar` (lihat helper `_openTab` di `test/app/phase2_screens_test.dart`).

### Keputusan Fase 3 (Circle & Tantangan)
- **Progres tantangan (1A)** = jumlah mentah langkah/air harian selama periode tantangan (`challenge_participants.total_progress`), leaderboard diurutkan dari total terbesar (nilai sama = peringkat sama) + info "x/y hari target tercapai". Dihitung ulang otomatis oleh `DailyLogObserver` → `App\Services\ChallengeProgress` setiap `daily_logs` disimpan/dihapus (hapus log lewat model, bukan query builder, agar observer jalan).
- **Pendamping (2A)**: ditetapkan oleh pemilik circle **atau** oleh yang didampingi sendiri; yang didampingi, pendamping, dan pemilik bisa mencabut. Pendamping melihat dosis hari ini lewat `GET /caregiver/patients/{id}/today` (404 jika bukan pendamping).
- **Privasi**: `user_settings.share_metrics` (default `score`,`steps`) berlaku ke semua circle; metrik yang tidak dibagikan dikirim `null` oleh `App\Services\CircleOverview` dan difilter ulang saat feed dibaca. Diatur dari layar Detail circle (CircleProvider → `PUT /settings`), bukan SettingsProvider.
- **Kode undangan** 6 karakter tanpa huruf/angka mirip (`App\Services\InviteCode`), dinormalisasi huruf besar; gabung dibatasi 10x/menit/user (`throttle:circle-join`). Pemilik tidak bisa keluar (harus hapus circle). Keluar/dikeluarkan ikut menghapus pendamping & keikutsertaan tantangan di circle itu.
- **Colek** maks. 3x/hari per pengirim→penerima (429 + pesan). Feed (`circle_activities`) dicatat oleh `App\Services\CircleFeed`; target langkah/air hanya sekali per hari. Push FCM untuk colek/disalip/anggota baru = **Fase 4**; realtime feed/leaderboard = **Fase 5** (Fase 3: muat saat layar dibuka + tarik-untuk-segarkan).
- Mobile: `CircleProvider` (#5) menyimpan data per circle/tantangan dalam `Loadable<T>` (`lib/core/load_state.dart`); `CircleRepository` & `ChallengeRepository` ditambahkan ke `HealthifyApp` (tes memakai `FakeCircleRepository`/`FakeChallengeRepository` di `test/helpers/fakes.dart`).
- Rute Circle ada di cabang tab Circle: `/circle/new`, `/circle/join`, `/circle/challenge/:challengeId(/edit)`, `/circle/caregiver/:userId`, `/circle/:id(/edit, /challenge/new)` — rute statis harus ditulis sebelum `:id`. Sub-layar dibuka dengan `pushNamed` agar kembali ke tab.
- Bottom sheet memakai `useRootNavigator: true` agar menutupi tab bar melayang.
- Data demo circle: `php artisan healthify:demo-data email@akun.com --circle` (circle "Keluarga Demo" + 2 akun demo, tantangan, feed, pendamping).

### Keputusan Fase 4 (FCM & Kotak Notifikasi)
- **Alamat HP = Firebase Installation ID (FID)**, bukan token FCM: `firebase_messaging` 17 men-deprecate `getToken/onTokenRefresh/deleteToken`, dan field `token` di FCM HTTP v1 deprecated. Aplikasi memakai `register()` / `onRegistered` / `unregister()` + meta-data manifest `firebase_messaging_installation_id_enabled=true`; server mengirim dengan field `fid` lewat `RawMessageFromArray` + `sendAll` (kreait 8.7 belum punya target fid). Tabel/endpoint tetap bernama `fcm_tokens` (kolom `token` berisi FID).
- Server: semua push lewat `App\Services\PushNotifier` (simpan ke `app_notifications` → kirim → hapus FID mati). Gateway = interface `App\Contracts\PushGateway` (`KreaitPushGateway`); `Tests\TestCase` memasang `FakePushGateway` untuk **semua** tes (`$this->push`). Kirim langsung (sinkron), tanpa queue worker.
- Pemicu: N1 `healthify:remind-medications`, N2 `healthify:flag-missed-doses`, N3 `healthify:remind-water` (scheduler tiap menit, `withoutOverlapping`) → wajib `php artisan schedule:work` di terminal kedua. N4–N6 lewat event (`NudgeSent`, `ChallengeOvertaken`, `MemberJoined`, `ChallengeCreated`, `ShouldDispatchAfterCommit`) + listener di `app/Listeners`. Notifikasi > 30 hari dipangkas `model:prune` 03.15.
- Aturan: N1 & N3 hanya untuk user yang punya HP terdaftar; N2, N4–N6 selalu masuk Kotak Notifikasi. Dosis terlewat setelah `MEDICATION_MISSED_AFTER_MINUTES` (default 30). N3 tiap 120 menit di jam bangun (default 07.00–21.00) atau buka puasa→sahur saat Mode Puasa (UI Mode Puasa = Fase 6), dicatat di `user_settings.water_reminded_at`. N5 hanya jika benar-benar disalip (bukan seri), maks. 1x/jam per tantangan per orang. Tombol aksi di notifikasi (FR-6.3) ditunda ke Fase 6.
- Endpoint tambahan di luar PRD: `PATCH /notifications/read-all`. Data FCM: `{type, route, id, notification_id}` (semua string); channel Android `healthify_reminders` (N1–N3, uji) & `healthify_circle` (N4–N6) — `NotificationType::androidChannel()` harus sama dengan `FcmService`.
- Rute tujuan: N1 `/medication`, N2 `/circle/caregiver/{pasien}`, N3 `/log`, N4 `/circle?select={circle}`, N5/N6 tantangan `/circle/challenge/{id}`, N6 anggota `/circle/{circle}`, uji `/home/notifications` (S15). Hanya rute yang diawali `/` yang dibuka (`appRoute`).
- Mobile: `FcmService` (interface `PushService`, tes memakai `FakePushService`) — foreground ditampilkan `flutter_local_notifications` (**dikunci 22.x**: 23.x butuh compileSdk 37; butuh core library desugaring). Notifikasi diketuk → `NotificationProvider.openMessage` menandai dibaca + `pendingRoute` → `HomeShell` membuka dengan `go`.
- Logout: `AuthProvider.addBeforeLogout` → NotificationProvider menghapus FID di server **sebelum** token Sanctum dicabut, lalu `unregister()`. Sesi 401 → hanya `unregister()` lokal.
- Kotak Notifikasi: geser = hapus dengan "Urungkan" (hapus ke server setelah SnackBar hilang). SnackBar beraksi di Flutter 3.47 bawaannya **menetap** (`persist`), jadi `showMessage` & layar ini memakai `persist: false`.
- Diagnosis: `php artisan healthify:check-fcm email@akun.com` (kirim notifikasi uji ke semua HP user).

### Keputusan Fase 5 (WebSocket / Reverb)
- **Laravel Reverb 1.14** + klien **`dart_pusher_channels` 1.3** (murni Dart). Satu koneksi per login: `PusherRealtimeService` (`lib/core/realtime_service.dart`), dibuka/ditutup `HealthifyApp._syncRealtime` mengikuti AuthProvider (hanya saat token berganti). Host = host `API_BASE_URL`; kunci publik, port & skema dari `GET /api/realtime/config` (endpoint tambahan di luar PRD). Izin channel: `POST /api/broadcasting/auth` (Sanctum, `withBroadcasting` di `bootstrap/app.php`). Putus → coba lagi 1–30 detik (eksponensial); tersambung ulang → subscribe ulang + data layar diambil ulang (`onReconnected`). `RealtimeService` service biasa, **bukan** ChangeNotifier (tetap 6).
- Channel privat & event (`broadcastAs` nama pendek): `circle.{id}` → `ActivityCreated`, `NudgeSent`, `MemberJoined`; `challenge.{id}` → `LeaderboardUpdated` (leaderboard lengkap; `is_me` dihitung ulang di HP); `caregiver.{pasien}` → `MedicationStatusChanged`. Otorisasi di `routes/channels.php`: anggota circle / anggota circle tantangan / pasien sendiri atau pendampingnya.
- Event = `ShouldBroadcastNow` + `ShouldDispatchAfterCommit` + `ShouldRescue`: tanpa queue worker, dikirim setelah commit, dan Reverb mati **tidak** menggagalkan CRUD (error hanya di-report; `client_options` timeout 2–3 detik).
- Pemicu: `CircleFeed::record` (semua item feed), `ChallengeProgress::refreshForUser` (hanya jika total berubah), ikut/keluar/ubah tantangan, keluar/dikeluarkan dari circle, `PATCH /medication-logs/{id}` (hanya jika status berubah), `healthify:flag-missed-doses` (dosis hari ini).
- Mobile: `CircleProvider` mendengarkan semua `circle.*` milik user setelah daftar circle dimuat (toast colek tampil di tab mana pun lewat `_NudgeToasts` di HomeShell); `challenge.*` & `caregiver.*` hanya selama S9/S12 terbuka (`watchChallenge`/`watchPatient`, dihitung per pendengar). `MedicationProvider` mendengarkan `caregiver.{saya}` agar dosis yang ditandai terlewat oleh scheduler ikut berubah di HP sendiri.
- Colek tidak dobel: saat WebSocket tersambung, banner FCM foreground bertipe `nudge` disembunyikan (`FcmService.hideForeground`, diatur di `main()`); Kotak Notifikasi tetap mencatat. WebSocket putus → banner FCM tampil seperti Fase 4.
- UI: `LiveBadge` (titik berdenyut 5x lalu diam, hemat baterai) + `LiveHighlight` (sorotan memudar 1,6 detik; item feed baru masuk 300 ms) di `lib/widgets/live_widgets.dart`; semuanya tanpa animasi saat "kurangi animasi". Offline → badge hilang + petunjuk tarik-untuk-segarkan.
- Tes: `HealthifyApp` & provider memakai `OfflineRealtimeService` bawaan; tes realtime memakai `FakeRealtimeService` (`emit`, `reconnect`, `status`) di `test/helpers/fakes.dart`. `phpunit.xml` memakai `BROADCAST_CONNECTION=null`; tes channel mengganti driver ke reverb di dalam tes.
- `KreaitPushGateway` me-resolve Firebase Messaging secara malas (Closure): service account belum diisi tidak lagi membuat colek/gabung circle error 500.
- Jalankan Reverb di **terminal ke-4**: `php artisan reverb:start --host=0.0.0.0 --port=8080`. Diagnosis: `php artisan healthify:check-realtime`. `REVERB_HOST=localhost` = alamat Laravel → Reverb (laptop yang sama); HP memakai IP dari `API_BASE_URL` + `REVERB_PORT`. Kunci acak dibuat `php artisan reverb:install`.

### Keputusan Fase 6 (Polish)
- **Mode Puasa** (`lib/models/fasting_mode.dart`): disimpan di SharedPreferences `fasting_mode` (JSON, ikut dihapus saat logout) dan dikirim lewat `PUT /settings` (`fasting_enabled`, `sahur_time`, `iftar_time`; backend sudah ada sejak Fase 4). Jumlah pengingat = rentang berbuka→sahur / 120 menit + 1 — **harus sama** dengan `WaterReminderSchedule` di server. Target air dibagi rata ke pengingat, dibulatkan 50 ml. Layar `/profile/fasting` (S14), petunjuk di kartu Minum air (Catat) & ikon bulan di Beranda.
- `SettingsRepository.fetchSettings()` mengembalikan `ServerSettings` (target + Mode Puasa). `SettingsProvider.syncWithServer()` saat login: nilai lokal yang belum pernah dikirim diunggah, selain itu nilai server dipakai. Simpan saat offline tetap tersimpan di HP (pesan "Akan disinkron saat online").
- **Grafik 7 hari** pakai **`fl_chart` 1.3.2** (murni Dart): `WeekChartCard` (`lib/widgets/week_chart.dart`) dengan pilihan Skor Sehat / Langkah, dipakai di Beranda & Riwayat (grafik buatan sendiri dihapus). Data `HealthProvider.lastSevenDays` (`DayStat`): hari ini dari catatan langsung + skor yang dihitung di aplikasi, hari lain dari riwayat (dimuat saat login & tarik-untuk-segarkan). Ketuk hari → tooltip menetap (`handleBuiltInTouches: false`); pembaca layar mendapat ringkasan per hari lewat `Semantics(container: true)`; tanpa animasi saat "kurangi animasi". Warna batang dari `weekChartColors` (≥ 3:1, dikunci `theme_test.dart`).
- **Ikon & splash**: gambar sumber di `mobile/assets/brand/` dibuat dari `BloomPainter` oleh `tool/brand_assets_test.dart` (tidak ikut `flutter test` biasa, tidak dibundel ke APK). Generator dev: `flutter_launcher_icons` 0.14.4 (ikon adaptif + monokrom Android 13) & `flutter_native_splash` 2.4.8 (Android ≤ 11 & 12+, warna tengah gradien header) — konfigurasi di `mobile/flutter_launcher_icons.yaml` & `mobile/flutter_native_splash.yaml`; hasil di `android/app/src/main/res` di-commit. Ubah logo → jalankan ulang ketiganya (`flutter test tool/brand_assets_test.dart`, `dart run flutter_launcher_icons`, `dart run flutter_native_splash:create`).
- **FR-6.3 (tombol aksi di notifikasi) tidak dikerjakan** — dicatat sebagai pengembangan lanjutan di laporan.
- Skor di Beranda diperbarui setelah disimpan ke server (jeda `scoreSaveDelay` 2 detik); tes yang menandai obat harus `pump(2 detik)` dulu.

### Keputusan Fase 7 (Laporan & APK release)
- APK release ditandatangani dari `mobile/android/key.properties` (contoh: `key.properties.example`); tanpa file itu build release memakai kunci debug. `key.properties`, `*.jks`, `*.keystore` tetap di `.gitignore` — password keystore **jangan** ditulis di chat/commit. SHA-1 keystore release wajib ditambahkan di Firebase lalu `google-services.json` diunduh ulang.
- `network_security_config.xml` mengizinkan `http://`/`ws://` (server laptop di Wi-Fi lokal tanpa TLS); rilis sungguhan → HTTPS/WSS dan `cleartextTrafficPermitted="false"`.
- Build: `flutter build apk --release --dart-define=API_BASE_URL=http://<IP laptop>:8000/api`.
- **Laporan (.docx) tidak di-commit**: repo publik dan laporan memuat NIM. Galeri screenshot di laporan dirender dari kode aplikasi + data demo; bukti dari perangkat (pemilih akun Google, notifikasi, demo 2 HP, terminal, Firebase Console, HeidiSQL) diisi pemilik di kotak kuning "[SISIPKAN SCREENSHOT]".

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
php artisan schedule:work                              # terminal ke-2 (Fase 4)
php artisan reverb:start --host=0.0.0.0 --port=8080    # terminal ke-4 (Fase 5)
php artisan test

# Mobile (dari folder mobile/)
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```
Emulator mengakses laptop lewat `10.0.2.2`; HP fisik lewat IP laptop di Wi-Fi yang sama.
