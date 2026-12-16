<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\User;
use App\Support\ApiFormatter;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AdminUserController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $role = strtolower((string) $request->query('role', 'all'));
        $search = strtolower(trim((string) $request->query('q', '')));

        $query = User::query()->orderBy('name');

        if (in_array($role, [User::ROLE_DONOR, User::ROLE_ORGANIZATION, User::ROLE_ADMIN], true)) {
            $query->where('role', $role);
        }

        if ($search !== '') {
            $like = "%{$search}%";
            $query->where(function ($sub) use ($like) {
                $sub->whereRaw('LOWER(name) LIKE ?', [$like])
                    ->orWhereRaw('LOWER(email) LIKE ?', [$like]);
            });
        }

        $users = $query->get();

        return response()->json([
            'data' => $users->map(fn (User $u) => ApiFormatter::user($u))->values()->all(),
        ]);
    }

    public function suspend(Request $request, int $id): JsonResponse
    {
        $target = User::find($id);
        if (! $target) {
            return response()->json(['message' => 'User not found.'], 404);
        }

        if ($target->id === $request->user()->id) {
            return response()->json([
                'message' => 'You cannot change your own account.',
            ], 422);
        }

        $target->status = User::STATUS_SUSPENDED;
        $target->save();
        $target->tokens()->delete();

        return response()->json([
            'message' => 'Account suspended.',
            'data' => ApiFormatter::user($target),
        ]);
    }

    public function reactivate(Request $request, int $id): JsonResponse
    {
        $target = User::find($id);
        if (! $target) {
            return response()->json(['message' => 'User not found.'], 404);
        }

        if ($target->id === $request->user()->id) {
            return response()->json([
                'message' => 'You cannot change your own account.',
            ], 422);
        }

        $target->status = User::STATUS_ACTIVE;
        $target->save();

        return response()->json([
            'message' => 'Account reactivated.',
            'data' => ApiFormatter::user($target),
        ]);
    }

    public function destroy(Request $request, int $id): JsonResponse
    {
        $target = User::find($id);
        if (! $target) {
            return response()->json(['message' => 'User not found.'], 404);
        }

        if ($target->id === $request->user()->id) {
            return response()->json([
                'message' => 'You cannot change your own account.',
            ], 422);
        }

        $target->tokens()->delete();
        $target->delete();

        return response()->json([
            'message' => 'Account deleted.',
        ]);
    }
}
