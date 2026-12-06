# PRD Healthify — Aplikasi Kesehatan Mobile

Dec 2, 2026 · @Zulian Dwi Saputra

## 1. Ringkasan Produk

Healthify adalah aplikasi kesehatan Android berbasis Flutter yang membuat pengguna sehat bareng orang terdekatnya, bukan sendirian. Kalau Samsung Health fokus ke data pribadi dari sensor dan jam tangan, Healthify fokus ke tiga hal: satu Skor Sehat harian yang mudah dibaca, lingkaran keluarga/teman yang saling memantau secara realtime, dan pengingat obat dengan mode pendamping (caregiver).

**Tujuan produk**

- Membantu pengguna membangun kebiasaan sehat harian: jalan kaki, minum air, tidur, mood, dan minum obat tepat waktu.

- Membuat anggota keluarga bisa saling mengingatkan, misalnya anak memantau orang tua yang wajib minum obat rutin.

- Memenuhi seluruh kriteria Tugas Besar Pemrograman Mobile 1 (Semester Ganjil 2026/2027), termasuk bonus WebSocket.

**Pembeda utama dari Samsung Health**

| Aspek         | Samsung Health                      | Healthify                                                       |
|---------------|-------------------------------------|-----------------------------------------------------------------|
| Fokus         | Data pribadi dari sensor & wearable | Kebiasaan harian + dukungan sosial keluarga                     |
| Ringkasan     | Banyak kartu metrik terpisah        | Satu Skor Sehat 0–100 per hari                                  |
| Sosial        | Leaderboard langkah antar teman     | Health Circle: feed realtime, tombol Colek, mode pendamping     |
| Obat          | Pengingat obat pribadi              | Pengingat + pendamping otomatis diberi tahu kalau obat terlewat |
| Konteks lokal | Umum/global                         | Mode Puasa (jadwal minum ikut sahur–berbuka), bahasa Indonesia  |

Healthify bukan alat medis dan tidak memberi diagnosis. Semua angka bersifat pencatatan dan motivasi.

## 2. Ide & Rekomendasi Fitur

Ada 8 fitur inti dan 3 fitur tambahan; setiap fitur inti sengaja dipilih supaya sekaligus menutup satu atau lebih kriteria penilaian TUBES.

**Fitur inti (MVP)**

| \#  | Fitur                                                                                                                   | Kenapa beda                                              | Kriteria TUBES yang ditutup                       |
|-----|-------------------------------------------------------------------------------------------------------------------------|----------------------------------------------------------|---------------------------------------------------|
| F1  | **Skor Sehat Harian** — angka 0–100 dari langkah, air, tidur, mood, dan kepatuhan obat                                  | Satu angka yang langsung dipahami, bukan belasan kartu   | Provider (state global), CRUD (Read)              |
| F2  | **Catat Harian** — langkah (sensor pedometer), air, tidur, berat badan, mood & energi                                   | Mood ikut dicatat, lalu dikaitkan dengan tidur/aktivitas | CRUD (Create/Update), Provider                    |
| F3  | **Health Circle** — grup keluarga/teman lewat kode undangan, feed aktivitas live                                        | Sehat bareng, bukan sendirian                            | CRUD, WebSocket (layar 1)                         |
| F4  | **Colek (Nudge)** — satu tombol untuk menyemangati anggota circle                                                       | Interaksi sosial ringan khas Indonesia                   | FCM (dipicu user lain), WebSocket                 |
| F5  | **Tantangan Bareng** — tantangan grup (mis. 7 hari 8.000 langkah) dengan leaderboard live                               | Leaderboard bergerak saat teman mencatat                 | CRUD, WebSocket (layar 2), FCM saat disalip       |
| F6  | **Pengingat Obat + Mode Pendamping** — jadwal obat, tandai sudah diminum; pendamping diberi tahu jika terlewat 30 menit | Cocok untuk orang tua dengan obat rutin                  | CRUD penuh, FCM terjadwal, WebSocket (layar 3)    |
| F7  | **Minum Air Pintar + Mode Puasa** — target air harian; saat Mode Puasa aktif, pengingat pindah ke jam berbuka–sahur     | Konteks lokal yang tidak ada di Samsung Health           | SharedPreferences (simpan setting), FCM terjadwal |
| F8  | **Kartu Darurat** — golongan darah, alergi, kontak darurat; bisa dibuka tanpa internet                                  | Tetap bisa diakses saat sinyal hilang                    | CRUD + cache SharedPreferences                    |

**Fitur tambahan (kalau waktu cukup)**

- **Insight sederhana**: aturan seperti “3 hari tidur \< 6 jam, mood rata-rata turun” ditampilkan sebagai kartu di Beranda.

- **Streak & lencana**: hari berturut-turut Skor Sehat ≥ 70 membuka lencana.

- **Catat makan lokal**: daftar makanan Indonesia (nasi padang, gorengan, soto) dengan perkiraan kalori.

**Pemetaan ke rubrik TUBES PM1**

