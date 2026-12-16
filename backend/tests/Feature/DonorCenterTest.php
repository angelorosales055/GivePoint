<?php

namespace Tests\Feature;

use App\Models\ItemCategory;
use App\Models\User;
use Database\Seeders\DatabaseSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class DonorCenterTest extends TestCase
{
    use RefreshDatabase;

    public function test_donor_receives_only_approved_active_centers_within_radius_sorted_by_distance(): void
    {
        $this->seed(DatabaseSeeder::class);

        $donor = User::where('email', 'maria.santos@email.com')->firstOrFail();
        $token = $donor->createToken('test')->plainTextToken;

        // Near UP Village / Maginhawa (Bayanihan Community Hub is at 14.6476, 121.0598)
        $response = $this->withToken($token)
            ->getJson('/api/centers?lat=14.6476&lng=121.0598&radius=5');

        $response->assertStatus(200);
        $names = collect($response->json('data'))->pluck('name')->all();

        $this->assertContains('Bayanihan Community Hub', $names);
        $this->assertContains('Kalinga Donation Center', $names);
        // Pending, rejected, and inactive centers must NEVER be returned to donors
        $this->assertNotContains('Bayanihan North Hub', $names);
        $this->assertNotContains('Bayanihan West Hub', $names);
        $this->assertNotContains('Bayanihan Pop-up Desk', $names);
        $this->assertNotContains('Lingap Community Pantry', $names);

        // First result should be the closest (Bayanihan Community Hub at 0 km)
        $this->assertSame('Bayanihan Community Hub', $names[0]);

        $distances = collect($response->json('data'))->pluck('distance')->all();
        $sortedDistances = $distances;
        sort($sortedDistances);
        $this->assertSame($sortedDistances, $distances);
    }

    public function test_donor_can_search_and_filter_by_categories(): void
    {
        $this->seed(DatabaseSeeder::class);

        $donor = User::where('email', 'maria.santos@email.com')->firstOrFail();
        $token = $donor->createToken('test')->plainTextToken;
        $foodId = ItemCategory::where('name', 'Food')->value('id');

        $response = $this->withToken($token)
            ->getJson("/api/centers?lat=14.6450&lng=121.0550&radius=10&q=Kalinga&categories[]={$foodId}");

        $response->assertStatus(200)
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.name', 'Kalinga Donation Center');
    }

    public function test_non_donor_roles_cannot_call_donor_centers_endpoint(): void
    {
        $this->seed(DatabaseSeeder::class);

        $org = User::where('email', 'ana@bayanihan.org')->firstOrFail();
        $orgToken = $org->createToken('test')->plainTextToken;

        $this->withToken($orgToken)
            ->getJson('/api/centers')
            ->assertStatus(403);
    }

    public function test_donor_show_returns_details_and_blocks_inactive_or_pending_centers(): void
    {
        $this->seed(DatabaseSeeder::class);

        $donor = User::where('email', 'maria.santos@email.com')->firstOrFail();
        $token = $donor->createToken('test')->plainTextToken;

        $approved = \App\Models\Center::where('name', 'Bayanihan Community Hub')->firstOrFail();
        $inactive = \App\Models\Center::where('name', 'Bayanihan Pop-up Desk')->firstOrFail();
        $pending = \App\Models\Center::where('name', 'Bayanihan North Hub')->firstOrFail();

        $this->withToken($token)
            ->getJson("/api/centers/{$approved->id}?lat=14.6476&lng=121.0598")
            ->assertStatus(200)
            ->assertJsonPath('data.name', 'Bayanihan Community Hub')
            ->assertJsonStructure(['data' => ['id', 'address', 'contact_number', 'operating_days', 'opens_at', 'closes_at', 'is_open_now', 'categories']]);

        $this->withToken($token)
            ->getJson("/api/centers/{$inactive->id}")
            ->assertStatus(404)
            ->assertJsonPath('message', 'This donation center is no longer available.');

        $this->withToken($token)
            ->getJson("/api/centers/{$pending->id}")
            ->assertStatus(404)
            ->assertJsonPath('message', 'This donation center is no longer available.');
    }
}
