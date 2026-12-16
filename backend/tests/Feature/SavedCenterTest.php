<?php

namespace Tests\Feature;

use App\Models\Center;
use App\Models\User;
use Database\Seeders\DatabaseSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class SavedCenterTest extends TestCase
{
    use RefreshDatabase;

    public function test_donor_can_save_and_remove_center_and_duplicate_save_is_rejected(): void
    {
        $this->seed(DatabaseSeeder::class);

        $donor = User::where('email', 'maria.santos@email.com')->firstOrFail();
        $donorToken = $donor->createToken('test')->plainTextToken;

        $otherDonor = User::create([
            'name' => 'Other Donor',
            'email' => 'other@example.com',
            'password' => 'Password123!',
            'role' => 'donor',
            'status' => 'active',
        ]);
        $otherToken = $otherDonor->createToken('test')->plainTextToken;

        $kalinga = Center::where('name', 'Kalinga Donation Center')->firstOrFail();

        // Save Kalinga for Maria
        $this->withToken($donorToken)
            ->postJson("/api/saved-centers/{$kalinga->id}")
            ->assertStatus(201);

        // Saving twice returns exact message
        $this->withToken($donorToken)
            ->postJson("/api/saved-centers/{$kalinga->id}")
            ->assertStatus(409)
            ->assertJsonPath('message', 'This center is already in your saved list.');

        // Save Kalinga for Other Donor as well
        $this->app['auth']->forgetGuards();
        $this->withToken($otherToken)
            ->postJson("/api/saved-centers/{$kalinga->id}")
            ->assertStatus(201);

        // Removing Maria's saved center only affects Maria
        $this->app['auth']->forgetGuards();
        $this->withToken($donorToken)
            ->deleteJson("/api/saved-centers/{$kalinga->id}")
            ->assertStatus(200);

        $this->app['auth']->forgetGuards();
        $otherSavedIds = collect(
            $this->withToken($otherToken)->getJson('/api/saved-centers')->json('data')
        )->pluck('id')->all();
        $this->assertContains($kalinga->id, $otherSavedIds);
    }

    public function test_cannot_save_inactive_or_unapproved_center(): void
    {
        $this->seed(DatabaseSeeder::class);

        $donor = User::where('email', 'maria.santos@email.com')->firstOrFail();
        $token = $donor->createToken('test')->plainTextToken;
        $inactive = Center::where('name', 'Bayanihan Pop-up Desk')->firstOrFail();

        $this->withToken($token)
            ->postJson("/api/saved-centers/{$inactive->id}")
            ->assertStatus(404)
            ->assertJsonPath('message', 'This donation center is no longer available.');
    }
}