| Kriteria (bobot)           | Target “Sangat Baik”                        | Cara Healthify memenuhinya                                                                   |
|----------------------------|---------------------------------------------|----------------------------------------------------------------------------------------------|
| Langkah pembuatan (30)     | Semua tahap terdokumentasi                  | Roadmap fase 0–7 di bagian 10, tiap fase ada screenshot bukti                                |
| Jumlah UI & navigasi (10)  | ≥ 6 UI saling terhubung                     | 15 layar, bottom navigation 5 tab + deep link dari notifikasi                                |
| Shared Preferences (10)    | Simpan, ambil, hapus                        | Token, onboarding, tema, target harian, Mode Puasa, cache Kartu Darurat; dihapus saat logout |
| CRUD MySQL (10)            | Create, Read, Update, Delete penuh          | Catatan harian, obat, circle, tantangan, kartu darurat lewat Laravel API                     |
| Google Sign-In (10)        | Login + logout lancar                       | Firebase Auth → token diverifikasi Laravel → token Sanctum                                   |
| Push notification FCM (10) | Berbagai skenario, bukan hanya kirim manual | 6 skenario otomatis dari server (lihat bagian 8)                                             |
| Provider (10)              | \> 1 ChangeNotifier dengan peran jelas      | 6 ChangeNotifier                                                                             |
| WebSocket (bonus +10)      | \> 1 layar realtime dipicu perangkat lain   | 3 layar: Circle Feed, Leaderboard, Status Obat Pendamping                                    |

## 3. Aktor, Persona & User Stories

Healthify punya tiga aktor: Pengguna, Pendamping, dan Sistem (server terjadwal). Pendamping bukan akun terpisah, melainkan peran di dalam sebuah circle.

| Aktor                  | Siapa                                                                     | Yang dilakukan                                                           |
|------------------------|---------------------------------------------------------------------------|--------------------------------------------------------------------------|
| Pengguna               | Mahasiswa/pekerja 18–40 tahun yang ingin hidup lebih sehat                | Mencatat harian, ikut tantangan, mencolek teman                          |
| Pendamping (caregiver) | Anggota circle yang diberi peran pendamping, mis. anak untuk orang tuanya | Memantau status obat & skor anggota yang didampingi, menerima peringatan |
| Sistem                 | Laravel scheduler + event server                                          | Mengirim pengingat terjadwal, menyiarkan event realtime                  |

**Persona**

- **Raka, 21, mahasiswa**: sering begadang, lupa minum. Butuh pengingat dan dorongan teman kos lewat tantangan langkah.

- **Bu Sari, 54, ibu rumah tangga**: minum obat darah tinggi dua kali sehari. Anaknya, Dinda, ingin tahu kalau ibunya lupa minum obat.

**User stories**

1.  Sebagai pengguna, saya ingin masuk dengan akun Google agar tidak perlu membuat password baru.

2.  Sebagai pengguna, saya ingin melihat satu Skor Sehat di Beranda agar langsung tahu kondisi hari ini.

3.  Sebagai pengguna, saya ingin mencatat air, tidur, berat badan, dan mood dalam beberapa ketukan.

4.  Sebagai pengguna, saya ingin langkah terhitung otomatis dari sensor HP.

5.  Sebagai pengguna, saya ingin membuat circle dan mengundang keluarga lewat kode 6 karakter.

6.  Sebagai pengguna, saya ingin mencolek teman di circle dan teman langsung mendapat notifikasi.

7.  Sebagai pengguna, saya ingin melihat leaderboard tantangan berubah saat teman mencatat langkah, tanpa refresh.

8.  Sebagai pengguna, saya ingin mengatur jadwal obat dan mendapat pengingat tepat waktu.

9.  Sebagai pendamping, saya ingin diberi tahu kalau anggota yang saya dampingi belum minum obat 30 menit setelah jadwal.

10. Sebagai pendamping, saya ingin melihat status “sudah diminum” berubah realtime di layar saya.

11. Sebagai pengguna yang berpuasa, saya ingin pengingat minum hanya muncul antara berbuka dan sahur.

12. Sebagai pengguna, saya ingin Kartu Darurat tetap bisa dibuka saat offline.

13. Sebagai pengguna, saya ingin pengaturan (tema, target, Mode Puasa) tetap tersimpan setelah aplikasi ditutup, dan terhapus saat logout.

## 4. Kebutuhan Fungsional

Kebutuhan dibagi 9 modul; P0 wajib ada untuk TUBES, P1 dikerjakan kalau P0 sudah stabil, P2 opsional.

**M1 — Autentikasi & Onboarding (P0)**

- FR-1.1 Login hanya dengan Google Sign-In melalui Firebase Auth.

- FR-1.2 Setelah login, aplikasi mengirim Firebase ID token ke POST /api/auth/firebase; server memverifikasi, membuat/memperbarui user, lalu mengembalikan token Sanctum.

- FR-1.3 Token Sanctum, data profil singkat, dan status onboarding disimpan di SharedPreferences; aplikasi langsung ke Beranda saat dibuka lagi.

- FR-1.4 Onboarding 3 langkah: data dasar (tinggi, berat, tanggal lahir), target harian, izin notifikasi & sensor aktivitas.

- FR-1.5 Logout: sign out Firebase + Google, hapus token FCM di server, panggil POST /api/auth/logout, lalu hapus semua key SharedPreferences milik user.

**M2 — Beranda & Skor Sehat (P0)**

- FR-2.1 Beranda menampilkan Skor Sehat hari ini, ring progres tiap metrik, dan obat berikutnya.

- FR-2.2 Skor dihitung di aplikasi (HealthProvider) dan juga disimpan ke server agar bisa dilihat circle.

- FR-2.3 Grafik 7 hari skor dan langkah (fl_chart).

