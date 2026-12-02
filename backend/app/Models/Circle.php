<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * Health Circle (dipakai penuh di Fase 3).
 */
#[Fillable(['owner_id', 'name', 'icon', 'invite_code'])]
class Circle extends Model
{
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
}
