#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$ROOT/.run"

LARAVEL_HOST="${LARAVEL_HOST:-0.0.0.0}"
LARAVEL_PORT="${LARAVEL_PORT:-8000}"
AI_HOST="${AI_HOST:-127.0.0.1}"
AI_PORT="${AI_PORT:-8090}"

port_busy() {
  local port="$1"
  python3 - "$port" << 'PY'
import socket, sys
port = int(sys.argv[1])
sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
sock.settimeout(0.3)
try:
    busy = sock.connect_ex(("127.0.0.1", port)) == 0
finally:
    sock.close()
sys.exit(0 if busy else 1)
PY
}

if port_busy "$LARAVEL_PORT"; then
  echo "Laravel port ${LARAVEL_PORT} is already in use. Start with another port, for example:"
  echo "  LARAVEL_PORT=8010 AI_PORT=${AI_PORT} ./scripts/run-local.sh"
  echo "If 8010 is also taken, choose a free port."
  exit 1
fi
if port_busy "$AI_PORT"; then
  echo "AI service port ${AI_PORT} is already in use. Start with another port, for example:"
  echo "  AI_PORT=8091 ./scripts/run-local.sh"
  exit 1
fi

cleanup() {
  [[ -f "$ROOT/.run/laravel.pid" ]] && kill "$(cat "$ROOT/.run/laravel.pid")" 2>/dev/null || true
  [[ -f "$ROOT/.run/queue.pid" ]] && kill "$(cat "$ROOT/.run/queue.pid")" 2>/dev/null || true
  [[ -f "$ROOT/.run/ai.pid" ]] && kill "$(cat "$ROOT/.run/ai.pid")" 2>/dev/null || true
}
trap cleanup EXIT

export APP_URL="http://127.0.0.1:${LARAVEL_PORT}"
export AI_SERVICE_BASE_URL="http://127.0.0.1:${AI_PORT}"
export AI_CALLBACK_PUBLIC_BASE_URL="http://127.0.0.1:${LARAVEL_PORT}"

cd "$ROOT/laravel"
php artisan serve --host="$LARAVEL_HOST" --port="$LARAVEL_PORT" >"$ROOT/.run/laravel.log" 2>&1 &
echo $! >"$ROOT/.run/laravel.pid"

php artisan queue:work --sleep=1 --tries=1 --timeout=60 >"$ROOT/.run/queue.log" 2>&1 &
echo $! >"$ROOT/.run/queue.pid"

cd "$ROOT/ai-service"
./.venv/bin/uvicorn app.main:app --host "$AI_HOST" --port "$AI_PORT" >"$ROOT/.run/ai.log" 2>&1 &
echo $! >"$ROOT/.run/ai.pid"

LAN_IP="$(ipconfig getifaddr en0 2>/dev/null || true)"
if [[ -z "$LAN_IP" ]]; then
  LAN_IP="$(hostname -I 2>/dev/null | awk '{print $1}' || true)"
fi

echo "Laravel  http://127.0.0.1:${LARAVEL_PORT}"
echo "AI       http://127.0.0.1:${AI_PORT}"
echo "Simulator API  http://127.0.0.1:${LARAVEL_PORT}/api/v1"
if [[ -n "$LAN_IP" ]]; then
  echo "Device API     http://${LAN_IP}:${LARAVEL_PORT}/api/v1"
fi
echo "Logs in  $ROOT/.run/"
echo "Press Ctrl+C to stop."
wait
