<?php

namespace App\Enums;

/**
 * Status dosis obat terjadwal (tabel medication_logs).
 */
enum MedicationStatus: string
{
    case Pending = 'pending';
    case Taken = 'taken';
    case Skipped = 'skipped';
    case Missed = 'missed';
}
