<?php

namespace Tests\Feature;

use Tests\TestCase;

class PingTest extends TestCase
{
    public function test_ping_returns_uniform_success_response(): void
    {
        $response = $this->getJson('/api/ping');

        $response->assertOk()
            ->assertJsonStructure([
                'success',
                'data' => ['app', 'laravel', 'time'],
                'message',
            ])
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.app', config('app.name'))
            ->assertJsonPath('data.laravel', app()->version());
    }

    public function test_ping_does_not_require_authentication(): void
    {
        $this->getJson('/api/ping')->assertOk();
    }

    public function test_unknown_api_route_returns_json_404(): void
    {
        $this->getJson('/api/tidak-ada')
            ->assertNotFound()
            ->assertJsonStructure(['message']);
    }
}
