<?php

namespace App\Console\Commands;

use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Http;
use Kreait\Firebase\Contract\Auth;
use Throwable;

/**
 * Diagnosis kenapa login Google ditolak server ("Login Google tidak valid").
 * Contoh: php artisan healthify:check-firebase
 */
#[Signature('healthify:check-firebase')]
#[Description('Cek konfigurasi Firebase di server: file kunci, proyek, koneksi HTTPS ke Google, dan jam laptop')]
class CheckFirebaseCommand extends Command
{
    private bool $allPassed = true;

    public function handle(): int
    {
        $this->info('Memeriksa konfigurasi Firebase di server…');
        $this->newLine();

        $projectId = $this->checkServiceAccount();
        $this->checkSameProject($projectId);
        $this->checkHttps();
        $this->checkClock();
        $this->checkFirebaseAccess();

        $this->newLine();
        if ($this->allPassed) {
            $this->info('Semua pemeriksaan lolos. Coba login lagi di aplikasi.');

            return self::SUCCESS;
        }

        $this->error('Ada yang perlu diperbaiki (lihat tanda ✗ di atas).');

        return self::FAILURE;
    }

    /**
     * 1. File service account ada dan berisi JSON yang benar.
     */
    private function checkServiceAccount(): ?string
    {
        $configured = config('firebase.projects.app.credentials');

        if (! is_string($configured) || $configured === '') {
            $this->failed('FIREBASE_CREDENTIALS belum diisi di file .env', 'Tambahkan: FIREBASE_CREDENTIALS=storage/app/firebase/service-account.json');

            return null;
        }

        $path = str_starts_with($configured, '/') || str_contains($configured, ':\\')
            ? $configured
            : base_path($configured);

        if (! is_file($path)) {
            $this->failed("File kunci tidak ditemukan: {$path}", 'Unduh dari Firebase Console > Project settings > Service accounts > Generate new private key, lalu simpan di lokasi itu.');

            return null;
        }

        $json = json_decode((string) file_get_contents($path), true);

        if (! is_array($json) || ($json['type'] ?? null) !== 'service_account' || empty($json['project_id'])) {
            $this->failed('File kunci bukan service account Firebase yang valid', 'Pastikan file berasal dari tab "Service accounts", bukan google-services.json.');

            return null;
        }

        $this->passed("File kunci ditemukan (proyek: {$json['project_id']})");

        return $json['project_id'];
    }

    /**
     * 2. Proyek service account sama dengan proyek google-services.json di aplikasi.
     */
    private function checkSameProject(?string $serverProject): void
    {
        $mobileConfig = base_path('../mobile/android/app/google-services.json');

        if ($serverProject === null || ! is_file($mobileConfig)) {
            $this->line('  – Lewati cek proyek (file kunci atau google-services.json tidak ada).');

            return;
        }

        $appProject = json_decode((string) file_get_contents($mobileConfig), true)['project_info']['project_id'] ?? null;

        if ($appProject !== $serverProject) {
            $this->failed(
                "Proyek berbeda: server = {$serverProject}, aplikasi = {$appProject}",
                'Unduh service account dari proyek Firebase yang SAMA dengan google-services.json.',
            );

            return;
        }

        $this->passed('Proyek server dan aplikasi sama');
    }

    /**
     * 3. PHP bisa mengakses HTTPS Google (sering gagal di Windows: cURL error 60).
     */
    private function checkHttps(): void
    {
        try {
            $response = Http::timeout(10)->get('https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com');

            if ($response->successful()) {
                $this->passed('PHP bisa mengakses HTTPS Google');

                return;
            }

            $this->failed("Google membalas HTTP {$response->status()}", 'Cek koneksi internet laptop.');
        } catch (Throwable $e) {
            $hint = str_contains($e->getMessage(), 'cURL error 60')
                ? 'Sertifikat SSL PHP belum diatur. Lihat langkah "cacert.pem" di README bagian "Masalah umum".'
                : 'Cek koneksi internet / firewall / proxy laptop.';
            $this->failed('PHP gagal mengakses HTTPS Google: '.$e->getMessage(), $hint);
        }
    }

    /**
     * 4. Jam laptop tidak meleset jauh dari jam Google (token Firebase sensitif waktu).
     */
    private function checkClock(): void
    {
        try {
            $date = Http::timeout(10)->head('https://www.google.com')->header('Date');
        } catch (Throwable) {
            $this->line('  – Lewati cek jam (tidak bisa menghubungi Google).');

            return;
        }

        if ($date === '') {
            return;
        }

        $diff = abs(Carbon::parse($date)->diffInSeconds(now()));

        if ($diff > 60) {
            $hours = (int) round($diff / 3600);
            // Selisih kelipatan jam (mis. 7 jam) = zona waktu Windows salah, bukan jam yang telat.
            $isTimezone = $hours >= 1 && abs($diff - $hours * 3600) < 300;

            $this->failed(
                'Jam laptop meleset '.(int) $diff.' detik'.($isTimezone ? " (± {$hours} jam)" : '').' dari jam internet',
                $isTimezone
                    ? 'Zona waktu Windows salah. Settings > Time & language > Date & time: nyalakan "Set time automatically" '
                        .'dan "Set time zone automatically" (atau pilih UTC+07:00 Jakarta), lalu klik "Sync now".'
                    : 'Windows: Settings > Time & language > Date & time > klik "Sync now".',
            );

            return;
        }

        $this->passed('Jam laptop sinkron');
    }

    /**
     * 5. Kunci service account diterima Firebase (dipakai untuk cek token dicabut).
     */
    private function checkFirebaseAccess(): void
    {
        try {
            $users = app(Auth::class)->listUsers(1, 1);
            foreach ($users as $user) {
                break;
            }
            $this->passed('Kunci service account diterima Firebase');
        } catch (Throwable $e) {
            $hint = str_contains($e->getMessage(), 'invalid_grant')
                ? 'Biasanya karena jam/zona waktu laptop salah. Perbaiki jam dulu; jika masih gagal, buat kunci baru (Generate new private key).'
                : 'Buat kunci baru (Generate new private key) lalu ganti file service-account.json.';
            $this->failed('Firebase menolak kunci server: '.$e->getMessage(), $hint);
        }
    }

    private function passed(string $message): void
    {
        $this->line("  <fg=green>✓</> {$message}");
    }

    private function failed(string $message, string $hint): void
    {
        $this->allPassed = false;
        $this->line("  <fg=red>✗</> {$message}");
        $this->line("    → {$hint}");
    }
}