| Komponen skor | Bobot | Nilai penuh jika                                |
|---------------|-------|-------------------------------------------------|
| Langkah       | 25    | langkah ≥ target (default 8.000)                |
| Air           | 20    | air ≥ target (default 2.000 ml)                 |
| Tidur         | 20    | 7–9 jam; berkurang proporsional di luar rentang |
| Mood          | 15    | mood 5 dari skala 1–5                           |
| Obat          | 20    | semua dosis hari ini ditandai diminum           |

Tiap komponen = bobot × min(capaian/target, 1). Jika user tidak punya jadwal obat, total 80 poin lainnya diskalakan ke 100.

**M3 — Catat Harian (P0)**

- FR-3.1 Langkah dibaca dari sensor (package pedometer) dan disinkron ke server tiap 15 menit saat aplikasi aktif.

- FR-3.2 Tambah air dengan tombol cepat 150/250/500 ml; bisa dihapus jika salah input (Delete).

- FR-3.3 Catat tidur (jam tidur & bangun), berat badan, mood & energi (1–5) + catatan singkat.

- FR-3.4 Riwayat per tanggal bisa diedit dan dihapus.

**M4 — Health Circle & Colek (P0)**

- FR-4.1 Buat circle (nama, ikon) dan dapat kode undangan 6 karakter; gabung dengan memasukkan kode.

- FR-4.2 Pemilik circle bisa mengganti nama, mengeluarkan anggota, menetapkan peran pendamping, atau menghapus circle.

- FR-4.3 Feed aktivitas: “Dinda mencapai 8.000 langkah”, “Bu Sari sudah minum obat pagi”. Feed bertambah realtime.

- FR-4.4 Tombol Colek pada anggota (maks. 3 colek per orang per hari) → push notification + toast realtime jika aplikasi penerima terbuka.

- FR-4.5 Pengaturan privasi per user: metrik mana yang dibagikan ke circle (default: skor dan langkah saja).

**M5 — Tantangan Bareng (P1)**

- FR-5.1 Buat tantangan dalam circle: jenis (langkah/air), target harian, durasi 3–30 hari.

- FR-5.2 Anggota bisa bergabung/keluar; pembuat bisa mengedit sebelum mulai dan menghapus.

- FR-5.3 Leaderboard terurut total progres, diperbarui realtime saat peserta mana pun mencatat.

- FR-5.4 Notifikasi “Kamu disalip Raka!” saat peringkat turun.

**M6 — Obat & Mode Pendamping (P0)**

- FR-6.1 CRUD obat: nama, dosis, catatan, jam minum (bisa lebih dari satu), hari aktif, tanggal mulai/selesai.

- FR-6.2 Server mengirim pengingat FCM tepat di jam jadwal.

- FR-6.3 User menandai dosis “diminum” atau “dilewati” dari aplikasi atau langsung dari tombol di notifikasi (P1).

- FR-6.4 Jika 30 menit setelah jadwal belum ditandai, server mengirim FCM ke pendamping.

- FR-6.5 Layar Pendamping menampilkan status dosis hari ini milik anggota yang didampingi, berubah realtime.

**M7 — Air Pintar & Mode Puasa (P1)**

- FR-7.1 Pengingat minum tiap 2 jam di jam bangun (default 07.00–21.00), bisa diubah.

- FR-7.2 Mode Puasa: user isi jam sahur & berbuka; pengingat hanya dikirim di rentang berbuka–sahur, dan target air dibagi ke rentang itu.

- FR-7.3 Status Mode Puasa disimpan di SharedPreferences dan disinkron ke server agar scheduler tahu.

**M8 — Kartu Darurat (P0)**

- FR-8.1 CRUD kartu: golongan darah, alergi, kondisi penting, obat rutin, 1–3 kontak darurat.

- FR-8.2 Salinan kartu disimpan di SharedPreferences agar bisa dibuka offline; tombol telepon kontak darurat.

**M9 — Profil, Pengaturan & Kotak Notifikasi (P0)**

- FR-9.1 Ubah profil dan target harian.

- FR-9.2 Tema terang/gelap/sistem dan satuan (kg/lb), tersimpan di SharedPreferences.

- FR-9.3 Kotak notifikasi: riwayat notifikasi dari server, tandai dibaca, hapus.

- FR-9.4 Tap notifikasi membuka layar terkait (obat, circle, tantangan).

## 5. Daftar Layar & Navigasi

Healthify punya 15 layar, jauh di atas syarat minimal 6; navigasi utama memakai bottom navigation 5 tab: Beranda, Catat, Circle, Obat, Profil.

