<?php

namespace App\Console\Commands;

use App\Actions\SeedDemoData;
use App\Models\User;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;

/**
 * Contoh: php artisan healthify:demo-data email.anda@gmail.com
 */
#[Signature('healthify:demo-data {email : Email akun Google yang sudah pernah login di aplikasi} {--days=7 : Jumlah hari ke belakang}')]
#[Description('Isi data dummy (catatan harian, air, obat, dosis) N hari terakhir untuk akun tertentu')]
class SeedDemoDataCommand extends Command
{
    public function handle(SeedDemoData $seedDemoData): int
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

        return self::SUCCESS;
    }
}
