<?php

namespace App\Models;

use App\Enums\ChallengeMetric;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * Tantangan bareng dalam circle.
 */
#[Fillable(['circle_id', 'creator_id', 'title', 'metric', 'daily_target', 'start_date', 'end_date'])]
class Challenge extends Model
{
    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'metric' => ChallengeMetric::class,
            'daily_target' => 'integer',
            'start_date' => 'date',
            'end_date' => 'date',
        ];
    }

    /**
     * @return BelongsTo<Circle, $this>
     */
    public function circle(): BelongsTo
    {
        return $this->belongsTo(Circle::class);
    }

    /**
     * @return BelongsTo<User, $this>
     */
    public function creator(): BelongsTo
    {
        return $this->belongsTo(User::class, 'creator_id');
    }

    /**
     * @return HasMany<ChallengeParticipant, $this>
     */
    public function participants(): HasMany
    {
        return $this->hasMany(ChallengeParticipant::class);
    }
}
