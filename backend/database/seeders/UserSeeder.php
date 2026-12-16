<?php

namespace Database\Seeders;

use App\Models\User;
use Illuminate\Database\Seeder;

class UserSeeder extends Seeder
{
    public function run(): void
    {
        User::updateOrCreate(
            ['email' => 'admin@givepoint.ph'],
            [
                'name' => 'GivePoint Admin',
                'password' => 'Password123!',
                'role' => User::ROLE_ADMIN,
                'status' => User::STATUS_ACTIVE,
            ]
        );

        User::updateOrCreate(
            ['email' => 'maria.santos@email.com'],
            [
                'name' => 'Maria Santos',
                'password' => 'Password123!',
                'role' => User::ROLE_DONOR,
                'status' => User::STATUS_ACTIVE,
            ]
        );

        User::updateOrCreate(
            ['email' => 'ana@bayanihan.org'],
            [
                'name' => 'Ana Reyes',
                'password' => 'Password123!',
                'role' => User::ROLE_ORGANIZATION,
                'status' => User::STATUS_ACTIVE,
            ]
        );

        User::updateOrCreate(
            ['email' => 'lingap@community.org'],
            [
                'name' => 'Marco Villanueva',
                'password' => 'Password123!',
                'role' => User::ROLE_ORGANIZATION,
                'status' => User::STATUS_ACTIVE,
            ]
        );

        User::updateOrCreate(
            ['email' => 'jose.cruz@email.com'],
            [
                'name' => 'Jose Cruz',
                'password' => 'Password123!',
                'role' => User::ROLE_DONOR,
                'status' => User::STATUS_SUSPENDED,
            ]
        );
    }
}
