<?php

namespace Database\Seeders;

use App\Actions\SeedDemoCircle;
use App\Actions\SeedDemoData;
use App\Models\User;
use Illuminate\Database\Seeder;

/**
 * Seeder data dummy 7 hari + circle demo untuk akun demo (tanpa login Google).
 * Untuk akun Google sendiri pakai: php artisan healthify:demo-data email@anda.com
 */
class DemoDataSeeder extends Seeder
{
    public function run(SeedDemoData $seedDemoData, SeedDemoCircle $seedDemoCircle): void
    {
        $user = User::query()->firstOrCreate(
            ['email' => 'demo@healthify.test'],
            [
                'name' => 'Sari Demo',
                'birth_date' => '1972-08-17',
                'gender' => 'female',
                'height_cm' => 158,
            ],
        );

        $seedDemoData($user, 7);
        $seedDemoCircle($user);
    }
}
