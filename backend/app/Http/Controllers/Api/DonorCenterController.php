<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Center;
use App\Support\ApiFormatter;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class DonorCenterController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'lat' => ['nullable', 'numeric', 'between:-90,90'],
            'lng' => ['nullable', 'numeric', 'between:-180,180'],
            'radius' => ['nullable', 'numeric', 'min:0.5', 'max:100'],
            'q' => ['nullable', 'string', 'max:120'],
            'categories' => ['nullable', 'array'],
            'categories.*' => ['integer', 'exists:item_categories,id'],
            'page' => ['nullable', 'integer', 'min:1'],
            'per_page' => ['nullable', 'integer', 'min:1', 'max:50'],
        ]);

        // Default Philippines map center (Quezon City) if omitted
        $lat = isset($validated['lat']) ? (float) $validated['lat'] : 14.6507;
        $lng = isset($validated['lng']) ? (float) $validated['lng'] : 121.0494;
        $radius = isset($validated['radius']) ? (float) $validated['radius'] : 5.0;
        $keyword = isset($validated['q']) ? trim($validated['q']) : '';
        $categoryIds = array_map('intval', $validated['categories'] ?? []);
        $page = (int) ($validated['page'] ?? 1);
        $perPage = (int) ($validated['per_page'] ?? 20);

        // Bounding-box pre-filter using the (latitude, longitude) DB index
        $latDelta = $radius / 111.045;
        $lngDelta = $radius / max(111.045 * cos(deg2rad($lat)), 1.0);

        $query = Center::visibleToDonors()
            ->with('categories')
            ->whereBetween('latitude', [$lat - $latDelta, $lat + $latDelta])
            ->whereBetween('longitude', [$lng - $lngDelta, $lng + $lngDelta]);

        if ($keyword !== '') {
            $like = '%'.strtolower($keyword).'%';
            $query->where(function ($sub) use ($like) {
                $sub->whereRaw('LOWER(name) LIKE ?', [$like])
                    ->orWhereRaw('LOWER(organization_name) LIKE ?', [$like])
                    ->orWhereRaw('LOWER(address) LIKE ?', [$like])
                    ->orWhereRaw('LOWER(barangay) LIKE ?', [$like])
                    ->orWhereRaw('LOWER(city) LIKE ?', [$like]);
            });
        }

        if (! empty($categoryIds)) {
            $query->whereHas('categories', function ($catQuery) use ($categoryIds) {
                $catQuery->whereIn('item_categories.id', $categoryIds);
            });
        }

        $candidates = $query->get();

        $savedLookup = $request->user()
            ->savedCenters()
            ->pluck('centers.id')
            ->flip();

        $sorted = $candidates
            ->map(function (Center $center) use ($lat, $lng) {
                return [
                    'center' => $center,
                    'distance' => $center->distanceKm($lat, $lng),
                ];
            })
            ->filter(fn (array $item) => $item['distance'] <= $radius)
            ->sortBy('distance')
            ->values();

        $total = $sorted->count();
        $lastPage = max((int) ceil($total / $perPage), 1);
        $paged = $sorted->forPage($page, $perPage)->values();

        $formatted = $paged->map(function (array $item) use ($savedLookup) {
            /** @var Center $center */
            $center = $item['center'];
            $isSaved = $savedLookup->has($center->id);

            return ApiFormatter::center($center, $item['distance'], $isSaved);
        })->all();

        return response()->json([
            'data' => $formatted,
            'meta' => [
                'current_page' => $page,
                'per_page' => $perPage,
                'total' => $total,
                'last_page' => $lastPage,
                'radius_km' => $radius,
                'lat' => $lat,
                'lng' => $lng,
            ],
        ]);
    }

    public function show(Request $request, int $id): JsonResponse
    {
        $center = Center::visibleToDonors()
            ->with('categories')
            ->find($id);

        if (! $center) {
            return response()->json([
                'message' => 'This donation center is no longer available.',
            ], 404);
        }

        $lat = $request->query('lat');
        $lng = $request->query('lng');
        $distance = (is_numeric($lat) && is_numeric($lng))
            ? $center->distanceKm((float) $lat, (float) $lng)
            : null;

        $isSaved = $request->user()
            ->savedCenters()
            ->where('centers.id', $center->id)
            ->exists();

        return response()->json([
            'data' => ApiFormatter::center($center, $distance, $isSaved),
        ]);
    }
}