| \#  | Layar                           | Dibuka dari               | Isi utama                                                     | Realtime?                    |
|-----|---------------------------------|---------------------------|---------------------------------------------------------------|------------------------------|
| S1  | Splash                          | Saat app dibuka           | Cek token di SharedPreferences → Login / Onboarding / Beranda | —                            |
| S2  | Login                           | Splash, setelah logout    | Tombol “Masuk dengan Google”                                  | —                            |
| S3  | Onboarding (3 langkah)          | Login pertama kali        | Data dasar, target, izin                                      | —                            |
| S4  | Beranda                         | Tab 1                     | Skor Sehat, ring metrik, obat berikutnya, grafik 7 hari       | —                            |
| S5  | Catat Harian                    | Tab 2                     | Langkah, air, tidur, berat, mood; pilih tanggal               | —                            |
| S6  | Riwayat & Detail Metrik         | Beranda/Catat             | Daftar per tanggal, edit, hapus                               | —                            |
| S7  | Circle (daftar + feed)          | Tab 3                     | Daftar circle, feed aktivitas, tombol Colek                   | Ya                           |
| S8  | Detail Circle & Anggota         | S7                        | Anggota, kode undangan, peran pendamping, privasi             | Ya (status online/aktivitas) |
| S9  | Tantangan & Leaderboard         | S8                        | Progres, peringkat, gabung/keluar                             | Ya                           |
| S10 | Obat (daftar + jadwal hari ini) | Tab 4                     | Dosis hari ini, tandai diminum                                | —                            |
| S11 | Form Obat                       | S10                       | Tambah/edit obat & jam                                        | —                            |
| S12 | Pantau Pendamping               | S8 / notifikasi           | Status dosis anggota yang didampingi                          | Ya                           |
| S13 | Kartu Darurat                   | Profil / shortcut Beranda | Lihat & edit kartu, telepon kontak                            | —                            |
| S14 | Profil & Pengaturan             | Tab 5                     | Profil, target, tema, Mode Puasa, logout                      | —                            |
| S15 | Kotak Notifikasi                | Ikon lonceng di Beranda   | Riwayat notifikasi, tandai dibaca, hapus                      | —                            |

**Aturan navigasi**

- Pakai go_router dengan rute bernama (/home, /circle/:id, /challenge/:id, /caregiver/:userId, dll.) supaya notifikasi bisa membuka layar tertentu.

- Bottom navigation memakai StatefulShellRoute agar posisi scroll tiap tab tidak hilang.

- Guard rute: tanpa token → Login; token ada tapi onboarding belum selesai → Onboarding.

- Tombol kembali Android berperilaku wajar di semua layar.

## 6. Arsitektur Teknis

Aplikasi Flutter berbicara ke satu backend Laravel: REST API untuk CRUD MySQL, Laravel Reverb untuk WebSocket, dan Firebase hanya untuk login Google serta pengiriman push notification.

![arsitektur Healthify · Flutter, Laravel, Firebase](media/arsitektur.png)

arsitektur Healthify · Flutter, Laravel, Firebase

Semua data lewat Laravel; Firebase hanya dipakai untuk login Google dan sebagai jalur push ke HP.

**Tech stack**

| Lapisan            | Teknologi                                                     | Fungsi                                  |
|--------------------|---------------------------------------------------------------|-----------------------------------------|
| Mobile             | Flutter (Dart), target Android                                | UI 15 layar                             |
| State global       | provider (ChangeNotifier)                                     | Wajib rubrik                            |
| Penyimpanan lokal  | shared_preferences                                            | Token, setting, cache                   |
| Auth               | firebase_core, firebase_auth, google_sign_in                  | Login Google                            |
| Push               | firebase_messaging, flutter_local_notifications               | Terima FCM, tampilkan saat app di depan |
| Realtime           | dart_pusher_channels (klien protokol Pusher untuk Reverb)     | Subscribe channel WebSocket             |
| HTTP & lain        | dio, go_router, fl_chart, pedometer, permission_handler, intl | API, navigasi, grafik, sensor           |
| Backend            | Laravel 12 + Sanctum                                          | REST API, auth token                    |
| Database           | MySQL 8 (lewat Laragon/XAMPP saat development)                | CRUD                                    |
| WebSocket server   | Laravel Reverb                                                | Broadcast event ke channel privat       |
| Firebase di server | kreait/laravel-firebase                                       | Verifikasi ID token, kirim FCM HTTP v1  |
| Scheduler          | php artisan schedule:work                                     | Pengingat obat, air, cek obat terlewat  |

**ChangeNotifier (6 buah, peran jelas)**

| Provider             | Mengelola                                                               |
|----------------------|-------------------------------------------------------------------------|
| AuthProvider         | Status login, user aktif, login/logout Google, token                    |
| SettingsProvider     | Tema, satuan, target harian, Mode Puasa (baca/tulis SharedPreferences)  |
| HealthProvider       | Catatan harian, langkah dari sensor, perhitungan Skor Sehat             |
| MedicationProvider   | Daftar obat, dosis hari ini, tandai diminum, status pendamping realtime |
| CircleProvider       | Circle, anggota, feed realtime, colek, tantangan & leaderboard realtime |
| NotificationProvider | Kotak notifikasi, badge belum dibaca, token FCM                         |

Semua provider didaftarkan di MultiProvider pada main.dart; ChangeNotifierProxyProvider dipakai agar provider lain ikut tahu saat AuthProvider berganti user.

**Key SharedPreferences**

| Key                  | Tipe                                         | Disimpan saat                  | Dihapus saat     |
|----------------------|----------------------------------------------|--------------------------------|------------------|
| auth_token           | String                                       | Login berhasil                 | Logout           |
| user_profile         | String (JSON)                                | Login / ubah profil            | Logout           |
| onboarding_done      | bool                                         | Onboarding selesai             | Logout           |
| theme_mode           | String                                       | Ubah tema                      | Reset pengaturan |
| daily_goals          | String (JSON)                                | Ubah target                    | Logout           |
| fasting_mode         | String (JSON: aktif, jam sahur, jam berbuka) | Ubah Mode Puasa                | Logout           |
| emergency_card_cache | String (JSON)                                | Kartu Darurat disimpan/diambil | Logout           |
| last_step_sync       | int (epoch)                                  | Tiap sinkron langkah           | Logout           |

**Struktur folder Flutter**

