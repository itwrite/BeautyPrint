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
  "AI_SERVICE_BASE_URL" => "http://127.0.0.1:8090",
  "AI_SERVICE_SHARED_SECRET" => "dev-only-shared-secret-change-me",
  "AI_CALLBACK_PUBLIC_BASE_URL" => "http://127.0.0.1:8000",
  "AI_SIGNATURE_MAX_SKEW" => "300",
];
foreach ($pairs as $k => $v) {
  if (preg_match("/^".preg_quote($k, "/")."=/m", $env)) {
    $env = preg_replace("/^".preg_quote($k, "/")."=.*$/m", $k."=".$v, $env);
  } else {
    $env .= "\n".$k."=".$v."\n";
  }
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

echo "== Python AI service setup =="
cd "$ROOT/ai-service"
python3 -m venv .venv
./.venv/bin/pip install -r requirements.txt
cp -n .env.example .env || true

echo "Setup complete."
