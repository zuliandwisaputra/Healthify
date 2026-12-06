<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Pengaturan per user (1 baris per user): target harian, jam bangun, Mode Puasa,
 * dan metrik yang dibagikan ke circle.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('user_settings', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->unique()->constrained()->cascadeOnDelete();
            $table->unsignedInteger('step_goal')->default(8000);
            $table->unsignedInteger('water_goal_ml')->default(2000);
            $table->unsignedSmallInteger('sleep_goal_min')->default(480);
            $table->time('wake_start')->default('07:00:00');
            $table->time('wake_end')->default('21:00:00');
            $table->boolean('fasting_enabled')->default(false);
            $table->time('sahur_time')->nullable();
            $table->time('iftar_time')->nullable();
            $table->json('share_metrics')->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('user_settings');
    }
};
