<?php

return [
    'zhipu_api_key' => env('ZHIPU_API_KEY', ''),
    'zhipu_base_url' => env('ZHIPU_BASE_URL', 'https://open.bigmodel.cn/api/coding/paas/v4'),
    'zhipu_model' => env('ZHIPU_MODEL', 'glm-5.3-flash'),
    'zhipu_timeout_seconds' => (int) env('ZHIPU_TIMEOUT_SECONDS', 90),
    'zhipu_max_tokens' => (int) env('ZHIPU_MAX_TOKENS', 16384),
    'zhipu_image_max_bytes' => (int) env('ZHIPU_IMAGE_MAX_BYTES', 8000000),
];
