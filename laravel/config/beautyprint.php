<?php

return [
    'ai_service_base_url' => env('AI_SERVICE_BASE_URL', 'http://127.0.0.1:8090'),
    'ai_service_shared_secret' => env('AI_SERVICE_SHARED_SECRET', 'dev-only-change-me'),
    'ai_callback_public_base_url' => env('AI_CALLBACK_PUBLIC_BASE_URL', env('APP_URL', 'http://127.0.0.1:8000')),
    'signature_max_skew_seconds' => (int) env('AI_SIGNATURE_MAX_SKEW', 300),
];