lib/  
main.dart  
app/ (router.dart, theme.dart)  
core/ (api_client.dart, prefs_service.dart, fcm_service.dart, realtime_service.dart, constants.dart)  
models/  
providers/  
repositories/ (auth_repo.dart, health_repo.dart, medication_repo.dart, circle_repo.dart, ...)  
screens/ (splash, auth, onboarding, home, log, circle, challenge, medication, caregiver, emergency, profile, notifications)  
widgets/

## 7. Skema Database & Endpoint API

Database MySQL berisi 17 tabel aplikasi (di luar tabel bawaan Laravel); semua tabel punya id, created_at, updated_at, dan foreign key memakai ON DELETE CASCADE kecuali disebut lain.

**Tabel**

| Tabel                               | Kolom penting                                                                                                                                           | Catatan                                   |
|-------------------------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------|-------------------------------------------|
| users                               | firebase_uid (unique), name, email, avatar_url, birth_date, gender, height_cm                                                                           | Dibuat saat login pertama                 |
| user_settings                       | user_id, step_goal, water_goal_ml, sleep_goal_min, wake_start, wake_end, fasting_enabled, sahur_time, iftar_time, share_metrics (JSON)                  | 1 baris per user                          |
| fcm_tokens                          | user_id, token (unique), device_name                                                                                                                    | Satu user bisa banyak perangkat           |
| daily_logs                          | user_id, log_date, steps, water_ml, sleep_minutes, weight_kg, mood (1–5), energy (1–5), note, health_score                                              | Unique (user_id, log_date)                |
| water_entries                       | user_id, log_date, amount_ml, logged_at                                                                                                                 | Agar input air bisa dihapus satu per satu |
| medications                         | user_id, name, dosage, notes, start_date, end_date, days_of_week (JSON), is_active                                                                      |                                           |
| medication_times                    | medication_id, time                                                                                                                                     | Bisa \> 1 jam per obat                    |
| medication_logs                     | medication_id, user_id, scheduled_at, status (pending/taken/skipped/missed), taken_at, caregiver_notified_at                                            | Dibuat scheduler tiap hari                |
| circles                             | owner_id, name, icon, invite_code (unique, 6 karakter)                                                                                                  |                                           |
| circle_members                      | circle_id, user_id, role (owner/member), joined_at                                                                                                      | Unique (circle_id, user_id)               |
| caregiver_links                     | circle_id, caregiver_id, patient_id                                                                                                                     | Pendamping → yang didampingi              |
| circle_activities                   | circle_id, user_id, type, payload (JSON)                                                                                                                | Sumber feed                               |
| nudges                              | circle_id, from_user_id, to_user_id, message                                                                                                            | Batas 3 per hari per pasangan             |
| challenges + challenge_participants | challenges: circle_id, creator_id, title, metric (steps/water), daily_target, start_date, end_date. participants: challenge_id, user_id, total_progress |                                           |
| emergency_cards                     | user_id (unique), blood_type, allergies, conditions, routine_meds, contacts (JSON)                                                                      |                                           |
| app_notifications                   | user_id, type, title, body, data (JSON), read_at                                                                                                        | Kotak notifikasi                          |

**Endpoint REST** (prefix /api, semua kecuali login memakai Authorization: Bearer \<token Sanctum\>)

| Modul          | Endpoint                                                                                                                                                                                   | CRUD               |
|----------------|--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|--------------------|
| Auth           | POST /auth/firebase, POST /auth/logout, GET /me, PUT /me                                                                                                                                   | C R U              |
| Pengaturan     | GET /settings, PUT /settings                                                                                                                                                               | R U                |
| FCM            | POST /fcm-tokens, DELETE /fcm-tokens/{token}                                                                                                                                               | C D                |
| Catatan harian | GET /daily-logs?from=&to=, GET /daily-logs/{date}, PUT /daily-logs/{date}, DELETE /daily-logs/{date}                                                                                       | R U D (upsert = C) |
| Air            | POST /water-entries, DELETE /water-entries/{id}                                                                                                                                            | C D                |
| Langkah        | POST /steps/sync                                                                                                                                                                           | C U                |
| Obat           | GET /medications, POST /medications, PUT /medications/{id}, DELETE /medications/{id}                                                                                                       | C R U D            |
| Dosis          | GET /medication-logs/today, PATCH /medication-logs/{id} (taken/skipped)                                                                                                                    | R U                |
| Circle         | GET /circles, POST /circles, POST /circles/join, GET /circles/{id}, PUT /circles/{id}, DELETE /circles/{id}, DELETE /circles/{id}/members/{userId}                                         | C R U D            |
| Pendamping     | POST /circles/{id}/caregivers, DELETE /caregivers/{id}, GET /caregiver/patients/{userId}/today                                                                                             | C R D              |
| Feed & colek   | GET /circles/{id}/activities, POST /circles/{id}/nudges                                                                                                                                    | R C                |
| Tantangan      | GET /circles/{id}/challenges, POST /challenges, PUT /challenges/{id}, DELETE /challenges/{id}, POST /challenges/{id}/join, DELETE /challenges/{id}/leave, GET /challenges/{id}/leaderboard | C R U D            |
| Kartu Darurat  | GET /emergency-card, PUT /emergency-card, DELETE /emergency-card                                                                                                                           | C R U D            |
| Notifikasi     | GET /notifications, PATCH /notifications/{id}/read, DELETE /notifications/{id}                                                                                                             | R U D              |

Format respons seragam: { "success": true, "data": ..., "message": "..." }; error validasi memakai status 422 bawaan Laravel.

