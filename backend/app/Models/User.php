<?php

namespace App\Models;

// use Illuminate\Contracts\Auth\MustVerifyEmail;
use Database\Factories\UserFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Hidden;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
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
     * @return HasOne<UserSetting, $this>
     */
    public function settings(): HasOne
    {
        return $this->hasOne(UserSetting::class);
    }

    /**
     * @return HasMany<DailyLog, $this>
     */
    public function dailyLogs(): HasMany
    {
        return $this->hasMany(DailyLog::class);
    }

    /**
     * @return HasMany<WaterEntry, $this>
     */
    public function waterEntries(): HasMany
    {
        return $this->hasMany(WaterEntry::class);
    }

    /**
     * @return HasMany<Medication, $this>
     */
    public function medications(): HasMany
    {
        return $this->hasMany(Medication::class);
    }

    /**
     * @return HasMany<MedicationLog, $this>
     */
    public function medicationLogs(): HasMany
    {
        return $this->hasMany(MedicationLog::class);
    }

    /**
     * @return HasOne<EmergencyCard, $this>
     */
    public function emergencyCard(): HasOne
    {
        return $this->hasOne(EmergencyCard::class);
    }

    /**
     * @return HasMany<FcmToken, $this>
     */
    public function fcmTokens(): HasMany
    {
        return $this->hasMany(FcmToken::class);
    }

    /**
     * @return BelongsToMany<Circle, $this>
     */
    public function circles(): BelongsToMany
    {
        return $this->belongsToMany(Circle::class, 'circle_members')
            ->withPivot(['role', 'joined_at'])
            ->withTimestamps();
    }

    /**
     * @return HasMany<ChallengeParticipant, $this>
     */
    public function challengeParticipations(): HasMany
    {
        return $this->hasMany(ChallengeParticipant::class);
    }

    /**
     * @return HasMany<AppNotification, $this>
     */
    public function appNotifications(): HasMany
    {
        return $this->hasMany(AppNotification::class);
    }

    /**
     * Pengaturan user; dibuat otomatis dengan nilai default jika belum ada.
     */
    public function settingsOrDefault(): UserSetting
    {
        return $this->settings()->firstOrCreate();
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
