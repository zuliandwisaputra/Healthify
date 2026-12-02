# Healthify

Aplikasi kesehatan Android (Flutter + Laravel) untuk **sehat bareng orang terdekat**: Skor Sehat harian, Health Circle realtime, dan pengingat obat dengan mode pendamping.
Tugas Besar Pemrograman Mobile 1 — spesifikasi lengkap di [`docs/PRD.md`](docs/PRD.md).

> Healthify bukan alat medis. Konsultasikan kondisi kesehatan ke tenaga medis.

## Struktur repo

| Folder | Isi |
|---|---|
| `docs/` | PRD dan gambar arsitektur |
| `design-system/healthify/` | Design system (warna, font, aturan UX), dibuat dengan skill ui-ux-pro-max |
| `mobile/` | Aplikasi Flutter (`com.zulian.healthify`) |
| `backend/` | Laravel 13 REST API + Sanctum |
| `.claude/skills/` | Skill Claude Code yang dipakai proyek ini |

## Prasyarat (Windows 11)

| Alat | Versi | Cek dengan |
|---|---|---|
| Flutter | **3.47.2** atau lebih baru | `flutter --version` |
| Android Studio + emulator | Android 7.0 (API 24) ke atas | `flutter doctor` |
| Laragon (PHP + MySQL) | **PHP 8.3+**, MySQL 8 | `php -v` |
| Composer | 2.x | `composer -V` |
| Git | terbaru | `git --version` |

## Menjalankan backend

Buka **Terminal Laragon** (atau PowerShell), lalu jalankan satu per satu:

```powershell
cd backend
composer install
copy .env.example .env
php artisan key:generate
```

Siapkan kunci Firebase untuk server (sekali saja): Firebase Console → ⚙️ **Project settings** → **Service accounts** → **Generate new private key**. Ganti nama file yang terunduh menjadi `service-account.json` lalu taruh di `backend\storage\app\firebase\` (buat foldernya jika belum ada). File ini **rahasia** dan sudah diabaikan Git.

Buat database kosong bernama `healthify` (Laragon → **Database** → HeidiSQL → klik kanan → *Create new* → *Database*), lalu:

```powershell
php artisan migrate
php artisan serve --host=0.0.0.0 --port=8000
```

Buka <http://localhost:8000/api/ping> di browser. Jika muncul `"success": true`, backend siap.
Biarkan terminal ini tetap terbuka selama aplikasi dipakai.

### Data demo 7 hari (untuk screenshot)

Login dulu sekali di aplikasi memakai akun Google Anda, lalu:

```powershell
php artisan healthify:demo-data email.anda@gmail.com
```

Perintah ini mengisi catatan harian, input air, 2 obat contoh, dan riwayat dosis 7 hari terakhir. Aman dijalankan berulang (data tidak dobel).

## Menjalankan aplikasi Flutter

Buka terminal **baru**:

```powershell
cd mobile
flutter pub get
flutter run
```

- **Emulator**: otomatis memakai `http://10.0.2.2:8000/api` (alamat laptop dilihat dari emulator).
- **HP fisik** (satu Wi-Fi dengan laptop): cari IP laptop dengan `ipconfig` (baris *IPv4 Address*), lalu:

  ```powershell
  flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api
  ```

  Jika HP tidak bisa terhubung, izinkan port 8000 di Windows Firewall (PowerShell **Run as Administrator**):

  ```powershell
  New-NetFirewallRule -DisplayName "Healthify API 8000" -Direction Inbound -Protocol TCP -LocalPort 8000 -Action Allow
  ```

## Menjalankan tes

```powershell
cd backend
php artisan test

cd ..\mobile
flutter analyze
flutter test
```

## Rahasia yang tidak boleh di-commit

`backend/.env`, `mobile/android/app/google-services.json`, dan `backend/storage/app/firebase/service-account.json` sudah masuk `.gitignore`. Simpan salinannya sendiri di tempat aman.

## Progres fase

| Fase | Status |
|---|---|
| 0 — Setup (Flutter, Laravel, MySQL, `/api/ping`) | ✅ selesai |
| 1 — Auth Google + SharedPreferences | ✅ selesai |
| 2 — CRUD inti (Skor Sehat, Catat, Riwayat, Obat, Kartu Darurat) | 🧪 kode selesai, menunggu uji di HP |
| 3 — Circle & Tantangan | |
| 4 — FCM | |
| 5 — WebSocket (bonus) | |
| 6 — Polish | |
| 7 — Laporan & APK release | |