## 8. Skenario Push Notification & Realtime

Semua push notification dikirim otomatis oleh server (terjadwal atau dipicu aksi user lain), sehingga memenuhi syarat “berbagai skenario, bukan hanya tombol kirim di console Firebase”.

**Skenario FCM**

| \#  | Skenario                      | Pemicu                                                                                                              | Penerima                     | Tap membuka           |
|-----|-------------------------------|---------------------------------------------------------------------------------------------------------------------|------------------------------|-----------------------|
| N1  | Pengingat minum obat          | Scheduler tiap menit mencari medication_logs yang jatuh tempo                                                       | Pemilik obat                 | S10 Obat              |
| N2  | Obat terlewat                 | Scheduler: status masih pending 30 menit setelah jadwal → ubah ke missed                                            | Semua pendamping user itu    | S12 Pantau Pendamping |
| N3  | Pengingat minum air           | Scheduler tiap 2 jam di jam bangun, atau rentang berbuka–sahur saat Mode Puasa; dilewati jika target sudah tercapai | User                         | S5 Catat              |
| N4  | Dicolek teman                 | POST /circles/{id}/nudges                                                                                           | Anggota yang dicolek         | S7 Circle             |
| N5  | Disalip di tantangan          | Update progres mengubah urutan leaderboard                                                                          | Peserta yang turun peringkat | S9 Leaderboard        |
| N6  | Anggota baru / tantangan baru | Join circle atau buat tantangan                                                                                     | Anggota circle lainnya       | S8 / S9               |

Aturan pengiriman:

- Server mengirim pesan FCM berisi notification (judul, isi) dan data (type, route, id); route dipakai go_router untuk membuka layar.

- Setiap notifikasi juga disimpan di app_notifications agar muncul di Kotak Notifikasi.

- Saat app di foreground, notifikasi ditampilkan lewat flutter_local_notifications; saat background/terminated, ditangani sistem dan onMessageOpenedApp / getInitialMessage membuka rute.

- Token FCM dikirim ke server setelah login dan saat onTokenRefresh; token tidak valid dihapus otomatis oleh server.

- Isi notifikasi tidak memuat detail kesehatan sensitif (contoh: “Waktunya minum obat pagi”, bukan nama obat + diagnosis).

**Realtime WebSocket (Laravel Reverb, channel privat)**

| Layar                 | Channel                         | Event                                    | Dipicu dari perangkat lain saat                                                |
|-----------------------|---------------------------------|------------------------------------------|--------------------------------------------------------------------------------|
| S7 Circle Feed        | private-circle.{circleId}       | ActivityCreated, NudgeSent, MemberJoined | Anggota lain mencatat, mencolek, atau bergabung                                |
| S9 Leaderboard        | private-challenge.{challengeId} | LeaderboardUpdated                       | Peserta lain menambah langkah/air                                              |
| S12 Pantau Pendamping | private-caregiver.{patientId}   | MedicationStatusChanged                  | Yang didampingi menandai obat diminum/dilewati, atau scheduler menandai missed |

- Otorisasi channel lewat routes/channels.php (hanya anggota circle/peserta/pendamping yang boleh subscribe), endpoint auth broadcast memakai token Sanctum.

- RealtimeService di Flutter membuka satu koneksi saat login, subscribe saat layar dibuka, unsubscribe saat ditutup, lalu meneruskan event ke provider terkait (CircleProvider, MedicationProvider) yang memanggil notifyListeners().

- Koneksi tersambung ulang otomatis; saat tersambung lagi, provider mengambil ulang data lewat REST agar tidak ada event yang hilang.

**Skenario demo untuk laporan (2 HP/emulator)**

1.  HP A (Bu Sari) dan HP B (Dinda) di circle yang sama, Dinda pendamping Bu Sari.

2.  Dinda membuka S12; Bu Sari menandai obat “diminum” → status di HP B berubah tanpa refresh.

3.  Bu Sari menambah langkah → leaderboard di HP B bergeser; Dinda yang tersalip mendapat N5.

4.  Dinda menekan Colek → HP A menerima N4 dan feed S7 bertambah di kedua HP.

## 9. Kebutuhan Non-Fungsional & Batasan

Data kesehatan termasuk data pribadi yang sensitif, jadi privasi dan keamanan diperlakukan sebagai syarat, bukan tambahan.

**Keamanan & privasi**

- Semua endpoint (kecuali login) wajib token Sanctum; setiap query difilter berdasarkan user yang login (tidak bisa membaca data user lain lewat ganti ID).

- Data user lain di circle hanya tampil sesuai share_metrics miliknya; Kartu Darurat tidak pernah dibagikan ke circle.

- Firebase ID token selalu diverifikasi di server, bukan dipercaya dari klien.

- File rahasia (google-services.json, service account Firebase, .env) tidak di-commit ke GitHub; sediakan .env.example.

- Isi push notification tanpa detail medis.

- Teks penafian di Onboarding dan Profil: “Healthify bukan alat medis. Konsultasikan kondisi kesehatan ke tenaga medis.”

**Kinerja & keandalan**

- Beranda tampil \< 2 detik setelah splash pada koneksi normal; data terakhir di-cache di memori provider.

- Event realtime sampai ke perangkat lain dalam \< 2 detik di jaringan lokal yang sama.

- Aplikasi tidak crash saat offline: tampilkan pesan dan data cache (Kartu Darurat, pengaturan).

**UI/UX**

