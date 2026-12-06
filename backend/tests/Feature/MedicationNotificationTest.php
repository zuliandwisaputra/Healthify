<?php

namespace Tests\Feature;

use App\Enums\MedicationStatus;
use App\Models\CaregiverLink;
use App\Models\Circle;
use App\Models\FcmToken;
use App\Models\Medication;
use App\Models\MedicationLog;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

/**
 * FCM N1 (pengingat obat) & N2 (obat terlewat → pendamping).
 */
class MedicationNotificationTest extends TestCase
{
    use RefreshDatabase;

    private User $sari;

    private User $dinda;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo(now()->setDate(2026, 12, 3)->setTime(6, 59));
        $this->sari = User::factory()->create(['name' => 'Bu Sari']);
        $this->dinda = User::factory()->create(['name' => 'Dinda']);
        FcmToken::factory()->for($this->sari)->create(['token' => 'hp-sari']);
        FcmToken::factory()->for($this->dinda)->create(['token' => 'hp-dinda']);
        Medication::factory()->for($this->sari)->withTimes(['07:00'])->create(['name' => 'Amlodipine']);
        Medication::factory()->for($this->sari)->withTimes(['07:00', '19:00'])->create(['name' => 'Metformin']);
    }

    public function test_reminder_is_sent_at_scheduled_time_once_and_without_medicine_names(): void
    {
        $this->artisan('healthify:remind-medications')->assertSuccessful();
        $this->assertSame([], $this->push->sent);

        $this->travelTo(now()->setTime(7, 0));
        $this->artisan('healthify:remind-medications')->assertSuccessful();
        $this->artisan('healthify:remind-medications')->assertSuccessful();

        $messages = $this->push->messagesTo('hp-sari');
        $this->assertCount(1, $messages);
        $this->assertSame('Waktunya minum obat pagi', $messages[0]->title);
        $this->assertSame('2 dosis jadwal 07.00. Ketuk untuk menandai sudah diminum.', $messages[0]->body);
        $this->assertStringNotContainsString('Amlodipine', $messages[0]->body);
        $this->assertSame('/medication', $messages[0]->data['route']);
        $this->assertSame('medication_reminder', $messages[0]->data['type']);

        $this->assertSame(1, $this->sari->appNotifications()->count());
        $this->assertSame(2, MedicationLog::query()->whereNotNull('reminded_at')->count());
    }

    public function test_single_evening_dose_uses_evening_wording(): void
    {
        $this->travelTo(now()->setTime(19, 0));

        $this->artisan('healthify:remind-medications')->assertSuccessful();

        $evening = collect($this->push->messagesTo('hp-sari'))->firstWhere('title', 'Waktunya minum obat malam');
        $this->assertSame('Jadwal 19.00. Ketuk untuk menandai sudah diminum.', $evening->body);
    }

    public function test_marked_or_long_overdue_doses_are_not_reminded(): void
    {
        $this->travelTo(now()->setTime(7, 31));
        $this->artisan('healthify:remind-medications')->assertSuccessful();

        $this->assertSame([], $this->push->sent);
    }

    public function test_users_without_a_device_are_skipped(): void
    {
        $this->sari->fcmTokens()->delete();
        $this->travelTo(now()->setTime(7, 0));

        $this->artisan('healthify:remind-medications')->assertSuccessful();

        $this->assertSame(0, $this->sari->appNotifications()->count());
    }

    public function test_pending_dose_becomes_missed_after_thirty_minutes_and_caregivers_are_notified_once(): void
    {
        $this->makeDindaCaregiverOfSari();
        $this->travelTo(now()->setTime(7, 0));
        $this->artisan('healthify:remind-medications');

        $this->travelTo(now()->setTime(7, 29));
        $this->artisan('healthify:flag-missed-doses')->assertSuccessful();
        $this->assertSame([], $this->push->messagesTo('hp-dinda'));

        $this->travelTo(now()->setTime(7, 30));
        $this->artisan('healthify:flag-missed-doses')->assertSuccessful();
        $this->artisan('healthify:flag-missed-doses')->assertSuccessful();

        $this->assertSame(2, MedicationLog::query()->where('status', MedicationStatus::Missed)->count());
        $messages = $this->push->messagesTo('hp-dinda');
        $this->assertCount(1, $messages);
        $this->assertSame('Bu Sari belum minum obat', $messages[0]->title);
        $this->assertSame('Dosis jadwal 07.00 belum ditandai setelah 30 menit. Ketuk untuk memantau.', $messages[0]->body);
        $this->assertSame("/circle/caregiver/{$this->sari->id}", $messages[0]->data['route']);
        $this->assertSame('medication_missed', $messages[0]->data['type']);
        // Penerima N2 hanya pendamping, bukan pemilik obat.
        $this->assertCount(1, $this->push->messagesTo('hp-sari'));
    }

    public function test_caregiver_is_alerted_even_if_patient_never_opened_the_app_today(): void
    {
        $this->makeDindaCaregiverOfSari();
        $this->sari->fcmTokens()->delete();
        $this->assertSame(0, MedicationLog::query()->count());

        $this->travelTo(now()->setTime(7, 30));
        $this->artisan('healthify:flag-missed-doses')->assertSuccessful();

        // Dosis hari ini dibuat scheduler: 07.00 x2 terlewat, 19.00 masih menunggu.
        $this->assertSame(2, MedicationLog::query()->where('status', MedicationStatus::Missed)->count());
        $this->assertSame(1, MedicationLog::query()->where('status', MedicationStatus::Pending)->count());
        $this->assertCount(1, $this->push->messagesTo('hp-dinda'));
    }

    public function test_taken_doses_are_not_flagged(): void
    {
        $this->makeDindaCaregiverOfSari();
        $this->travelTo(now()->setTime(7, 0));
        $this->artisan('healthify:remind-medications');
        MedicationLog::query()->update(['status' => MedicationStatus::Taken, 'taken_at' => now()]);

        $this->travelTo(now()->setTime(7, 45));
        $this->artisan('healthify:flag-missed-doses')->assertSuccessful();

        $this->assertSame(0, MedicationLog::query()->where('status', MedicationStatus::Missed)->count());
        $this->assertSame([], $this->push->messagesTo('hp-dinda'));
    }

    public function test_missed_time_can_be_shortened_for_demo(): void
    {
        config(['healthify.medication_missed_after_minutes' => 2]);
        $this->makeDindaCaregiverOfSari();
        $this->travelTo(now()->setTime(7, 0));
        $this->artisan('healthify:remind-medications');

        $this->travelTo(now()->setTime(7, 2));
        $this->artisan('healthify:flag-missed-doses')->assertSuccessful();

        $this->assertStringContainsString('setelah 2 menit', $this->push->messagesTo('hp-dinda')[0]->body);
    }

    public function test_doses_from_previous_days_are_marked_missed_without_alerting_caregivers(): void
    {
        $this->makeDindaCaregiverOfSari();
        $medication = $this->sari->medications()->first();
        MedicationLog::query()->create([
            'medication_id' => $medication->id,
            'user_id' => $this->sari->id,
            'scheduled_at' => now()->subDay()->setTime(19, 0),
            'status' => MedicationStatus::Pending,
        ]);

        $this->artisan('healthify:flag-missed-doses')->assertSuccessful();

        $this->assertSame(MedicationStatus::Missed, MedicationLog::query()->first()->status);
        $this->assertSame([], $this->push->messagesTo('hp-dinda'));
    }

    private function makeDindaCaregiverOfSari(): void
    {
        $circle = Circle::factory()->for($this->dinda, 'owner')->create();
        $circle->addMember($this->sari);
        CaregiverLink::query()->create([
            'circle_id' => $circle->id,
            'caregiver_id' => $this->dinda->id,
            'patient_id' => $this->sari->id,
        ]);
    }
}
