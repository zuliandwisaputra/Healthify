<?php

namespace App\Models;

use App\Enums\CircleRole;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * Health Circle: grup keluarga/teman yang bergabung lewat kode undangan
 * (PRD FR-4.1–4.5).
 */
#[Fillable(['owner_id', 'name', 'icon', 'invite_code'])]
class Circle extends Model
{
    use HasFactory;

    /**
     * Ikon circle yang boleh dipilih (nama ikon Material di aplikasi).
     */
    public const ICONS = ['family', 'friends', 'heart', 'home', 'school', 'work', 'sports', 'nature'];

    /**
     * @return BelongsTo<User, $this>
     */
    public function owner(): BelongsTo
    {
        return $this->belongsTo(User::class, 'owner_id');
    }

    /**
     * @return HasMany<CircleMember, $this>
     */
    public function members(): HasMany
    {
        return $this->hasMany(CircleMember::class);
    }

    /**
     * @return HasMany<CircleActivity, $this>
     */
    public function activities(): HasMany
    {
        return $this->hasMany(CircleActivity::class);
    }

    /**
     * @return HasMany<Challenge, $this>
     */
    public function challenges(): HasMany
    {
        return $this->hasMany(Challenge::class);
    }

    /**
     * @return HasMany<CaregiverLink, $this>
     */
    public function caregiverLinks(): HasMany
    {
        return $this->hasMany(CaregiverLink::class);
    }

    /**
     * @return HasMany<Nudge, $this>
     */
    public function nudges(): HasMany
    {
        return $this->hasMany(Nudge::class);
    }

    public function isOwnedBy(User $user): bool
    {
        return $this->owner_id === $user->id;
    }

    public function hasMember(User|int $user): bool
    {
        $userId = $user instanceof User ? $user->id : $user;

        return $this->members()->where('user_id', $userId)->exists();
    }

    /**
     * Semua anggota selain $except (penerima notifikasi N6).
     *
     * @return Collection<int, User>
     */
    public function otherMembers(User $except): Collection
    {
        return User::query()
            ->whereIn('id', $this->members()->where('user_id', '!=', $except->id)->select('user_id'))
            ->get();
    }

    /**
     * Tambahkan user sebagai anggota (idempoten).
     */
    public function addMember(User $user, CircleRole $role = CircleRole::Member): CircleMember
    {
        return $this->members()->firstOrCreate(
            ['user_id' => $user->id],
            ['role' => $role, 'joined_at' => now()],
        );
    }
}
