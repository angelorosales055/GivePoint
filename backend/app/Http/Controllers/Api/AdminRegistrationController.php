<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\AppNotification;
use App\Models\Center;
use App\Models\User;
use App\Services\CenterValidationService;
use App\Support\ApiFormatter;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Facades\Validator;
use Symfony\Component\HttpFoundation\StreamedResponse;

class AdminRegistrationController extends Controller
{
    public function __construct(private readonly CenterValidationService $validator)
    {
    }

    public function overview(): JsonResponse
    {
        return response()->json([
            'data' => [
                'pending_registrations' => Center::where('registration_status', Center::STATUS_PENDING)->count(),
                'total_listings' => Center::count(),
                'total_users' => User::count(),
            ],
        ]);
    }

    public function index(Request $request): JsonResponse
    {
        $status = strtolower((string) $request->query('status', 'pending'));
        $search = strtolower(trim((string) $request->query('q', '')));

        $query = Center::query()
            ->with(['categories', 'owner'])
            ->orderByDesc('created_at');

        if (in_array($status, [Center::STATUS_PENDING, Center::STATUS_APPROVED, Center::STATUS_REJECTED], true)) {
            $query->where('registration_status', $status);
        }

        if ($search !== '') {
            $like = "%{$search}%";
            $query->where(function ($sub) use ($like) {
                $sub->whereRaw('LOWER(name) LIKE ?', [$like])
                    ->orWhereRaw('LOWER(organization_name) LIKE ?', [$like])
                    ->orWhereRaw('LOWER(barangay) LIKE ?', [$like])
                    ->orWhereRaw('LOWER(city) LIKE ?', [$like]);
            });
        }

        $centers = $query->get();

        return response()->json([
            'data' => $centers->map(function (Center $center) {
                $formatted = ApiFormatter::center($center, null, null, true);
                $formatted['verification'] = $this->validator->verifyRegistration($center);

                return $formatted;
            })->values()->all(),
        ]);
    }

    public function show(int $id): JsonResponse
    {
        $center = Center::with(['categories', 'owner'])->find($id);
        if (! $center) {
            return response()->json(['message' => 'Registration not found.'], 404);
        }

        $formatted = ApiFormatter::center($center, null, null, true);
        $formatted['verification'] = $this->validator->verifyRegistration($center);

        return response()->json([
            'data' => $formatted,
        ]);
    }

    public function proof(int $id): StreamedResponse|JsonResponse
    {
        $center = Center::withTrashed()->find($id);
        if (! $center || ! $center->proof_file_path || ! Storage::disk('local')->exists($center->proof_file_path)) {
            return response()->json(['message' => 'Proof document not found.'], 404);
        }

        return Storage::disk('local')->response(
            $center->proof_file_path,
            $center->proof_original_name ?? basename($center->proof_file_path)
        );
    }

    public function approve(Request $request, int $id): JsonResponse
    {
        $center = Center::with(['categories', 'owner'])->find($id);
        if (! $center) {
            return response()->json(['message' => 'Registration not found.'], 404);
        }

        if ($center->registration_status !== Center::STATUS_PENDING) {
            return response()->json([
                'message' => 'This registration has already been reviewed.',
            ], 422);
        }

        $center->registration_status = Center::STATUS_APPROVED;
        $center->rejection_reason = null;
        $center->is_active = true;
        $center->reviewed_by = $request->user()->id;
        $center->reviewed_at = Carbon::now();
        $center->save();

        AppNotification::create([
            'user_id' => $center->owner_id,
            'center_id' => $center->id,
            'type' => 'registration_approved',
            'title' => "You're on the map!",
            'message' => "{$center->name} was approved. Donors can now find your center.",
            'created_at' => Carbon::now(),
        ]);

        $formatted = ApiFormatter::center($center, null, null, true);
        $formatted['verification'] = $this->validator->verifyRegistration($center);

        return response()->json([
            'message' => 'Registration approved.',
            'data' => $formatted,
        ]);
    }

    public function reject(Request $request, int $id): JsonResponse
    {
        $center = Center::with(['categories', 'owner'])->find($id);
        if (! $center) {
            return response()->json(['message' => 'Registration not found.'], 404);
        }

        if ($center->registration_status !== Center::STATUS_PENDING) {
            return response()->json([
                'message' => 'This registration has already been reviewed.',
            ], 422);
        }

        $validator = Validator::make(
            $request->all(),
            ['reason' => ['required', 'string', 'min:1', 'max:1000']],
            ['reason.required' => 'Please enter a reason for rejection.']
        );

        if ($validator->fails()) {
            return response()->json([
                'message' => 'Please enter a reason for rejection.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $reason = trim((string) $request->input('reason'));
        if ($reason === '') {
            return response()->json([
                'message' => 'Please enter a reason for rejection.',
                'errors' => ['reason' => ['Please enter a reason for rejection.']],
            ], 422);
        }

        $center->registration_status = Center::STATUS_REJECTED;
        $center->rejection_reason = $reason;
        $center->reviewed_by = $request->user()->id;
        $center->reviewed_at = Carbon::now();
        $center->save();

        AppNotification::create([
            'user_id' => $center->owner_id,
            'center_id' => $center->id,
            'type' => 'registration_rejected',
            'title' => 'Your registration needs an update',
            'message' => "{$center->name} was rejected: {$reason}",
            'created_at' => Carbon::now(),
        ]);

        $formatted = ApiFormatter::center($center, null, null, true);
        $formatted['verification'] = $this->validator->verifyRegistration($center);

        return response()->json([
            'message' => 'Registration rejected.',
            'data' => $formatted,
        ]);
    }
}
