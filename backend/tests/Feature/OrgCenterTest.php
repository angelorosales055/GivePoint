<?php

namespace Tests\Feature;

use App\Models\ItemCategory;
use App\Models\User;
use Database\Seeders\DatabaseSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class OrgCenterTest extends TestCase
{
    use RefreshDatabase;

    public function test_org_can_submit_center_with_proof_and_it_starts_pending_hidden_from_donors(): void
    {
        Storage::fake('local');
        $this->seed(DatabaseSeeder::class);

        $org = User::where('email', 'ana@bayanihan.org')->firstOrFail();
        $orgToken = $org->createToken('test')->plainTextToken;
        $donor = User::where('email', 'maria.santos@email.com')->firstOrFail();
        $donorToken = $donor->createToken('test')->plainTextToken;

        $clothesId = ItemCategory::where('name', 'Clothes')->value('id');

        $response = $this->withToken($orgToken)->post('/api/org/centers', [
            'name' => 'Katipunan Giving Spot',
            'organization_name' => 'Bayanihan Collective',
            'address' => '99 Katipunan Avenue',
            'barangay' => 'Loyola Heights',
            'city' => 'Quezon City',
            'latitude' => 14.6400,
            'longitude' => 121.0740,
            'contact_number' => '0917 555 9999',
            'operating_days' => 'Monday-Saturday',
            'opens_at' => '09:00',
            'closes_at' => '17:00',
            'categories' => [$clothesId],
            'proof' => UploadedFile::fake()->create('sec.pdf', 200, 'application/pdf'),
        ], ['Accept' => 'application/json']);

        $response->assertStatus(201)
            ->assertJsonPath('data.registration_status', 'pending')
            ->assertJsonPath('data.name', 'Katipunan Giving Spot');

        // Confirm donor cannot see pending center
        $this->app['auth']->forgetGuards();
        $donorNames = collect(
            $this->withToken($donorToken)
                ->getJson('/api/centers?lat=14.6400&lng=121.0740&radius=10')
                ->json('data')
        )->pluck('name')->all();

        $this->assertNotContains('Katipunan Giving Spot', $donorNames);
    }

    public function test_org_submission_rejects_duplicate_and_invalid_hours_with_exact_messages(): void
    {
        Storage::fake('local');
        $this->seed(DatabaseSeeder::class);

        $org = User::where('email', 'ana@bayanihan.org')->firstOrFail();
        $orgToken = $org->createToken('test')->plainTextToken;
        $clothesId = ItemCategory::where('name', 'Clothes')->value('id');

        // Invalid operating hours
        $badHours = $this->withToken($orgToken)->post('/api/org/centers', [
            'name' => 'Fresh Center',
            'organization_name' => 'Bayanihan Collective',
            'address' => '100 Maginhawa Street',
            'barangay' => 'UP Village',
            'city' => 'Quezon City',
            'latitude' => 14.6470,
            'longitude' => 121.0590,
            'contact_number' => '0917 555 8888',
            'operating_days' => 'Monday-Saturday',
            'opens_at' => '18:00',
            'closes_at' => '09:00',
            'categories' => [$clothesId],
            'proof' => UploadedFile::fake()->create('sec.pdf', 150, 'application/pdf'),
        ], ['Accept' => 'application/json']);

        $badHours->assertStatus(422)
            ->assertJsonPath('errors.closes_at.0', 'Invalid operating hours');

        // Duplicate center (case-insensitive match with seeded Bayanihan Community Hub)
        $duplicate = $this->withToken($orgToken)->post('/api/org/centers', [
            'name' => 'bayanihan community hub',
            'organization_name' => 'Bayanihan Collective',
            'address' => '24 maginhawa street',
            'barangay' => 'UP Village',
            'city' => 'Quezon City',
            'latitude' => 14.6476,
            'longitude' => 121.0598,
            'contact_number' => '0917 555 0142',
            'operating_days' => 'Monday-Saturday',
            'opens_at' => '09:00',
            'closes_at' => '17:00',
            'categories' => [$clothesId],
            'proof' => UploadedFile::fake()->create('sec.pdf', 150, 'application/pdf'),
        ], ['Accept' => 'application/json']);

        $duplicate->assertStatus(422)
            ->assertJsonPath('errors.name.0', 'This donation center is already registered.');

        // Invalid PH phone format, empty categories, and unsupported proof type (.txt)
        $badPayload = $this->withToken($orgToken)->post('/api/org/centers', [
            'name' => 'Another Fresh Center',
            'organization_name' => 'Bayanihan Collective',
            'address' => '101 Maginhawa Street',
            'barangay' => 'UP Village',
            'city' => 'Quezon City',
            'latitude' => 14.6470,
            'longitude' => 121.0590,
            'contact_number' => '12345',
            'operating_days' => 'Monday-Saturday',
            'opens_at' => '09:00',
            'closes_at' => '17:00',
            'categories' => [],
            'proof' => UploadedFile::fake()->create('notes.txt', 20, 'text/plain'),
        ], ['Accept' => 'application/json']);

        $badPayload->assertStatus(422)
            ->assertJsonValidationErrors(['contact_number', 'categories', 'proof'])
            ->assertJsonPath('errors.categories.0', 'Please select at least one item type.');
    }

    public function test_donor_cannot_access_org_endpoints(): void
    {
        $this->seed(DatabaseSeeder::class);
        $donor = User::where('email', 'maria.santos@email.com')->firstOrFail();
        $donorToken = $donor->createToken('test')->plainTextToken;

        $this->withToken($donorToken)
            ->getJson('/api/org/centers')
            ->assertStatus(403);
    }

    public function test_org_can_update_approved_center_resubmit_rejected_and_deactivate(): void
    {
        $this->seed(DatabaseSeeder::class);

        $org = User::where('email', 'ana@bayanihan.org')->firstOrFail();
        $orgToken = $org->createToken('test')->plainTextToken;

        $otherOrg = User::where('email', 'lingap@community.org')->firstOrFail();
        $otherOrgToken = $otherOrg->createToken('test')->plainTextToken;

        $donor = User::where('email', 'maria.santos@email.com')->firstOrFail();
        $donorToken = $donor->createToken('test')->plainTextToken;

        $approved = \App\Models\Center::where('name', 'Bayanihan Community Hub')->firstOrFail();
        $rejected = \App\Models\Center::where('name', 'Bayanihan West Hub')->firstOrFail();
        $foodId = ItemCategory::where('name', 'Food')->value('id');

        // Ownership enforced: another organization cannot update or deactivate Bayanihan's center
        $this->withToken($otherOrgToken)
            ->putJson("/api/org/centers/{$approved->id}", [
                'name' => 'Hijacked',
                'organization_name' => 'Other',
                'address' => '123 Street',
                'barangay' => 'UP Village',
                'city' => 'Quezon City',
                'latitude' => 14.6476,
                'longitude' => 121.0598,
                'contact_number' => '0917 555 0142',
                'operating_days' => 'Monday-Saturday',
                'opens_at' => '09:00',
                'closes_at' => '17:00',
                'categories' => [$foodId],
            ])
            ->assertStatus(403);

        $this->withToken($otherOrgToken)
            ->postJson("/api/org/centers/{$approved->id}/deactivate")
            ->assertStatus(403);

        // Owner updates approved center -> changes reflect immediately for donors
        $this->app['auth']->forgetGuards();
        $this->withToken($orgToken)
            ->putJson("/api/org/centers/{$approved->id}", [
                'name' => 'Bayanihan Community Hub',
                'organization_name' => 'Bayanihan Collective',
                'address' => '24 Maginhawa Street',
                'barangay' => 'UP Village',
                'city' => 'Quezon City',
                'latitude' => 14.6476,
                'longitude' => 121.0598,
                'contact_number' => '0917 555 0000',
                'operating_days' => 'Monday-Saturday',
                'opens_at' => '08:00',
                'closes_at' => '18:00',
                'categories' => [$foodId],
            ])
            ->assertStatus(200)
            ->assertJsonPath('data.contact_number', '0917 555 0000')
            ->assertJsonPath('data.registration_status', 'approved');

        $this->app['auth']->forgetGuards();
        $this->withToken($donorToken)
            ->getJson("/api/centers/{$approved->id}")
            ->assertStatus(200)
            ->assertJsonPath('data.contact_number', '0917 555 0000');

        // Owner resubmits rejected center -> status returns to pending and clears reason
        $this->app['auth']->forgetGuards();
        $this->withToken($orgToken)
            ->putJson("/api/org/centers/{$rejected->id}", [
                'name' => 'Bayanihan West Hub',
                'organization_name' => 'Bayanihan Collective',
                'address' => '45 Mindanao Avenue',
                'barangay' => 'Project 6',
                'city' => 'Quezon City',
                'latitude' => 14.6584,
                'longitude' => 121.0332,
                'contact_number' => '0917 555 0199',
                'operating_days' => 'Monday-Saturday',
                'opens_at' => '09:00',
                'closes_at' => '17:00',
                'categories' => [$foodId],
            ])
            ->assertStatus(200)
            ->assertJsonPath('data.registration_status', 'pending')
            ->assertJsonPath('data.rejection_reason', null);

        // Owner deactivates approved center -> hidden from donors
        $this->withToken($orgToken)
            ->postJson("/api/org/centers/{$approved->id}/deactivate")
            ->assertStatus(200)
            ->assertJsonPath('data.is_active', false);

        $this->app['auth']->forgetGuards();
        $this->withToken($donorToken)
            ->getJson("/api/centers/{$approved->id}")
            ->assertStatus(404)
            ->assertJsonPath('message', 'This donation center is no longer available.');
    }
}
