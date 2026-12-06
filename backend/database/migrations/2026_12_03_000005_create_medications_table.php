<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Obat milik user. days_of_week berisi angka hari ISO (1 = Senin ... 7 = Minggu).
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('medications', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('name', 100);
            $table->string('dosage', 100)->nullable();
            $table->string('notes', 500)->nullable();
            $table->date('start_date');
            $table->date('end_date')->nullable();
            $table->json('days_of_week');
            $table->boolean('is_active')->default(true);
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('medications');
    }
};
