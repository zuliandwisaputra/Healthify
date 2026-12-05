<?php

namespace App\Console\Commands;

use App\Actions\SeedDemoCircle;
use App\Actions\SeedDemoData;
use App\Models\User;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;

/**
 * Contoh: php artisan healthify:demo-data email.anda@gmail.com
 *         php artisan healthify:demo-data email.anda@gmail.com --circle
 */
#[Signature('healthify:demo-data {email : Email akun Google yang sudah pernah login di aplikasi} {--days=7 : Jumlah hari ke belakang} {--circle : Juga buat circle demo berisi 2 anggota palsu, tantangan, dan feed}')]
#[Description('Isi data dummy (catatan harian, air, obat, dosis) N hari terakhir untuk akun tertentu')]
class SeedDemoDataCommand extends Command
{
    public function handle(SeedDemoData $seedDemoData, SeedDemoCircle $seedDemoCircle): int
    {
        $user = User::query()->where('email', $this->argument('email'))->first();

        if ($user === null) {
            $this->error('User dengan email itu belum ada. Login dulu di aplikasi Healthify memakai akun Google tersebut.');

            return self::FAILURE;
        }

        $days = max(1, min(30, (int) $this->option('days')));
        $summary = $seedDemoData($user, $days);

        $this->info("Data demo untuk {$user->name} berhasil dibuat.");
        $this->table(['Hari', 'Catatan harian', 'Input air', 'Dosis obat'], [[
            $summary['days'], $summary['daily_logs'], $summary['water_entries'], $summary['medication_logs'],
        ]]);

        if ($this->option('circle')) {
            $circle = $seedDemoCircle($user);
            $this->info("Circle \"{$circle['circle']->name}\" dibuat: {$circle['members']} anggota, {$circle['activities']} aktivitas feed, kode undangan {$circle['circle']->invite_code}.");
        }

        return self::SUCCESS;
    }
}
