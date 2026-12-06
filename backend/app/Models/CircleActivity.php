<?php

namespace App\Models;

use App\Enums\ActivityType;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * Satu baris feed circle, mis. "Dinda mencapai 8.000 langkah hari ini".
 */
#[Fillable(['circle_id', 'user_id', 'type', 'payload'])]
class CircleActivity extends Model
{
    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'type' => ActivityType::class,
            'payload' => 'array',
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
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    /**
     * Kalimat feed berbahasa Indonesia (tanpa detail medis, mis. nama obat).
     */
    public function message(): string
    {
        $name = $this->user->name;
        $payload = $this->payload ?? [];
        $number = fn (string $key) => number_format((int) ($payload[$key] ?? 0), 0, ',', '.');

        return match ($this->type) {
            ActivityType::CircleCreated => "{$name} membuat circle ini",
            ActivityType::MemberJoined => "{$name} bergabung ke circle",
            ActivityType::StepsGoal => "{$name} mencapai {$number('goal')} langkah hari ini",
            ActivityType::WaterGoal => "{$name} sudah minum {$number('goal')} ml air hari ini",
            ActivityType::MedicationTaken => "{$name} sudah minum obat ".($payload['period'] ?? 'hari ini'),
            ActivityType::ChallengeCreated => "{$name} membuat tantangan \"".($payload['title'] ?? '').'"',
            ActivityType::ChallengeJoined => "{$name} ikut tantangan \"".($payload['title'] ?? '').'"',
            ActivityType::Nudge => "{$name} mencolek ".($payload['to_name'] ?? 'anggota'),
        };
    }
}
