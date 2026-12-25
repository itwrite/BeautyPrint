<?php

namespace App\Http\Controllers\Api\Concerns;

use Illuminate\Http\JsonResponse;

trait ApiResponses
{
    protected function ok(mixed $data = null, int $status = 200): JsonResponse
    {
        return response()->json([
            'data' => $data,
            'request_id' => request()->header('X-Request-Id') ?? (string) str()->uuid(),
        ], $status);
    }

    protected function fail(string $code, string $message, int $status = 400, mixed $details = null): JsonResponse
    {
        return response()->json([
            'code' => $code,
            'message' => $message,
            'details' => $details,
            'request_id' => request()->header('X-Request-Id') ?? (string) str()->uuid(),
        ], $status);
    }
}
