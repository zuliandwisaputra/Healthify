<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class EmergencyCardTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        $this->user = User::factory()->create();
        Sanctum::actingAs($this->user);
    }

    /**
     * @return array<string, mixed>
     */
    private function card(array $overrides = []): array
    {
        return array_merge([
            'blood_type' => 'O+',
            'allergies' => 'Penisilin',
            'conditions' => 'Hipertensi',
            'routine_meds' => 'Amlodipine 5 mg',
            'contacts' => [
                ['name' => 'Dinda', 'phone' => '+62 812-3456-7890', 'relation' => 'Anak'],
            ],
        ], $overrides);
    }

    public function test_card_is_empty_until_created(): void
    {
        $this->getJson('/api/emergency-card')
            ->assertOk()
            ->assertJsonPath('data', null);
    }

    public function test_user_creates_then_updates_card(): void
    {
        $this->putJson('/api/emergency-card', $this->card())
            ->assertOk()
            ->assertJsonPath('data.blood_type', 'O+')
            ->assertJsonPath('data.contacts.0.name', 'Dinda');

        $this->putJson('/api/emergency-card', $this->card(['blood_type' => 'A-']))
            ->assertOk()
            ->assertJsonPath('data.blood_type', 'A-');

        $this->assertDatabaseCount('emergency_cards', 1);
        $this->assertDatabaseHas('emergency_cards', ['user_id' => $this->user->id, 'blood_type' => 'A-']);
        $this->getJson('/api/emergency-card')->assertJsonPath('data.allergies', 'Penisilin');
    }

    public function test_each_user_only_sees_own_card(): void
    {
        $this->putJson('/api/emergency-card', $this->card());

        Sanctum::actingAs(User::factory()->create());

        $this->getJson('/api/emergency-card')->assertJsonPath('data', null);
    }

    /**
     * @param  array<string, mixed>  $overrides
     */
    #[DataProvider('invalidCards')]
    public function test_card_validation(array $overrides, string $field, string $message): void
    {
        $this->putJson('/api/emergency-card', $this->card($overrides))
            ->assertUnprocessable()
            ->assertJsonValidationErrors([$field => $message]);
    }

    /**
     * @return array<string, array{array<string, mixed>, string, string}>
     */
    public static function invalidCards(): array
    {
        $contact = ['name' => 'Dinda', 'phone' => '081234567890'];

        return [
            'tanpa kontak' => [['contacts' => []], 'contacts', 'Isi minimal satu kontak darurat.'],
            'lebih dari 3 kontak' => [['contacts' => [$contact, $contact, $contact, $contact]], 'contacts', 'Kontak darurat maksimal 3 orang.'],
            'nomor tidak valid' => [['contacts' => [['name' => 'X', 'phone' => 'abc']]], 'contacts.0.phone', 'Nomor telepon kontak tidak valid.'],
            'golongan darah salah' => [['blood_type' => 'C'], 'blood_type', 'Golongan darah yang dipilih tidak valid.'],
        ];
    }

    public function test_user_deletes_card(): void
    {
        $this->putJson('/api/emergency-card', $this->card());

        $this->deleteJson('/api/emergency-card')
            ->assertOk()
            ->assertJsonPath('message', 'Kartu Darurat dihapus.');

        $this->assertDatabaseCount('emergency_cards', 0);
        $this->deleteJson('/api/emergency-card')->assertNotFound();
    }
}
