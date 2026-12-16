<?php

namespace Tests\Feature;

use App\Models\User;
use Database\Seeders\DatabaseSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AuthTest extends TestCase
{
    use RefreshDatabase;

    public function test_donor_and_organization_can_register_but_admin_cannot(): void
    {
        $donorResponse = $this->postJson('/api/register', [
            'name' => 'New Donor',
            'email' => 'newdonor@example.com',
            'password' => 'Password123!',
            'password_confirmation' => 'Password123!',
            'role' => 'donor',
        ]);

        $donorResponse->assertStatus(201)
            ->assertJsonPath('user.role', 'donor')
            ->assertJsonStructure(['token', 'user' => ['id', 'name', 'email', 'role', 'status']]);

        $orgResponse = $this->postJson('/api/register', [
            'name' => 'New Org',
            'email' => 'neworg@example.com',
            'password' => 'Password123!',
            'password_confirmation' => 'Password123!',
            'role' => 'organization',
        ]);

        $orgResponse->assertStatus(201)
            ->assertJsonPath('user.role', 'organization');

        $adminRegisterResponse = $this->postJson('/api/register', [
            'name' => 'Fake Admin',
            'email' => 'fakeadmin@example.com',
            'password' => 'Password123!',
            'password_confirmation' => 'Password123!',
            'role' => 'admin',
        ]);

        $adminRegisterResponse->assertStatus(422)
            ->assertJsonValidationErrors(['role']);
    }

    public function test_duplicate_email_returns_exact_error_message(): void
    {
        User::create([
            'name' => 'Existing User',
            'email' => 'existing@example.com',
            'password' => 'Password123!',
            'role' => 'donor',
            'status' => 'active',
        ]);

        $response = $this->postJson('/api/register', [
            'name' => 'Duplicate User',
            'email' => 'existing@example.com',
            'password' => 'Password123!',
            'password_confirmation' => 'Password123!',
            'role' => 'donor',
        ]);

        $response->assertStatus(422)
            ->assertJsonPath('errors.email.0', 'This email is already in use.');

        // Uppercase duplicate email must also return exact 422 message (not 500)
        $upperResponse = $this->postJson('/api/register', [
            'name' => 'Duplicate Upper',
            'email' => 'EXISTING@EXAMPLE.COM',
            'password' => 'Password123!',
            'password_confirmation' => 'Password123!',
            'role' => 'donor',
        ]);

        $upperResponse->assertStatus(422)
            ->assertJsonPath('errors.email.0', 'This email is already in use.');
    }

    public function test_login_invalid_or_suspended_returns_exact_error_message(): void
    {
        $this->seed(DatabaseSeeder::class);

        $badPassword = $this->postJson('/api/login', [
            'email' => 'maria.santos@email.com',
            'password' => 'WrongPassword',
        ]);
        $badPassword->assertStatus(401)
            ->assertJsonPath('message', 'Incorrect email or password.');

        $suspendedLogin = $this->postJson('/api/login', [
            'email' => 'jose.cruz@email.com',
            'password' => 'Password123!',
        ]);
        $suspendedLogin->assertStatus(401)
            ->assertJsonPath('message', 'Incorrect email or password.');
    }

    public function test_seeded_admin_can_login_and_fetch_me_and_categories(): void
    {
        $this->seed(DatabaseSeeder::class);

        $login = $this->postJson('/api/login', [
            'email' => 'admin@givepoint.ph',
            'password' => 'Password123!',
        ]);

        $login->assertStatus(200)
            ->assertJsonPath('user.role', 'admin');

        $token = $login->json('token');

        $this->withToken($token)->getJson('/api/me')
            ->assertStatus(200)
            ->assertJsonPath('user.email', 'admin@givepoint.ph');

        $this->withToken($token)->getJson('/api/item-categories')
            ->assertStatus(200)
            ->assertJsonCount(6, 'data');

        $this->withToken($token)->postJson('/api/logout')
            ->assertStatus(200);
    }
}
