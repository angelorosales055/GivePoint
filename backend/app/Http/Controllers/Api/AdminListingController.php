<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Center;
use App\Services\CenterValidationService;
use App\Support\ApiFormatter;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AdminListingController extends Controller
{
    public function __construct(private readonly CenterValidationService $validator)
    {
    }

    public function index(Request $request): JsonResponse
    {
        $status = strtolower((string) $request->query('status', 'all'));
        $search = strtolower(trim((string) $request->query('q', '')));

        $query = Center::query()
            ->with(['categories', 'owner'])
            ->orderByDesc('created_at');

        if ($status === 'inactive') {
            $query->where('is_active', false);
        } elseif ($status === 'approved') {
            $query->where('registration_status', Center::STATUS_APPROVED)
                ->where('is_active', true);
        } elseif (in_array($status, [Center::STATUS_PENDING, Center::STATUS_REJECTED], true)) {
            $query->where('registration_status', $status);
        }

        if ($search !== '') {
            $like = "%{$search}%";
            $query->where(function ($sub) use ($like) {
                $sub->whereRaw('LOWER(name) LIKE ?', [$like])
                    ->orWhereRaw('LOWER(organization_name) LIKE ?', [$like])
                    ->orWhereRaw('LOWER(address) LIKE ?', [$like])
                    ->orWhereRaw('LOWER(barangay) LIKE ?', [$like])
                    ->orWhereRaw('LOWER(city) LIKE ?', [$like]);
            });
        }

        $listings = $query->get();

        return response()->json([
            'data' => $listings
                ->map(fn (Center $c) => ApiFormatter::center($c, null, null, true))
                ->values()
                ->all(),
        ]);
    }

    public function update(Request $request, int $id): JsonResponse
    {
        $center = Center::with(['categories', 'owner'])->find($id);
        if (! $center) {
            return response()->json(['message' => 'Listing not found.'], 404);
        }

        $validated = $this->validator->validate(
            $request,
            requireProof: false,
            ignoreCenterId: $center->id
        );

        $center->fill([
            'name' => trim($validated['name']),
            'organization_name' => trim($validated['organization_name']),
            'address' => trim($validated['address']),
            'barangay' => trim($validated['barangay']),
            'city' => trim($validated['city']),
            'latitude' => (float) $validated['latitude'],
            'longitude' => (float) $validated['longitude'],
            'contact_number' => trim($validated['contact_number']),
            'operating_days' => trim($validated['operating_days']),
            'opens_at' => $validated['opens_at'],
            'closes_at' => $validated['closes_at'],
        ]);
        $center->save();
        $center->categories()->sync($validated['categories']);
        $center->load('categories');

        return response()->json([
            'message' => 'Listing updated.',
            'data' => ApiFormatter::center($center, null, null, true),
        ]);
    }

    public function destroy(int $id): JsonResponse
    {
        $center = Center::find($id);
        if (! $center) {
            return response()->json(['message' => 'Listing not found.'], 404);
        }

        $center->delete();

        return response()->json([
            'message' => 'Listing removed.',
        ]);
    }
}
