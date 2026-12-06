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

## Masalah umum

### "Login Google tidak valid" di layar Login

Login Google di HP berhasil, tetapi server menolak token. Jalankan pemeriksaan otomatis (dari folder `backend`):

```powershell
php artisan healthify:check-firebase
```

Perbaiki setiap baris bertanda ✗ sesuai sarannya. Detail error juga tampil di aplikasi (saat `APP_DEBUG=true`) dan tercatat di `backend\storage\logs\laravel.log`.

### `cURL error 60: SSL certificate problem` (sering di Windows)

PHP belum tahu daftar sertifikat HTTPS, sehingga tidak bisa menghubungi Google.

1. Pastikan file `C:\laragon\etc\ssl\cacert.pem` ada. Jika tidak ada, unduh dari <https://curl.se/ca/cacert.pem> dan simpan di folder itu.
2. Cari lokasi `php.ini` yang dipakai:

   ```powershell
   php --ini
   ```

   Buka file pada baris *Loaded Configuration File* (atau Laragon → klik kanan → **PHP → php.ini**).
3. Cari dua baris berikut, hapus tanda `;` di depannya, lalu isi seperti ini:

   ```ini
   curl.cainfo = "C:\laragon\etc\ssl\cacert.pem"
   openssl.cafile = "C:\laragon\etc\ssl\cacert.pem"
   ```
4. Simpan, hentikan `php artisan serve` (**Ctrl+C**), lalu jalankan lagi, kemudian ulangi `php artisan healthify:check-firebase`.

## Rahasia yang tidak boleh di-commit

`backend/.env`, `mobile/android/app/google-services.json`, dan `backend/storage/app/firebase/service-account.json` sudah masuk `.gitignore`. Simpan salinannya sendiri di tempat aman.

## Progres fase

| Fase | Status |
|---|---|
| 0 — Setup (Flutter, Laravel, MySQL, `/api/ping`) | ✅ selesai |
| 1 — Auth Google + SharedPreferences | ✅ selesai |
| 2 — CRUD inti (Skor Sehat, Catat, Riwayat, Obat, Kartu Darurat) | ✅ selesai |
| 3 — Circle & Tantangan | ✅ selesai |
| 4 — FCM | ✅ selesai |
| 5 — WebSocket (bonus) | ✅ selesai |
| 6 — Polish | ✅ selesai |
| 7 — Laporan & APK release | ✅ konfigurasi release selesai; laporan disimpan di luar repo |
