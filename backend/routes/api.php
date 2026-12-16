<?php

use App\Http\Controllers\Api\AdminListingController;
use App\Http\Controllers\Api\AdminRegistrationController;
use App\Http\Controllers\Api\AdminUserController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\DonorCenterController;
use App\Http\Controllers\Api\ItemCategoryController;
use App\Http\Controllers\Api\NotificationController;
use App\Http\Controllers\Api\OrgCenterController;
use App\Http\Controllers\Api\SavedCenterController;
use Illuminate\Support\Facades\Route;

Route::post('/register', [AuthController::class, 'register']);
Route::post('/login', [AuthController::class, 'login']);

Route::middleware(['auth:sanctum', 'active'])->group(function () {
    Route::post('/logout', [AuthController::class, 'logout']);
    Route::get('/me', [AuthController::class, 'me']);
    Route::get('/item-categories', [ItemCategoryController::class, 'index']);

    Route::get('/notifications', [NotificationController::class, 'index']);
    Route::post('/notifications/{id}/read', [NotificationController::class, 'markAsRead']);

    Route::middleware('role:donor')->group(function () {
        Route::get('/centers', [DonorCenterController::class, 'index']);
        Route::get('/centers/{id}', [DonorCenterController::class, 'show']);

        Route::get('/saved-centers', [SavedCenterController::class, 'index']);
        Route::post('/saved-centers/{center}', [SavedCenterController::class, 'store']);
        Route::delete('/saved-centers/{center}', [SavedCenterController::class, 'destroy']);
    });

    Route::middleware('role:organization')->prefix('org')->group(function () {
        Route::get('/centers', [OrgCenterController::class, 'index']);
        Route::post('/centers', [OrgCenterController::class, 'store']);
        Route::match(['put', 'post'], '/centers/{id}', [OrgCenterController::class, 'update']);
        Route::post('/centers/{id}/deactivate', [OrgCenterController::class, 'deactivate']);
        Route::get('/centers/{id}/proof', [OrgCenterController::class, 'downloadProof']);
    });

    Route::middleware('role:admin')->prefix('admin')->group(function () {
        Route::get('/overview', [AdminRegistrationController::class, 'overview']);
        Route::get('/registrations', [AdminRegistrationController::class, 'index']);
        Route::get('/registrations/{id}', [AdminRegistrationController::class, 'show']);
        Route::get('/registrations/{id}/proof', [AdminRegistrationController::class, 'proof']);
        Route::post('/registrations/{id}/approve', [AdminRegistrationController::class, 'approve']);
        Route::post('/registrations/{id}/reject', [AdminRegistrationController::class, 'reject']);

        Route::get('/listings', [AdminListingController::class, 'index']);
        Route::put('/listings/{id}', [AdminListingController::class, 'update']);
        Route::delete('/listings/{id}', [AdminListingController::class, 'destroy']);

        Route::get('/users', [AdminUserController::class, 'index']);
        Route::post('/users/{id}/suspend', [AdminUserController::class, 'suspend']);
        Route::post('/users/{id}/reactivate', [AdminUserController::class, 'reactivate']);
        Route::delete('/users/{id}', [AdminUserController::class, 'destroy']);
    });
});
