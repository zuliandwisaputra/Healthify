<?php

namespace Tests\Feature;

use App\Models\AppNotification;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class NotificationInboxTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        $this->user = User::factory()->create();
        Sanctum::actingAs($this->user);
    }

    public function test_inbox_lists_own_notifications_newest_first_with_unread_count(): void
    {
        $old = AppNotification::factory()->for($this->user)->read()->create(['title' => 'Lama']);
        $new = AppNotification::factory()->for($this->user)->create([
            'type' => 'nudge',
            'title' => 'Raka mencolekmu',
            'data' => ['route' => '/circle?select=4', 'id' => 4],
        ]);
        AppNotification::factory()->create(['title' => 'Milik orang lain']);

        $this->getJson('/api/notifications')
            ->assertOk()
            ->assertJsonCount(2, 'data.items')
            ->assertJsonPath('data.items.0.id', $new->id)
            ->assertJsonPath('data.items.0.type', 'nudge')
            ->assertJsonPath('data.items.0.route', '/circle?select=4')
            ->assertJsonPath('data.items.0.target_id', 4)
            ->assertJsonPath('data.items.0.read_at', null)
            ->assertJsonPath('data.items.1.id', $old->id)
            ->assertJsonPath('data.unread_count', 1)
            ->assertJsonPath('data.next_before_id', null);
    }

    public function test_inbox_is_paginated_with_before_id(): void
    {
        $notifications = AppNotification::factory()->for($this->user)->count(3)->create();

        $first = $this->getJson('/api/notifications?limit=2')
            ->assertJsonCount(2, 'data.items')
            ->assertJsonPath('data.next_before_id', $notifications[1]->id);

        $this->getJson('/api/notifications?limit=2&before_id='.$first->json('data.next_before_id'))
            ->assertJsonCount(1, 'data.items')
            ->assertJsonPath('data.items.0.id', $notifications[0]->id)
            ->assertJsonPath('data.next_before_id', null);
    }

    public function test_mark_one_notification_as_read(): void
    {
        $notification = AppNotification::factory()->for($this->user)->create();

        $this->patchJson("/api/notifications/{$notification->id}/read")
            ->assertOk()
            ->assertJsonPath('data.id', $notification->id);

        $this->assertNotNull($notification->fresh()->read_at);
    }

    public function test_mark_all_as_read_only_touches_own_notifications(): void
    {
        AppNotification::factory()->for($this->user)->count(2)->create();
        $other = AppNotification::factory()->create();

        $this->patchJson('/api/notifications/read-all')
            ->assertOk()
            ->assertJsonPath('data.updated', 2)
            ->assertJsonPath('data.unread_count', 0);

        $this->assertSame(0, $this->user->appNotifications()->whereNull('read_at')->count());
        $this->assertNull($other->fresh()->read_at);
    }

    public function test_delete_notification(): void
    {
        $notification = AppNotification::factory()->for($this->user)->create();

        $this->deleteJson("/api/notifications/{$notification->id}")->assertOk();

        $this->assertModelMissing($notification);
    }

    public function test_other_users_notifications_return_not_found(): void
    {
        $other = AppNotification::factory()->create();

        $this->patchJson("/api/notifications/{$other->id}/read")->assertNotFound();
        $this->deleteJson("/api/notifications/{$other->id}")->assertNotFound();

        $this->assertModelExists($other);
        $this->assertNull($other->fresh()->read_at);
    }

    public function test_notifications_older_than_thirty_days_are_pruned(): void
    {
        $old = AppNotification::factory()->for($this->user)->create(['created_at' => now()->subDays(31)]);
        $recent = AppNotification::factory()->for($this->user)->create(['created_at' => now()->subDays(29)]);

        $this->artisan('model:prune', ['--model' => [AppNotification::class]])->assertSuccessful();

        $this->assertModelMissing($old);
        $this->assertModelExists($recent);
    }
}
