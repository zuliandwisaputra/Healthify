<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Fase 4: waktu pengingat minum air (N3) terakhir dikirim, agar scheduler
 * tidak mengirim dua kali untuk jadwal yang sama.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('user_settings', function (Blueprint $table) {
            $table->dateTime('water_reminded_at')->nullable()->after('share_metrics');
        });
    }

    public function down(): void
    {
        Schema::table('user_settings', function (Blueprint $table) {
            $table->dropColumn('water_reminded_at');
        });
    }
};
