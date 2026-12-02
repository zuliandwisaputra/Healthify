<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class MeTest extends TestCase
{
    use RefreshDatabase;

    public function test_guest_cannot_read_profile(): void
    {
        $this->getJson('/api/me')->assertUnauthorized();
    }

    public function test_user_reads_own_profile(): void
    {
        $user = User::factory()->create([
            'name' => 'Raka',
            'birth_date' => '2005-03-10',
            'gender' => 'male',
            'height_cm' => 170,
        ]);
        Sanctum::actingAs($user);

        $this->getJson('/api/me')
            ->assertOk()
            ->assertJsonPath('data.id', $user->id)
            ->assertJsonPath('data.name', 'Raka')
            ->assertJsonPath('data.birth_date', '2005-03-10')
            ->assertJsonPath('data.height_cm', 170)
            ->assertJsonPath('data.profile_completed', true);
    }

    public function test_user_completes_onboarding_profile(): void
    {
        $user = User::factory()->create(['birth_date' => null, 'height_cm' => null]);
        Sanctum::actingAs($user);

        $this->putJson('/api/me', [
            'birth_date' => '1972-08-17',
            'gender' => 'female',
            'height_cm' => 158,
        ])
            ->assertOk()
            ->assertJsonPath('message', 'Profil diperbarui.')
            ->assertJsonPath('data.profile_completed', true);

        $user->refresh();
        $this->assertSame('1972-08-17', $user->birth_date->toDateString());
        $this->assertSame('female', $user->gender);
        $this->assertSame(158, $user->height_cm);
    }

    public function test_update_ignores_fields_outside_the_profile(): void
    {
        $user = User::factory()->create(['email' => 'raka@example.com']);
        $originalUid = $user->firebase_uid;
        Sanctum::actingAs($user);

        $this->putJson('/api/me', [
            'name' => 'Raka Pratama',
            'email' => 'penyerang@example.com',
            'firebase_uid' => 'uid-lain',
        ])->assertOk();

        $user->refresh();
        $this->assertSame('Raka Pratama', $user->name);
        $this->assertSame('raka@example.com', $user->email);
        $this->assertSame($originalUid, $user->firebase_uid);
    }

    /**
     * @param  array<string, mixed>  $payload
     */
    #[DataProvider('invalidProfiles')]
    public function test_profile_validation(array $payload, string $field, string $message): void
    {
        Sanctum::actingAs(User::factory()->create());

        $this->putJson('/api/me', $payload)
            ->assertUnprocessable()
            ->assertJsonValidationErrors([$field => $message]);
    }

    /**
     * @return array<string, array{array<string, mixed>, string, string}>
     */
    public static function invalidProfiles(): array
    {
        return [
            'tinggi terlalu kecil' => [['height_cm' => 20], 'height_cm', 'Tinggi badan harus antara 50 sampai 250.'],
            'tanggal lahir di masa depan' => [['birth_date' => '2999-01-01'], 'birth_date', 'Tanggal lahir harus sebelum hari ini.'],
            'jenis kelamin tidak dikenal' => [['gender' => 'x'], 'gender', 'Jenis kelamin yang dipilih tidak valid.'],
            'nama kosong' => [['name' => ''], 'name', 'Nama wajib diisi.'],
        ];
    }
}
