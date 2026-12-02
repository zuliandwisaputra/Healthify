<?php

namespace App\Models;

// use Illuminate\Contracts\Auth\MustVerifyEmail;
use Database\Factories\UserFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Hidden;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

#[Fillable(['firebase_uid', 'name', 'email', 'avatar_url', 'birth_date', 'gender', 'height_cm', 'password'])]
#[Hidden(['password', 'remember_token', 'firebase_uid'])]
class User extends Authenticatable
{
    /** @use HasFactory<UserFactory> */
    // HasApiTokens: user bisa memiliki token Sanctum (token login aplikasi).
    use HasApiTokens, HasFactory, Notifiable;

    /**
     * Get the attributes that should be cast.
     *
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'password' => 'hashed',
            'birth_date' => 'date',
            'height_cm' => 'integer',
        ];
    }

    /**
     * Profil dianggap lengkap jika data dasar onboarding sudah diisi.
     * Dipakai aplikasi untuk melewati onboarding saat login ulang.
     */
    public function hasCompletedProfile(): bool
    {
        return $this->birth_date !== null && $this->height_cm !== null;
    }
}
