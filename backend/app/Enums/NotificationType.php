<?php

namespace App\Enums;

/**
 * Jenis push notification (PRD bagian 8, skenario N1–N6).
 * Disimpan di app_notifications.type dan dikirim di data FCM "type".
 */
enum NotificationType: string
{
    /** N1 — pengingat minum obat (scheduler). */
    case MedicationReminder = 'medication_reminder';

    /** N2 — obat terlewat 30 menit, dikirim ke pendamping (scheduler). */
    case MedicationMissed = 'medication_missed';

    /** N3 — pengingat minum air / Mode Puasa (scheduler). */
    case WaterReminder = 'water_reminder';

    /** N4 — dicolek teman (event). */
    case Nudge = 'nudge';

    /** N5 — disalip di tantangan (event). */
    case ChallengeOvertaken = 'challenge_overtaken';

    /** N6 — anggota baru di circle (event). */
    case MemberJoined = 'member_joined';

    /** N6 — tantangan baru di circle (event). */
    case ChallengeCreated = 'challenge_created';

    /** Notifikasi uji dari php artisan healthify:check-fcm. */
    case Test = 'test';

    /**
     * Channel notifikasi Android (dibuat aplikasi saat pertama dibuka).
     */
    public function androidChannel(): string
    {
        return match ($this) {
            self::MedicationReminder, self::MedicationMissed, self::WaterReminder, self::Test => 'healthify_reminders',
            default => 'healthify_circle',
        };
    }
}
