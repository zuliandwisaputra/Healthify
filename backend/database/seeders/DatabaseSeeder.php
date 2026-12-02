<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    /**
     * php artisan db:seed → akun demo dengan data 7 hari.
     */
    public function run(): void
    {
        $this->call(DemoDataSeeder::class);
    }
}
