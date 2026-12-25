#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$ROOT/.run"

cleanup() {
  [[ -f "$ROOT/.run/laravel.pid" ]] && kill "$(cat "$ROOT/.run/laravel.pid")" 2>/dev/null || true
  [[ -f "$ROOT/.run/queue.pid" ]] && kill "$(cat "$ROOT/.run/queue.pid")" 2>/dev/null || true
  [[ -f "$ROOT/.run/ai.pid" ]] && kill "$(cat "$ROOT/.run/ai.pid")" 2>/dev/null || true
}
trap cleanup EXIT

cd "$ROOT/laravel"
php artisan serve --host=127.0.0.1 --port=8000 >"$ROOT/.run/laravel.log" 2>&1 &
echo $! >"$ROOT/.run/laravel.pid"

php artisan queue:work --sleep=1 --tries=1 --timeout=60 >"$ROOT/.run/queue.log" 2>&1 &
echo $! >"$ROOT/.run/queue.pid"

cd "$ROOT/ai-service"
./.venv/bin/uvicorn app.main:app --host 127.0.0.1 --port 8090 >"$ROOT/.run/ai.log" 2>&1 &
echo $! >"$ROOT/.run/ai.pid"

echo "Laravel  http://127.0.0.1:8000"
echo "AI       http://127.0.0.1:8090"
echo "Logs in  $ROOT/.run/"
echo "Press Ctrl+C to stop."
wait
