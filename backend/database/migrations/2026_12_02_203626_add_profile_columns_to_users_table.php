<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Kolom profil user sesuai PRD bagian 7 (tabel users).
 * Login hanya lewat Google, jadi password boleh kosong.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->string('firebase_uid', 128)->nullable()->unique()->after('id');
            $table->string('avatar_url', 2048)->nullable()->after('email');
            $table->date('birth_date')->nullable()->after('avatar_url');
            $table->enum('gender', ['male', 'female'])->nullable()->after('birth_date');
            $table->unsignedSmallInteger('height_cm')->nullable()->after('gender');
            $table->string('password')->nullable()->change();
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->dropUnique(['firebase_uid']);
            $table->dropColumn(['firebase_uid', 'avatar_url', 'birth_date', 'gender', 'height_cm']);
            $table->string('password')->nullable(false)->change();
        });
    }
};
