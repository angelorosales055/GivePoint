<?php

namespace App\Support;

use App\Models\AppNotification;
use App\Models\Center;
use App\Models\User;

class ApiFormatter
{
    public static function user(User $user): array
    {
        return [
            'id' => $user->id,
            'name' => $user->name,
            'email' => $user->email,
            'role' => $user->role,
            'status' => $user->status,
            'created_at' => $user->created_at?->toIso8601String(),
        ];
    }

    public static function center(
        Center $center,
        ?float $distanceKm = null,
        ?bool $isSaved = null,
        bool $includeModerationFields = false
    ): array {
        $data = [
            'id' => $center->id,
            'owner_id' => $center->owner_id,
            'name' => $center->name,
            'organization_name' => $center->organization_name,
            'address' => $center->address,
            'barangay' => $center->barangay,
            'city' => $center->city,
            'latitude' => (float) $center->latitude,
            'longitude' => (float) $center->longitude,
            'contact_number' => $center->contact_number,
            'operating_days' => $center->operating_days,
            'opens_at' => $center->opens_at,
            'closes_at' => $center->closes_at,
            'is_active' => (bool) $center->is_active,
            'is_open_now' => $center->isOpenNow(),
            'categories' => $center->categories
                ->map(fn ($cat) => [
                    'id' => $cat->id,
                    'name' => $cat->name,
                ])
                ->values()
                ->all(),
            'created_at' => $center->created_at?->toIso8601String(),
            'updated_at' => $center->updated_at?->toIso8601String(),
        ];

        if ($distanceKm !== null) {
            $data['distance'] = $distanceKm;
        }

        if ($isSaved !== null) {
            $data['is_saved'] = $isSaved;
        }

        if ($includeModerationFields) {
            $data['registration_status'] = $center->registration_status;
            $data['rejection_reason'] = $center->rejection_reason;
            $data['proof_file_name'] = $center->proof_original_name ?? ($center->proof_file_path ? basename($center->proof_file_path) : null);
            $data['has_proof'] = ! empty($center->proof_file_path);
            $data['reviewed_by'] = $center->reviewed_by;
            $data['reviewed_at'] = $center->reviewed_at?->toIso8601String();
            if ($center->relationLoaded('owner') && $center->owner) {
                $data['owner'] = [
                    'id' => $center->owner->id,
                    'name' => $center->owner->name,
                    'email' => $center->owner->email,
                ];
            }
        }

        return $data;
    }

    public static function notification(AppNotification $notification): array
    {
        return [
            'id' => $notification->id,
            'user_id' => $notification->user_id,
            'center_id' => $notification->center_id,
            'type' => $notification->type,
            'title' => $notification->title,
            'message' => $notification->message,
            'read_at' => $notification->read_at?->toIso8601String(),
            'created_at' => $notification->created_at?->toIso8601String(),
        ];
    }
}
