<?php

namespace Database\Seeders;

use App\Models\AppNotification;
use App\Models\Center;
use App\Models\ItemCategory;
use App\Models\SavedCenter;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Storage;

class CenterSeeder extends Seeder
{
    public function run(): void
    {
        $admin = User::where('email', 'admin@givepoint.ph')->firstOrFail();
        $donor = User::where('email', 'maria.santos@email.com')->firstOrFail();
        $bayanihanOrg = User::where('email', 'ana@bayanihan.org')->firstOrFail();
        $lingapOrg = User::where('email', 'lingap@community.org')->firstOrFail();

        $categories = ItemCategory::pluck('id', 'name');

        // Create a real minimal valid sample PDF proof file on local private disk for seeded registrations
        $sampleProofPath = 'proofs/sample_sec_certificate.pdf';
        if (! Storage::disk('local')->exists($sampleProofPath)) {
            $minimalPdf = "%PDF-1.4\n1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj\n2 0 obj << /Type /Pages /Kids [3 0 R] /Count 1 >> endobj\n3 0 obj << /Type /Page /Parent 2 0 R /MediaBox [0 0 300 144] /Contents 4 0 R >> endobj\n4 0 obj << /Length 55 >> stream\nBT /F1 12 Tf 24 90 Td (GivePoint SEC Proof Sample) Tj ET\nendstream endobj\nxref\n0 5\n0000000000 65535 f \n0000000009 00000 n \n0000000058 00000 n \n0000000115 00000 n \n0000000193 00000 n \ntrailer << /Size 5 /Root 1 0 R >>\nstartxref\n298\n%%EOF";
            Storage::disk('local')->put($sampleProofPath, $minimalPdf);
        }

        $centers = [
            [
                'owner_id' => $bayanihanOrg->id,
                'name' => 'Bayanihan Community Hub',
                'organization_name' => 'Bayanihan Collective',
                'address' => '24 Maginhawa Street',
                'barangay' => 'UP Village',
                'city' => 'Quezon City',
                'latitude' => 14.6476,
                'longitude' => 121.0598,
                'contact_number' => '0917 555 0142',
                'operating_days' => 'Monday-Saturday',
                'opens_at' => '09:00',
                'closes_at' => '17:00',
                'registration_status' => Center::STATUS_APPROVED,
                'rejection_reason' => null,
                'is_active' => true,
                'reviewed_by' => $admin->id,
                'reviewed_at' => Carbon::now()->subDays(5),
                'items' => ['Clothes', 'Books', 'School supplies'],
            ],
            [
                'owner_id' => $lingapOrg->id,
                'name' => 'Kalinga Donation Center',
                'organization_name' => 'Kalinga Foundation',
                'address' => '88 Kalayaan Avenue',
                'barangay' => 'Diliman',
                'city' => 'Quezon City',
                'latitude' => 14.6410,
                'longitude' => 121.0545,
                'contact_number' => '0918 555 0188',
                'operating_days' => 'Monday-Saturday',
                'opens_at' => '08:00',
                'closes_at' => '18:00',
                'registration_status' => Center::STATUS_APPROVED,
                'rejection_reason' => null,
                'is_active' => true,
                'reviewed_by' => $admin->id,
                'reviewed_at' => Carbon::now()->subDays(4),
                'items' => ['Food', 'Household items'],
            ],
            [
                'owner_id' => $lingapOrg->id,
                'name' => 'Pag-asa Learning Corner',
                'organization_name' => 'Aral for All',
                'address' => '15 Esteban Abada Street',
                'barangay' => 'Loyola Heights',
                'city' => 'Quezon City',
                'latitude' => 14.6392,
                'longitude' => 121.0731,
                'contact_number' => '0917 555 0164',
                'operating_days' => 'Monday-Friday',
                'opens_at' => '09:00',
                'closes_at' => '17:00',
                'registration_status' => Center::STATUS_APPROVED,
                'rejection_reason' => null,
                'is_active' => true,
                'reviewed_by' => $admin->id,
                'reviewed_at' => Carbon::now()->subDays(3),
                'items' => ['Books', 'School supplies'],
            ],
            [
                'owner_id' => $lingapOrg->id,
                'name' => 'Agapay Relief Drop-off',
                'organization_name' => 'Agapay Relief PH',
                'address' => '102 Timog Avenue',
                'barangay' => 'South Triangle',
                'city' => 'Quezon City',
                'latitude' => 14.6345,
                'longitude' => 121.0352,
                'contact_number' => '(02) 8555 0120',
                'operating_days' => 'Monday-Sunday',
                'opens_at' => '08:00',
                'closes_at' => '20:00',
                'registration_status' => Center::STATUS_APPROVED,
                'rejection_reason' => null,
                'is_active' => true,
                'reviewed_by' => $admin->id,
                'reviewed_at' => Carbon::now()->subDays(2),
                'items' => ['Clothes', 'Food', 'Household items', 'Other'],
            ],
            [
                'owner_id' => $bayanihanOrg->id,
                'name' => 'Bayanihan North Hub',
                'organization_name' => 'Bayanihan Collective',
                'address' => '18 Commonwealth Avenue',
                'barangay' => 'Batasan Hills',
                'city' => 'Quezon City',
                'latitude' => 14.6820,
                'longitude' => 121.0885,
                'contact_number' => '0917 555 0186',
                'operating_days' => 'Monday-Saturday',
                'opens_at' => '09:00',
                'closes_at' => '17:00',
                'registration_status' => Center::STATUS_PENDING,
                'rejection_reason' => null,
                'is_active' => true,
                'reviewed_by' => null,
                'reviewed_at' => null,
                'items' => ['Clothes', 'Books', 'School supplies'],
            ],
            [
                'owner_id' => $bayanihanOrg->id,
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
                'registration_status' => Center::STATUS_REJECTED,
                'rejection_reason' => 'The uploaded certificate is unreadable. Please upload a clear, complete copy of your proof of legitimacy.',
                'is_active' => true,
                'reviewed_by' => $admin->id,
                'reviewed_at' => Carbon::now()->subDay(),
                'items' => ['Clothes', 'Food'],
            ],
            [
                'owner_id' => $bayanihanOrg->id,
                'name' => 'Bayanihan Pop-up Desk',
                'organization_name' => 'Bayanihan Collective',
                'address' => '55 Katipunan Avenue',
                'barangay' => 'Diliman',
                'city' => 'Quezon City',
                'latitude' => 14.6380,
                'longitude' => 121.0745,
                'contact_number' => '0917 555 0175',
                'operating_days' => 'Monday-Friday',
                'opens_at' => '10:00',
                'closes_at' => '16:00',
                'registration_status' => Center::STATUS_APPROVED,
                'rejection_reason' => null,
                'is_active' => false,
                'reviewed_by' => $admin->id,
                'reviewed_at' => Carbon::now()->subDays(10),
                'items' => ['Clothes', 'Other'],
            ],
            [
                'owner_id' => $lingapOrg->id,
                'name' => 'Lingap Community Pantry',
                'organization_name' => 'Lingap Community Foundation',
                'address' => '120 Tandang Sora Avenue',
                'barangay' => 'Tandang Sora',
                'city' => 'Quezon City',
                'latitude' => 14.6775,
                'longitude' => 121.0450,
                'contact_number' => '0919 555 0110',
                'operating_days' => 'Monday-Saturday',
                'opens_at' => '08:00',
                'closes_at' => '17:00',
                'registration_status' => Center::STATUS_PENDING,
                'rejection_reason' => null,
                'is_active' => true,
                'reviewed_by' => null,
                'reviewed_at' => null,
                'items' => ['Food', 'Household items'],
            ],
        ];

        $seededCenters = [];
        foreach ($centers as $entry) {
            $itemNames = $entry['items'];
            unset($entry['items']);

            $entry['proof_file_path'] = $sampleProofPath;
            $entry['proof_original_name'] = 'SEC_certificate.pdf';

            $center = Center::updateOrCreate(
                ['name' => $entry['name'], 'address' => $entry['address']],
                $entry
            );

            $categoryIds = collect($itemNames)
                ->map(fn ($name) => $categories[$name] ?? null)
                ->filter()
                ->values()
                ->all();

            $center->categories()->sync($categoryIds);
            $seededCenters[$center->name] = $center;
        }

        // Sample saved center for Maria Santos
        if (isset($seededCenters['Bayanihan Community Hub'])) {
            SavedCenter::firstOrCreate([
                'user_id' => $donor->id,
                'center_id' => $seededCenters['Bayanihan Community Hub']->id,
            ]);
        }

        // Sample initial notifications for Bayanihan Collective
        if (AppNotification::where('user_id', $bayanihanOrg->id)->count() === 0) {
            AppNotification::create([
                'user_id' => $bayanihanOrg->id,
                'center_id' => $seededCenters['Bayanihan Community Hub']->id ?? null,
                'type' => 'registration_approved',
                'title' => "You're on the map!",
                'message' => 'Bayanihan Community Hub was approved. Donors can now find your center.',
                'created_at' => Carbon::now()->subDays(5),
            ]);
            AppNotification::create([
                'user_id' => $bayanihanOrg->id,
                'center_id' => $seededCenters['Bayanihan West Hub']->id ?? null,
                'type' => 'registration_rejected',
                'title' => 'Your registration needs an update',
                'message' => 'Bayanihan West Hub was rejected: The uploaded certificate is unreadable. Please upload a clear, complete copy of your proof of legitimacy.',
                'created_at' => Carbon::now()->subDay(),
            ]);
            AppNotification::create([
                'user_id' => $bayanihanOrg->id,
                'center_id' => $seededCenters['Bayanihan North Hub']->id ?? null,
                'type' => 'registration_submitted',
                'title' => 'Registration received',
                'message' => "Bayanihan North Hub is pending review. We'll let you know when there's a decision.",
                'created_at' => Carbon::now()->subHours(6),
            ]);
        }
    }
}
