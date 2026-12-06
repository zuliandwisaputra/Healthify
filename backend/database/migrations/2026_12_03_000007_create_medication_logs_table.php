<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Dosis terjadwal per hari: pending / taken / skipped / missed.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('medication_logs', function (Blueprint $table) {
            $table->id();
            $table->foreignId('medication_id')->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->dateTime('scheduled_at');
            $table->string('status', 10)->default('pending');
            $table->dateTime('taken_at')->nullable();
            // Dipakai scheduler Fase 4: pengingat (N1) & peringatan pendamping (N2).
            $table->dateTime('reminded_at')->nullable();
            $table->dateTime('caregiver_notified_at')->nullable();
            $table->unique(['medication_id', 'scheduled_at']);
            $table->index(['user_id', 'scheduled_at']);
            $table->index(['status', 'scheduled_at']);
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('medication_logs');
    }
};
