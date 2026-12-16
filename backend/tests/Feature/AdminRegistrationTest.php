<?php

namespace Tests\Feature;

use App\Models\Center;
use App\Models\User;
use Database\Seeders\DatabaseSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AdminRegistrationTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_can_verify_and_approve_registration_and_notify_org(): void
    {
        $this->seed(DatabaseSeeder::class);

        $admin = User::where('email', 'admin@givepoint.ph')->firstOrFail();
        $adminToken = $admin->createToken('test')->plainTextToken;
        $donor = User::where('email', 'maria.santos@email.com')->firstOrFail();
        $donorToken = $donor->createToken('test')->plainTextToken;
        $org = User::where('email', 'ana@bayanihan.org')->firstOrFail();
        $orgToken = $org->createToken('test')->plainTextToken;

        $pending = Center::where('name', 'Bayanihan North Hub')->firstOrFail();

        $detail = $this->withToken($adminToken)
            ->getJson("/api/admin/registrations/{$pending->id}");
        $detail->assertStatus(200)
            ->assertJsonPath('data.verification.passed', true);

        $this->withToken($adminToken)
            ->postJson("/api/admin/registrations/{$pending->id}/approve")
            ->assertStatus(200)
            ->assertJsonPath('data.registration_status', 'approved');

        // Already reviewed registration cannot be reviewed again
        $this->withToken($adminToken)
            ->postJson("/api/admin/registrations/{$pending->id}/approve")
            ->assertStatus(422);

        // Now visible to donor
        $this->app['auth']->forgetGuards();
        $donorNames = collect(
            $this->withToken($donorToken)
                ->getJson("/api/centers?lat={$pending->latitude}&lng={$pending->longitude}&radius=5")
                ->json('data')
        )->pluck('name')->all();
        $this->assertContains('Bayanihan North Hub', $donorNames);

        // Organization receives approval notification
        $this->app['auth']->forgetGuards();
        $notifs = $this->withToken($orgToken)->getJson('/api/notifications');
        $notifs->assertStatus(200);
        $this->assertStringContainsString(
            'Bayanihan North Hub was approved',
            $notifs->json('data.0.message')
        );
    }

    public function test_admin_reject_requires_reason_and_keeps_center_hidden(): void
    {
        $this->seed(DatabaseSeeder::class);

        $admin = User::where('email', 'admin@givepoint.ph')->firstOrFail();
        $adminToken = $admin->createToken('test')->plainTextToken;
        $pending = Center::where('name', 'Lingap Community Pantry')->firstOrFail();

        // Blank reason fails with exact message and keeps Pending
        $this->withToken($adminToken)
            ->postJson("/api/admin/registrations/{$pending->id}/reject", ['reason' => '   '])
            ->assertStatus(422)
            ->assertJsonPath('message', 'Please enter a reason for rejection.');

        $this->assertSame(Center::STATUS_PENDING, $pending->fresh()->registration_status);

        // Non-blank reason rejects and sends notification
        $this->withToken($adminToken)
            ->postJson("/api/admin/registrations/{$pending->id}/reject", [
                'reason' => 'Please upload a clearer Barangay clearance.',
            ])
            ->assertStatus(200)
            ->assertJsonPath('data.registration_status', 'rejected')
            ->assertJsonPath('data.rejection_reason', 'Please upload a clearer Barangay clearance.');
    }

    public function test_donor_cannot_access_admin_registration_endpoints(): void
    {
        $this->seed(DatabaseSeeder::class);

        $donor = User::where('email', 'maria.santos@email.com')->firstOrFail();
        $donorToken = $donor->createToken('test')->plainTextToken;
        $pending = Center::where('name', 'Bayanihan North Hub')->firstOrFail();

        $this->withToken($donorToken)
            ->getJson('/api/admin/registrations')
            ->assertStatus(403);

        $this->withToken($donorToken)
            ->postJson("/api/admin/registrations/{$pending->id}/approve")
            ->assertStatus(403);
    }
}