- Material 3, mendukung tema terang & gelap, bahasa Indonesia.

- Ukuran teks dan target sentuh ramah orang tua (tombol minimal 48 dp).

- Setiap layar punya state loading, kosong, dan error.

**Batasan**

- Hanya Android (minSdk 23) untuk TUBES; iOS di luar cakupan.

- Langkah hanya dari sensor HP saat aplikasi berjalan; integrasi Health Connect/wearable di luar cakupan.

- Development lokal: emulator mengakses Laravel lewat http://10.0.2.2:8000, HP fisik lewat IP laptop di Wi-Fi yang sama (atau ngrok).

- Google Sign-In di Android butuh SHA-1 debug keystore didaftarkan di Firebase Console.

## 10. Roadmap Pengerjaan & Kriteria Selesai

Pengerjaan dibagi 8 fase berurutan; setiap fase ditutup dengan commit Git dan screenshot bukti untuk bagian “Langkah Pembuatan” di laporan.

1.  **Fase 0 — Setup**: buat project Flutter + Laravel, koneksi MySQL, project Firebase (Android app, SHA-1, google-services.json), repo GitHub. Selesai jika app kosong jalan di emulator dan GET /api/ping merespons.

2.  **Fase 1 — Auth + SharedPreferences**: Google Sign-In, endpoint /auth/firebase, Splash/Login/Onboarding, simpan-ambil-hapus SharedPreferences, AuthProvider & SettingsProvider. Selesai jika login, tutup app, buka lagi langsung ke Beranda, dan logout menghapus semua key.

3.  **Fase 2 — CRUD inti**: migrasi semua tabel, Catat Harian, Riwayat, Obat, Kartu Darurat, Profil; HealthProvider & MedicationProvider; Skor Sehat. Selesai jika Create/Read/Update/Delete terlihat di phpMyAdmin.

4.  **Fase 3 — Circle & Tantangan**: circle, kode undangan, anggota, pendamping, feed, colek, tantangan; CircleProvider. Selesai jika 2 akun bisa bergabung ke circle yang sama.

5.  **Fase 4 — FCM**: simpan token, FcmService di Flutter, kreait/laravel-firebase di server, scheduler N1–N3, event N4–N6, Kotak Notifikasi, deep link; NotificationProvider. Selesai jika keenam skenario diterima di HP saat app di depan, di latar, dan tertutup.

6.  **Fase 5 — WebSocket (bonus)**: Laravel Reverb, event broadcast, otorisasi channel, RealtimeService, 3 layar realtime. Selesai jika skenario demo 2 HP di bagian 8 berjalan.

7.  **Fase 6 — Polish**: Mode Puasa, grafik 7 hari, tema gelap, state kosong/error, ikon & splash, fitur tambahan jika sempat.

8.  **Fase 7 — Laporan**: isi template laporan TUBES bagian A–H dengan potongan kode dan screenshot dari setiap fase; build APK release.

**Definition of Done (seluruh proyek)**

- [ ] ≥ 6 layar saling terhubung tanpa error navigasi

- [ ] SharedPreferences: simpan, ambil, dan hapus terbukti

- [ ] CRUD MySQL lengkap di minimal 3 modul

- [ ] Login & logout Google lancar

- [ ] FCM otomatis di ≥ 3 skenario, tap notifikasi membuka layar yang tepat

- [ ] ≥ 2 ChangeNotifier dengan peran jelas (target: 6)

- [ ] ≥ 2 layar realtime dipicu dari perangkat lain (target: 3)

- [ ] APK release terpasang di HP fisik

**Pertanyaan terbuka**

- Kapan tenggat pengumpulan TUBES dan demo? Jadwal tiap fase menyesuaikan tanggal ini.

- Dikerjakan sendiri atau berkelompok? Jika kelompok, modul dibagi per anggota dan dijelaskan di bagian Pendahuluan laporan.

## 11. Prompt untuk Claude Code

Cara pakainya: simpan PRD ini sebagai docs/PRD.md di root repo, buka Claude Code di folder itu, tempel Prompt Utama sekali, lalu pakai prompt fase satu per satu setelah fase sebelumnya beres.

**Prompt Utama (tempel sekali di awal)**

Kamu adalah senior engineer Flutter + Laravel. Bantu aku membangun aplikasi mobile "Healthify" untuk Tugas Besar Pemrograman Mobile 1. Spesifikasi lengkap ada di docs/PRD.md. Baca seluruhnya dulu sebelum menulis kode apa pun.  
  
Konteks aku:  
- Mahasiswa D4 Rekayasa Perangkat Lunak, pakai Windows 11. Sudah bisa Laravel dan dasar Flutter, masih pemula di terminal.  
- MySQL lewat Laragon/XAMPP. Testing di emulator Android dan HP Android fisik.  
  
Struktur repo (monorepo):  
healthify/  
docs/PRD.md  
mobile/ -\> aplikasi Flutter (applicationId: com.zulian.healthify)  
backend/ -\> Laravel 12 REST API + Reverb  
  
