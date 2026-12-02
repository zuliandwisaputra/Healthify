<?php

namespace App\Models;

use App\Enums\MedicationStatus;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * Dosis obat terjadwal pada tanggal & jam tertentu.
 */
#[Fillable(['medication_id', 'user_id', 'scheduled_at', 'status', 'taken_at', 'reminded_at', 'caregiver_notified_at'])]
class MedicationLog extends Model
{
    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'scheduled_at' => 'datetime',
            'status' => MedicationStatus::class,
            'taken_at' => 'datetime',
            'reminded_at' => 'datetime',
            'caregiver_notified_at' => 'datetime',
        ];
    }

    /**
     * @return BelongsTo<Medication, $this>
     */
    public function medication(): BelongsTo
    {
        return $this->belongsTo(Medication::class);
    }

    /**
     * @return BelongsTo<User, $this>
     */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
