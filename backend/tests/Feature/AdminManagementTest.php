<?php

namespace Tests\Feature;

use App\Models\Center;
use App\Models\ItemCategory;
use App\Models\User;
use Database\Seeders\DatabaseSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AdminManagementTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_can_edit_and_soft_delete_listings(): void
    {
        $this->seed(DatabaseSeeder::class);

        $admin = User::where('email', 'admin@givepoint.ph')->firstOrFail();
        $adminToken = $admin->createToken('test')->plainTextToken;
        $donor = User::where('email', 'maria.santos@email.com')->firstOrFail();
        $donorToken = $donor->createToken('test')->plainTextToken;

        $center = Center::where('name', 'Bayanihan Community Hub')->firstOrFail();
        $booksId = ItemCategory::where('name', 'Books')->value('id');

        $this->withToken($adminToken)
            ->putJson("/api/admin/listings/{$center->id}", [
                'name' => 'Bayanihan Community Hub Updated',
                'organization_name' => 'Bayanihan Collective',
                'address' => '24 Maginhawa Street',
                'barangay' => 'UP Village',
                'city' => 'Quezon City',
                'latitude' => 14.6476,
                'longitude' => 121.0598,
                'contact_number' => '0917 555 0142',
                'operating_days' => 'Monday-Saturday',
                'opens_at' => '09:00',
                'closes_at' => '18:00',
                'categories' => [$booksId],
            ])
            ->assertStatus(200)
            ->assertJsonPath('data.name', 'Bayanihan Community Hub Updated');

        // Soft delete listing -> removed from donor map/details
        $this->withToken($adminToken)
            ->deleteJson("/api/admin/listings/{$center->id}")
            ->assertStatus(200);

        $this->assertSoftDeleted('centers', ['id' => $center->id]);

        $this->app['auth']->forgetGuards();
        $this->withToken($donorToken)
            ->getJson("/api/centers/{$center->id}")
            ->assertStatus(404)
            ->assertJsonPath('message', 'This donation center is no longer available.');
    }

    public function test_admin_can_suspend_reactivate_delete_users_and_cannot_change_own_account(): void
    {
        $this->seed(DatabaseSeeder::class);

        $admin = User::where('email', 'admin@givepoint.ph')->firstOrFail();
        $adminToken = $admin->createToken('test')->plainTextToken;
        $donor = User::where('email', 'maria.santos@email.com')->firstOrFail();
        $donorToken = $donor->createToken('test')->plainTextToken;

        // Admin cannot suspend or delete own account
        $this->withToken($adminToken)
            ->postJson("/api/admin/users/{$admin->id}/suspend")
            ->assertStatus(422)
            ->assertJsonPath('message', 'You cannot change your own account.');

        $this->withToken($adminToken)
            ->deleteJson("/api/admin/users/{$admin->id}")
            ->assertStatus(422)
            ->assertJsonPath('message', 'You cannot change your own account.');

        // Admin suspends donor -> donor's existing token immediately blocked
        $this->withToken($adminToken)
            ->postJson("/api/admin/users/{$donor->id}/suspend")
            ->assertStatus(200)
            ->assertJsonPath('data.status', 'suspended');

        $this->app['auth']->forgetGuards();
        $this->withToken($donorToken)
            ->getJson('/api/me')
            ->assertStatus(401);

        // Admin reactivates donor -> donor can sign in again
        $this->app['auth']->forgetGuards();
        $this->withToken($adminToken)
            ->postJson("/api/admin/users/{$donor->id}/reactivate")
            ->assertStatus(200)
            ->assertJsonPath('data.status', 'active');

        $this->app['auth']->forgetGuards();
        $this->postJson('/api/login', [
            'email' => 'maria.santos@email.com',
            'password' => 'Password123!',
        ])->assertStatus(200);

        // Admin deletes donor
        $this->app['auth']->forgetGuards();
        $this->withToken($adminToken)
            ->deleteJson("/api/admin/users/{$donor->id}")
            ->assertStatus(200);

        $this->assertDatabaseMissing('users', ['id' => $donor->id]);
    }

    public function test_non_admin_cannot_access_admin_management_endpoints(): void
    {
        $this->seed(DatabaseSeeder::class);

        $donor = User::where('email', 'maria.santos@email.com')->firstOrFail();
        $donorToken = $donor->createToken('test')->plainTextToken;
        $org = User::where('email', 'ana@bayanihan.org')->firstOrFail();
        $orgToken = $org->createToken('test')->plainTextToken;

        $this->withToken($donorToken)->getJson('/api/admin/listings')->assertStatus(403);
        $this->withToken($donorToken)->getJson('/api/admin/users')->assertStatus(403);
        $this->app['auth']->forgetGuards();
        $this->withToken($orgToken)->getJson('/api/admin/users')->assertStatus(403);
    }
}
