<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Setiap input air disimpan terpisah agar bisa dihapus satu per satu.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('water_entries', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->date('log_date');
            $table->unsignedSmallInteger('amount_ml');
            $table->dateTime('logged_at');
            $table->index(['user_id', 'log_date']);
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('water_entries');
    }
};
