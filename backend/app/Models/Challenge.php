<?php

namespace App\Models;

use App\Casts\DateOnly;
use App\Enums\ChallengeMetric;
use Carbon\CarbonImmutable;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * Tantangan bareng dalam circle (PRD FR-5.1–5.4).
 *
 * @property CarbonImmutable $start_date
 * @property CarbonImmutable $end_date
 */
#[Fillable(['circle_id', 'creator_id', 'title', 'metric', 'daily_target', 'start_date', 'end_date'])]
class Challenge extends Model
{
    use HasFactory;

    public const MIN_DAYS = 3;

    public const MAX_DAYS = 30;

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'metric' => ChallengeMetric::class,
            'daily_target' => 'integer',
            'start_date' => DateOnly::class,
            'end_date' => DateOnly::class,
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

    /**
     * upcoming (belum mulai) / active (berjalan) / finished (selesai).
     */
    public function status(): string
    {
        $today = CarbonImmutable::today();

        return match (true) {
            $today->lt($this->start_date) => 'upcoming',
            $today->gt($this->end_date) => 'finished',
            default => 'active',
        };
    }

    public function hasStarted(): bool
    {
        return $this->status() !== 'upcoming';
    }

    public function durationDays(): int
    {
        return (int) $this->start_date->diffInDays($this->end_date) + 1;
    }

    /**
     * Hari ke berapa tantangan (1..durasi); 0 jika belum mulai.
     */
    public function currentDay(): int
    {
        return match ($this->status()) {
            'upcoming' => 0,
            'finished' => $this->durationDays(),
            default => (int) $this->start_date->diffInDays(CarbonImmutable::today()) + 1,
        };
    }
}
