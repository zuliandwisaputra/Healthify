<?php

namespace App\Console\Commands;

use Illuminate\Broadcasting\Broadcasters\PusherBroadcaster;
use Illuminate\Broadcasting\BroadcastManager;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;
use Throwable;

/**
 * Diagnosis WebSocket: cek .env, apakah server Reverb bisa dihubungi, dan
 * channel mana saja yang sedang didengarkan HP.
 * Contoh: php artisan healthify:check-realtime
 */
#[Signature('healthify:check-realtime')]
#[Description('Cek server WebSocket Reverb: isi .env, koneksi, dan channel yang sedang didengarkan HP')]
class CheckRealtimeCommand extends Command
{
    public function handle(BroadcastManager $broadcast): int
    {
        if (config('broadcasting.default') !== 'reverb') {
            $this->error('BROADCAST_CONNECTION di .env belum "reverb".');
            $this->line('  → Ubah menjadi BROADCAST_CONNECTION=reverb, lalu jalankan php artisan config:clear.');

            return self::FAILURE;
        }

        $config = config('broadcasting.connections.reverb');
        if (blank($config['key']) || blank($config['secret']) || blank($config['app_id'])) {
            $this->error('Kunci Reverb (REVERB_APP_ID/KEY/SECRET) belum ada di .env.');
            $this->line('  → Jalankan php artisan reverb:install (cukup sekali), lalu php artisan config:clear.');

            return self::FAILURE;
        }

        $options = $config['options'];
        $this->line("Server Laravel mengirim event ke {$options['scheme']}://{$options['host']}:{$options['port']}");

        try {
            /** @var PusherBroadcaster $reverb */
            $reverb = $broadcast->connection('reverb');
            // Dibaca sebagai array: Reverb membalas "channels": [] saat kosong.
            $channels = array_keys($reverb->getPusher()->get('/channels', [], true)['channels'] ?? []);
        } catch (Throwable $e) {
            $this->error('Reverb tidak bisa dihubungi: '.$e->getMessage());
            $this->line('  → Buka tab terminal baru, masuk ke folder backend, lalu jalankan:');
            $this->line("    php artisan reverb:start --host=0.0.0.0 --port={$options['port']}");
            $this->line('  → Pastikan REVERB_HOST="localhost" dan REVERB_PORT sama dengan port di atas, lalu php artisan config:clear.');

            return self::FAILURE;
        }

        $this->info('✓ Reverb berjalan dan kunci di .env cocok.');

        if ($channels === []) {
            $this->line('Belum ada HP yang mendengarkan. Buka tab Circle di aplikasi, lalu jalankan perintah ini lagi.');
        } else {
            $this->line('Channel yang sedang didengarkan HP:');
            sort($channels);
            foreach ($channels as $channel) {
                $this->line("  • {$channel}");
            }
        }

        $this->line("Aplikasi tersambung ke port {$options['port']} di alamat yang sama dengan API (emulator: 10.0.2.2, HP fisik: IP laptop).");

        return self::SUCCESS;
    }
}
