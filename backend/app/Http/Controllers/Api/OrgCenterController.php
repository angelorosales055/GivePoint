<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\AppNotification;
use App\Models\Center;
use App\Services\CenterValidationService;
use App\Support\ApiFormatter;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\StreamedResponse;

class OrgCenterController extends Controller
{
    public function __construct(private readonly CenterValidationService $validator)
    {
    }

    public function index(Request $request): JsonResponse
    {
        $centers = Center::query()
            ->where('owner_id', $request->user()->id)
            ->with('categories')
            ->orderByDesc('created_at')
            ->get();

        return response()->json([
            'data' => $centers
                ->map(fn (Center $center) => ApiFormatter::center($center, null, null, true))
                ->values()
                ->all(),
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        $validated = $this->validator->validate($request, requireProof: true);

        $proofFile = $request->file('proof');
        $storedPath = $proofFile->store('proofs', 'local');

        $center = Center::create([
            'owner_id' => $request->user()->id,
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
            'registration_status' => Center::STATUS_PENDING,
            'rejection_reason' => null,
            'is_active' => true,
            'proof_file_path' => $storedPath,
            'proof_original_name' => $proofFile->getClientOriginalName(),
        ]);

        $center->categories()->sync($validated['categories']);
        $center->load('categories');

        AppNotification::create([
            'user_id' => $request->user()->id,
            'center_id' => $center->id,
            'type' => 'registration_submitted',
            'title' => 'Registration received',
            'message' => "{$center->name} is pending review. We'll let you know when there's a decision.",
            'created_at' => Carbon::now(),
        ]);

        return response()->json([
            'message' => 'Center submitted for review.',
            'data' => ApiFormatter::center($center, null, null, true),
        ], 201);
    }

    public function update(Request $request, int $id): JsonResponse
    {
        $center = Center::with('categories')->find($id);
        if (! $center) {
            return response()->json(['message' => 'Center not found.'], 404);
        }

        if ($center->owner_id !== $request->user()->id) {
            return response()->json([
                'message' => 'Forbidden. You can only manage your own centers.',
            ], 403);
        }

        $validated = $this->validator->validate(
            $request,
            requireProof: false,
            ignoreCenterId: $center->id
        );

        $proofPath = $center->proof_file_path;
        $proofName = $center->proof_original_name;

        if ($request->hasFile('proof')) {
            $newFile = $request->file('proof');
            $newPath = $newFile->store('proofs', 'local');
            if ($proofPath && $proofPath !== 'proofs/sample_sec_certificate.pdf') {
                Storage::disk('local')->delete($proofPath);
            }
            $proofPath = $newPath;
            $proofName = $newFile->getClientOriginalName();
        }

        $wasRejected = $center->registration_status === Center::STATUS_REJECTED;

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
            'proof_file_path' => $proofPath,
            'proof_original_name' => $proofName,
        ]);

        if ($wasRejected) {
            $center->registration_status = Center::STATUS_PENDING;
            $center->rejection_reason = null;
            $center->reviewed_by = null;
            $center->reviewed_at = null;
        }

        $center->save();
        $center->categories()->sync($validated['categories']);
        $center->load('categories');

        return response()->json([
            'message' => $wasRejected
                ? 'Center resubmitted for review.'
                : 'Center information updated.',
            'data' => ApiFormatter::center($center, null, null, true),
        ]);
    }

    public function deactivate(Request $request, int $id): JsonResponse
    {
        $center = Center::with('categories')->find($id);
        if (! $center) {
            return response()->json(['message' => 'Center not found.'], 404);
        }

        if ($center->owner_id !== $request->user()->id) {
            return response()->json([
                'message' => 'Forbidden. You can only manage your own centers.',
            ], 403);
        }

        $center->is_active = false;
        $center->save();

        return response()->json([
            'message' => 'Center deactivated.',
            'data' => ApiFormatter::center($center, null, null, true),
        ]);
    }

    public function downloadProof(Request $request, int $id): StreamedResponse|JsonResponse
    {
        $center = Center::find($id);
        if (! $center) {
            return response()->json(['message' => 'Center not found.'], 404);
        }

        if ($center->owner_id !== $request->user()->id) {
            return response()->json([
                'message' => 'Forbidden. You can only view proofs for your own centers.',
            ], 403);
        }

        if (! $center->proof_file_path || ! Storage::disk('local')->exists($center->proof_file_path)) {
            return response()->json(['message' => 'Proof document not found.'], 404);
        }

        return Storage::disk('local')->response(
            $center->proof_file_path,
            $center->proof_original_name ?? basename($center->proof_file_path)
        );
    }
}
