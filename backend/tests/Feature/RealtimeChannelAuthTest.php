<?php

namespace Tests\Feature;

use App\Models\CaregiverLink;
use App\Models\Challenge;
use App\Models\Circle;
use App\Models\User;
use Illuminate\Broadcasting\BroadcastManager;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/**
 * WebSocket: izin channel privat Reverb (POST /api/broadcasting/auth).
 */
class RealtimeChannelAuthTest extends TestCase
{
    use RefreshDatabase;

    private User $dinda;

    private User $sari;

    private User $stranger;

    private Circle $circle;

    protected function setUp(): void
    {
        parent::setUp();

        // Tes lain memakai broadcaster null; di sini pakai Reverb (kunci palsu)
        // agar izin channel benar-benar diperiksa.
        config([
            'broadcasting.default' => 'reverb',
            'broadcasting.connections.reverb.key' => 'test-key',
            'broadcasting.connections.reverb.secret' => 'test-secret',
            'broadcasting.connections.reverb.app_id' => '1',
            'broadcasting.connections.reverb.options.host' => 'localhost',
            'broadcasting.connections.reverb.options.port' => 8080,
            'broadcasting.connections.reverb.options.scheme' => 'http',
        ]);
        $this->app->make(BroadcastManager::class)->forgetDrivers();
        require base_path('routes/channels.php');

        $this->dinda = User::factory()->create(['name' => 'Dinda']);
        $this->sari = User::factory()->create(['name' => 'Bu Sari']);
        $this->stranger = User::factory()->create(['name' => 'Orang lain']);
        $this->circle = Circle::factory()->for($this->dinda, 'owner')->create();
        $this->circle->addMember($this->sari);
    }

    public function test_circle_members_may_listen_to_their_circle(): void
    {
        Sanctum::actingAs($this->sari);

        $this->authorizeChannel("private-circle.{$this->circle->id}")
            ->assertOk()
            ->assertJsonStructure(['auth']);
    }

    public function test_outsiders_cannot_listen_to_a_circle(): void
    {
        Sanctum::actingAs($this->stranger);

        $this->authorizeChannel("private-circle.{$this->circle->id}")->assertForbidden();
        $this->authorizeChannel('private-circle.999999')->assertForbidden();
    }

    public function test_only_circle_members_may_listen_to_a_challenge_leaderboard(): void
    {
        $challenge = Challenge::factory()->for($this->circle)->create();

        Sanctum::actingAs($this->sari);
        $this->authorizeChannel("private-challenge.{$challenge->id}")->assertOk();

        Sanctum::actingAs($this->stranger);
        $this->authorizeChannel("private-challenge.{$challenge->id}")->assertForbidden();
    }

    public function test_caregiver_and_patient_may_listen_to_patient_doses(): void
    {
        CaregiverLink::query()->create([
            'circle_id' => $this->circle->id,
            'caregiver_id' => $this->dinda->id,
            'patient_id' => $this->sari->id,
        ]);
        $channel = "private-caregiver.{$this->sari->id}";

        Sanctum::actingAs($this->dinda);
        $this->authorizeChannel($channel)->assertOk();

        Sanctum::actingAs($this->sari);
        $this->authorizeChannel($channel)->assertOk();

        // Sesama anggota circle yang bukan pendamping tidak boleh.
        Sanctum::actingAs($this->stranger);
        $this->authorizeChannel($channel)->assertForbidden();
        Sanctum::actingAs($this->sari);
        $this->authorizeChannel("private-caregiver.{$this->dinda->id}")->assertForbidden();
    }

    public function test_guests_are_rejected(): void
    {
        $this->authorizeChannel("private-circle.{$this->circle->id}")->assertUnauthorized();
    }

    public function test_app_gets_the_public_reverb_settings_without_the_secret(): void
    {
        Sanctum::actingAs($this->sari);

        $this->getJson('/api/realtime/config')
            ->assertOk()
            ->assertExactJson([
                'success' => true,
                'data' => ['enabled' => true, 'key' => 'test-key', 'port' => 8080, 'scheme' => 'http'],
                'message' => 'OK',
            ]);
    }

    public function test_realtime_is_reported_off_when_reverb_is_not_configured(): void
    {
        config(['broadcasting.default' => 'null']);
        Sanctum::actingAs($this->sari);

        $this->getJson('/api/realtime/config')->assertOk()->assertJsonPath('data.enabled', false);
    }

    public function test_diagnostic_command_explains_how_to_start_reverb(): void
    {
        config(['broadcasting.connections.reverb.options.host' => '127.0.0.1', 'broadcasting.connections.reverb.options.port' => 1]);
        $this->app->make(BroadcastManager::class)->forgetDrivers();

        $this->artisan('healthify:check-realtime')
            ->expectsOutputToContain('Reverb tidak bisa dihubungi')
            ->expectsOutputToContain('php artisan reverb:start --host=0.0.0.0 --port=1')
            ->assertFailed();

        config(['broadcasting.default' => 'null']);
        $this->artisan('healthify:check-realtime')
            ->expectsOutputToContain('BROADCAST_CONNECTION di .env belum "reverb".')
            ->assertFailed();
    }

    private function authorizeChannel(string $channel): TestResponse
    {
        return $this->postJson('/api/broadcasting/auth', [
            'socket_id' => '1234.5678',
            'channel_name' => $channel,
        ]);
    }
}
