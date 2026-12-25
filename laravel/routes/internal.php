<?php

use App\Http\Controllers\Internal\AiCallbackController;
use App\Http\Controllers\Internal\PhotoReadController;
use App\Http\Middleware\VerifyServiceSignature;
use Illuminate\Support\Facades\Route;

Route::post('/v1/ai-callbacks', AiCallbackController::class)
    ->middleware(VerifyServiceSignature::class);

Route::get('/v1/photos/{photo}', PhotoReadController::class)
    ->name('internal.photos.read')
    ->middleware('signed');