Aturan kerja:  
1. Kerjakan PER FASE sesuai bagian 10 PRD, jangan lompat. Di awal setiap fase, tulis rencana singkat (file yang dibuat/diubah), lalu tunggu aku bilang "lanjut".  
2. Sebelum menambah package, cek versi stabil terbaru dan API-nya (terutama google_sign_in, firebase_messaging, flutter_local_notifications, dart_pusher_channels, laravel/reverb, kreait/laravel-firebase). Jangan pakai API yang sudah deprecated.  
3. Wajib ada karena jadi kriteria nilai: provider (6 ChangeNotifier sesuai PRD), shared_preferences (simpan, ambil, hapus), CRUD MySQL lewat Laravel API, Google Sign-In via Firebase Auth, FCM yang dikirim otomatis dari server, dan WebSocket (Laravel Reverb) di 3 layar.  
4. Pisahkan lapisan: screens -\> providers -\> repositories -\> core/api_client. Widget tidak boleh memanggil HTTP langsung.  
5. Jangan taruh secret di kode. google-services.json, service account Firebase, dan .env masuk .gitignore; buat .env.example.  
6. Beri komentar singkat bahasa Indonesia di kode yang menerapkan SharedPreferences, CRUD, Google Sign-In, FCM, Provider, dan WebSocket, karena akan aku kutip di laporan.  
7. Di akhir setiap fase: jalankan flutter analyze dan php artisan test (atau php artisan route:list + uji endpoint), perbaiki error, lalu berikan:  
a. ringkasan perubahan,  
b. perintah yang harus aku jalankan di Windows, langkah demi langkah,  
c. langkah manual di Firebase Console (jika ada),  
d. daftar screenshot yang perlu aku ambil untuk laporan,  
e. pesan commit Git.  
8. Kalau ada yang ambigu di PRD, tanya dulu, jangan menebak.  
  
Mulai dari Fase 0 (Setup).

**Prompt per fase**

Fase 1: Lanjut Fase 1 (Auth + SharedPreferences) sesuai PRD bagian 4 (M1), 5 (S1-S3), dan 6 (tabel key SharedPreferences). Alurnya: Google Sign-In -\> Firebase Auth -\> ambil ID token -\> POST /api/auth/firebase -\> server verifikasi dengan kreait/laravel-firebase, upsert user, kembalikan token Sanctum -\> simpan di SharedPreferences. Buat AuthProvider dan SettingsProvider, PrefsService, router dengan guard. Logout harus menghapus semua key SharedPreferences milik user. Pandu aku mendaftarkan SHA-1 debug keystore di Firebase.  
  
Fase 2: Lanjut Fase 2 (CRUD inti). Buat semua migrasi dari PRD bagian 7, model + relasi, Form Request untuk validasi, API Resource, dan policy agar user hanya bisa mengakses datanya sendiri. Di Flutter: layar Beranda (Skor Sehat sesuai rumus bagian 4 M2), Catat Harian dengan pedometer, Riwayat, Obat + Form Obat, Kartu Darurat (dengan cache SharedPreferences untuk offline), Profil. Buat HealthProvider dan MedicationProvider. Tambahkan seeder data dummy 7 hari.  
  
Fase 3: Lanjut Fase 3 (Circle & Tantangan). Circle dengan kode undangan 6 karakter, anggota, peran pendamping, pengaturan share_metrics, feed aktivitas, colek (maks 3 per hari per pasangan), tantangan + leaderboard. Buat CircleProvider. Jelaskan cara menguji dengan 2 akun Google di 2 emulator/HP.  
  
Fase 4: Lanjut Fase 4 (FCM). Simpan/hapus token FCM, FcmService (foreground via flutter_local_notifications, background, terminated, onTokenRefresh), deep link dari data.route. Di server: service kirim FCM dengan kreait, simpan ke app_notifications, hapus token tidak valid. Buat command terjadwal untuk N1 (pengingat obat), N2 (obat terlewat -\> pendamping), N3 (air + Mode Puasa), dan event untuk N4-N6 sesuai PRD bagian 8. Buat NotificationProvider dan layar Kotak Notifikasi. Jelaskan cara menjalankan php artisan schedule:work di Windows.  
  
Fase 5: Lanjut Fase 5 (WebSocket bonus). Pasang Laravel Reverb, buat event ShouldBroadcast: ActivityCreated, NudgeSent, MemberJoined, LeaderboardUpdated, MedicationStatusChanged di channel privat sesuai PRD bagian 8, otorisasi di routes/channels.php dengan Sanctum. Di Flutter buat RealtimeService (dart_pusher_channels) yang meneruskan event ke CircleProvider dan MedicationProvider, dengan reconnect + refetch. Pastikan host Reverb bisa diakses dari emulator (10.0.2.2) dan HP fisik (IP laptop). Tulis langkah uji skenario demo 2 HP.  
  
Fase 6: Lanjut Fase 6 (Polish). Mode Puasa, grafik 7 hari dengan fl_chart, tema gelap, state loading/kosong/error di semua layar, ikon aplikasi dan splash, lalu cek ulang Definition of Done di PRD bagian 10 dan laporkan mana yang belum.  
  
Fase 7: Bantu aku menyusun isi laporan TUBES bagian A-H (Pendahuluan, Langkah Pembuatan, Shared Preferences, CRUD MySQL, Google Sign-In, FCM, Provider, WebSocket). Untuk tiap bagian: sebutkan file dan potongan kode paling penting, jelaskan alurnya dalam paragraf bahasa Indonesia, dan daftar screenshot bukti. Lalu buatkan perintah build APK release.

**Prompt saat error**

Aku dapat error ini saat \[jalankan apa\]:  
\[tempel error lengkap\]  
Jelaskan penyebabnya dengan bahasa sederhana, perbaiki di kode, lalu beri perintah yang harus aku jalankan ulang. Jangan ubah fitur lain.
