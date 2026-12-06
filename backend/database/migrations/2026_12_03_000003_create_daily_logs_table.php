<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Catatan harian (1 baris per user per tanggal). water_ml = jumlah water_entries.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('daily_logs', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->date('log_date');
            $table->unsignedInteger('steps')->default(0);
            $table->unsignedInteger('water_ml')->default(0);
            $table->unsignedSmallInteger('sleep_minutes')->nullable();
            // Tambahan dari PRD: jam tidur & bangun agar catatan tidur bisa diedit ulang.
            $table->time('bed_time')->nullable();
            $table->time('wake_time')->nullable();
            $table->decimal('weight_kg', 5, 2)->nullable();
            $table->unsignedTinyInteger('mood')->nullable();
            $table->unsignedTinyInteger('energy')->nullable();
            $table->string('note', 500)->nullable();
            $table->unsignedTinyInteger('health_score')->nullable();
            $table->unique(['user_id', 'log_date']);
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('daily_logs');
    }
};
