<?php

namespace App\Models;

use App\Casts\DateOnly;
use Carbon\CarbonInterface;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * Obat milik user beserta jadwal jam minum dan hari aktif.
 */
#[Fillable(['name', 'dosage', 'notes', 'start_date', 'end_date', 'days_of_week', 'is_active'])]
class Medication extends Model
{
    use HasFactory;

    /**
     * Sama dengan default kolom; dibutuhkan agar obat yang baru dibuat
     * langsung dianggap aktif saat menjadwalkan dosis hari ini.
     *
     * @var array<string, mixed>
     */
    protected $attributes = [
        'is_active' => true,
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'start_date' => DateOnly::class,
            'end_date' => DateOnly::class,
            'days_of_week' => 'array',
            'is_active' => 'boolean',
        ];
    }

    /**
     * @return BelongsTo<User, $this>
     */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    /**
     * @return HasMany<MedicationTime, $this>
     */
    public function times(): HasMany
    {
        return $this->hasMany(MedicationTime::class)->orderBy('time');
    }

    /**
     * @return HasMany<MedicationLog, $this>
     */
    public function logs(): HasMany
    {
        return $this->hasMany(MedicationLog::class);
    }

    /**
     * Apakah obat ini harus diminum pada tanggal tersebut
     * (aktif, dalam rentang tanggal, dan harinya terpilih).
     */
    public function isScheduledOn(CarbonInterface $date): bool
    {
        if (! $this->is_active || $date->lt($this->start_date->startOfDay())) {
            return false;
        }

        if ($this->end_date !== null && $date->gt($this->end_date->endOfDay())) {
            return false;
        }

        return in_array($date->dayOfWeekIso, $this->days_of_week ?? [], true);
    }
}
