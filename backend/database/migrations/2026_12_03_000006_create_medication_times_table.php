<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Jam minum obat (satu obat bisa lebih dari satu jam).
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('medication_times', function (Blueprint $table) {
            $table->id();
            $table->foreignId('medication_id')->constrained()->cascadeOnDelete();
            $table->time('time');
            $table->unique(['medication_id', 'time']);
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('medication_times');
    }
};
