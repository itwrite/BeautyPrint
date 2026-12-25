#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

echo "== Laravel setup =="
cd "$ROOT/laravel"
if [[ ! -f .env ]]; then
  cp .env.example .env
fi
php -r '
$env = file_get_contents(".env");
$pairs = [
  "APP_NAME" => "BeautyPrint",
  "APP_URL" => "http://127.0.0.1:8000",
  "DB_CONNECTION" => "sqlite",
  "QUEUE_CONNECTION" => "database",
  "CACHE_STORE" => "database",
  "SESSION_DRIVER" => "database",
  "ZHIPU_BASE_URL" => "https://open.bigmodel.cn/api/coding/paas/v4",
  "ZHIPU_MODEL" => "glm-4.6v",
  "ZHIPU_TIMEOUT_SECONDS" => "90",
  "ZHIPU_MAX_TOKENS" => "4096",
  "ZHIPU_IMAGE_MAX_BYTES" => "8000000",
];
foreach ($pairs as $k => $v) {
  if (preg_match("/^".preg_quote($k, "/")."=/m", $env)) {
    $env = preg_replace("/^".preg_quote($k, "/")."=.*$/m", $k."=".$v, $env);
  } else {
    $env .= "\n".$k."=".$v."\n";
  }
}
# Ensure ZHIPU_API_KEY key exists (empty) without overwriting a real local value.
if (!preg_match("/^ZHIPU_API_KEY=/m", $env)) {
  $env .= "\nZHIPU_API_KEY=\n";
}
# Drop retired Python AI service settings if present.
foreach (["AI_SERVICE_BASE_URL","AI_SERVICE_SHARED_SECRET","AI_CALLBACK_PUBLIC_BASE_URL","AI_SIGNATURE_MAX_SKEW"] as $old) {
  $env = preg_replace("/^".preg_quote($old, "/")."=.*\n?/m", "", $env);
}
file_put_contents(".env", $env);
'
if ! grep -q '^APP_KEY=base64:' .env; then
  php artisan key:generate --force
fi
mkdir -p database
touch database/database.sqlite
php artisan migrate --force
php artisan db:seed --force

echo "Setup complete."
echo "Put your Zhipu key in laravel/.env as ZHIPU_API_KEY=... (gitignored)."
