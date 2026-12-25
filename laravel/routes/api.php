<?php

use App\Http\Controllers\Api\AiTaskController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\CustomerController;
use App\Http\Controllers\Api\CustomerPhotoController;
use App\Http\Controllers\Api\DesignController;
use App\Http\Controllers\Api\PhotoController;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    Route::post('/auth/login', [AuthController::class, 'login']);

    Route::middleware('auth:sanctum')->group(function () {
        Route::post('/auth/logout', [AuthController::class, 'logout']);
        Route::get('/me', [AuthController::class, 'me']);

        Route::get('/customers', [CustomerController::class, 'index']);
        Route::post('/customers', [CustomerController::class, 'store']);
        Route::get('/customers/{customer}', [CustomerController::class, 'show']);
        Route::patch('/customers/{customer}', [CustomerController::class, 'update']);
        Route::post('/customers/{customer}/photos', [CustomerPhotoController::class, 'store']);

        // Photos without requiring a customer archive step.
        Route::post('/photos', [PhotoController::class, 'store']);
        Route::get('/photos/{photo}', [PhotoController::class, 'show']);

        Route::get('/designs', [DesignController::class, 'index']);
        Route::post('/designs', [DesignController::class, 'store']);
        Route::get('/designs/{design}', [DesignController::class, 'show']);
        Route::post('/designs/{design}/ai-generate', [DesignController::class, 'aiGenerate']);

        Route::get('/ai-tasks/{id}', [AiTaskController::class, 'show']);
    });
});
