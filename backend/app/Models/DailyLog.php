<?php

namespace App\Models;

use App\Casts\DateOnly;
use App\Observers\DailyLogObserver;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\ObservedBy;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * Catatan harian user (CRUD utama Beranda & Catat Harian).
 */
#[ObservedBy(DailyLogObserver::class)]
#[Fillable(['log_date', 'steps', 'water_ml', 'sleep_minutes', 'bed_time', 'wake_time', 'weight_kg', 'mood', 'energy', 'note', 'health_score'])]
class DailyLog extends Model
{
    use HasFactory;

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'log_date' => DateOnly::class,
            'steps' => 'integer',
            'water_ml' => 'integer',
            'sleep_minutes' => 'integer',
            'weight_kg' => 'decimal:2',
            'mood' => 'integer',
            'energy' => 'integer',
            'health_score' => 'integer',
        ];
    }

    /**
     * @return BelongsTo<User, $this>
     */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
