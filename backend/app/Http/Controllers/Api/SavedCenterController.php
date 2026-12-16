<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Center;
use App\Models\SavedCenter;
use App\Support\ApiFormatter;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class SavedCenterController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $lat = $request->query('lat');
        $lng = $request->query('lng');
        $hasCoords = is_numeric($lat) && is_numeric($lng);

        $centers = $request->user()
            ->savedCenters()
            ->visibleToDonors()
            ->with('categories')
            ->get();

        $formatted = $centers->map(function (Center $center) use ($hasCoords, $lat, $lng) {
            $distance = $hasCoords
                ? $center->distanceKm((float) $lat, (float) $lng)
                : null;

            return ApiFormatter::center($center, $distance, true);
        });

        if ($hasCoords) {
            $formatted = $formatted->sortBy('distance')->values();
        }

        return response()->json([
            'data' => $formatted->values()->all(),
        ]);
    }

    public function store(Request $request, int $centerId): JsonResponse
    {
        $center = Center::visibleToDonors()->with('categories')->find($centerId);
        if (! $center) {
            return response()->json([
                'message' => 'This donation center is no longer available.',
            ], 404);
        }

        $exists = SavedCenter::where('user_id', $request->user()->id)
            ->where('center_id', $center->id)
            ->exists();

        if ($exists) {
            return response()->json([
                'message' => 'This center is already in your saved list.',
            ], 409);
        }

        SavedCenter::create([
            'user_id' => $request->user()->id,
            'center_id' => $center->id,
        ]);

        return response()->json([
            'message' => 'Center saved.',
            'data' => ApiFormatter::center($center, null, true),
        ], 201);
    }

    public function destroy(Request $request, int $centerId): JsonResponse
    {
        SavedCenter::where('user_id', $request->user()->id)
            ->where('center_id', $centerId)
            ->delete();

        return response()->json([
            'message' => 'Center removed from saved list.',
        ]);
    }
}
