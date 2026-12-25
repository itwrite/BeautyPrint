#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LARAVEL_PORT="${LARAVEL_PORT:-8000}"
AI_PORT="${AI_PORT:-8090}"
API="http://127.0.0.1:${LARAVEL_PORT}/api/v1"
IMG="$ROOT/.run/sample-face.jpg"

mkdir -p "$ROOT/.run"
python3 - <<'PY'
from pathlib import Path
import base64
jpeg = base64.b64decode(
    "/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/2wBDAQkJCQwLDBgNDRgyIRwhMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjL/wAARCAABAAEDASIAAhEBAxEB/8QAFQABAQAAAAAAAAAAAAAAAAAAAAn/xAAUEAEAAAAAAAAAAAAAAAAAAAAA/8QAFQEBAQAAAAAAAAAAAAAAAAAAAAX/xAAUEQEAAAAAAAAAAAAAAAAAAAAA/9oADAMBAAIQAxAAAAG+f//EABQQAQAAAAAAAAAAAAAAAAAAAAD/2gAIAQEAAQUCf//EABQRAQAAAAAAAAAAAAAAAAAAAAD/2gAIAQMBAT8Bf//EABQRAQAAAAAAAAAAAAAAAAAAAAD/2gAIAQIBAT8Bf//Z"
)
Path("/workspace/beautyprint/BeautyPrint/.run/sample-face.jpg").write_bytes(jpeg)
PY

echo "== health =="
curl -fsS "http://127.0.0.1:${LARAVEL_PORT}/up" >/dev/null
curl -fsS "http://127.0.0.1:${AI_PORT}/healthz" >/dev/null
curl -fsS "http://127.0.0.1:${AI_PORT}/readyz" | tee "$ROOT/.run/readyz.json"
echo

echo "== login =="
LOGIN=$(curl -fsS -X POST "$API/auth/login" -H 'Content-Type: application/json' \
  -d '{"email":"demo@beautyprint.local","password":"password","device_name":"e2e"}')
TOKEN=$(php -r 'echo json_decode(file_get_contents("php://stdin"), true)["data"]["token"];' <<<"$LOGIN")
AUTH="Authorization: Bearer $TOKEN"

echo "== create customer =="
CUSTOMER=$(curl -fsS -X POST "$API/customers" -H "$AUTH" -H 'Content-Type: application/json' \
  -d '{"name":"E2E Client"}')
CID=$(php -r 'echo json_decode(file_get_contents("php://stdin"), true)["data"]["id"];' <<<"$CUSTOMER")
echo "customer_id=$CID"

echo "== upload photo =="
PHOTO=$(curl -fsS -X POST "$API/customers/$CID/photos" -H "$AUTH" -F "photo=@$IMG;type=image/jpeg")
PID=$(php -r 'echo json_decode(file_get_contents("php://stdin"), true)["data"]["id"];' <<<"$PHOTO")
echo "photo_id=$PID"

echo "== create design =="
DESIGN=$(curl -fsS -X POST "$API/designs" -H "$AUTH" -H 'Content-Type: application/json' \
  -d "{\"customer_id\":$CID,\"customer_photo_id\":$PID,\"title\":\"E2E Design\"}")
DID=$(php -r 'echo json_decode(file_get_contents("php://stdin"), true)["data"]["id"];' <<<"$DESIGN")
echo "design_id=$DID"

echo "== create AI task =="
TASK=$(curl -fsS -X POST "$API/designs/$DID/ai-generate" -H "$AUTH" -H 'Content-Type: application/json' \
  -d '{"template_id":"natural_brow","idempotency_key":"e2e-'"$(date +%s)"'"}')
TID=$(php -r 'echo json_decode(file_get_contents("php://stdin"), true)["data"]["id"];' <<<"$TASK")
echo "task_id=$TID"

echo "== poll result =="
STATUS=""
for i in $(seq 1 40); do
  RESP=$(curl -fsS "$API/ai-tasks/$TID" -H "$AUTH")
  STATUS=$(php -r 'echo json_decode(file_get_contents("php://stdin"), true)["data"]["status"];' <<<"$RESP")
  echo "try $i status=$STATUS"
  if [[ "$STATUS" == "succeeded" || "$STATUS" == "failed" || "$STATUS" == "cancelled" ]]; then
    echo "$RESP" | tee "$ROOT/.run/e2e-task.json"
    break
  fi
  sleep 0.5
done

php -r '
$j=json_decode(file_get_contents("/workspace/beautyprint/BeautyPrint/.run/e2e-task.json"), true);
$data=$j["data"];
if (($data["status"] ?? "") !== "succeeded") { fwrite(STDERR, "E2E failed status=".($data["status"]??"?")."\n"); exit(1); }
$isMock = $data["result"]["is_mock"] ?? false;
$provider = $data["result"]["provider"] ?? "";
echo "E2E OK status=succeeded provider={$provider} is_mock=".($isMock?"true":"false")."\n";
if (!$isMock || $provider !== "MockProvider") {
  fwrite(STDERR, "Expected MockProvider marked result\n"); exit(1);
}
echo "NOTE: MockProvider result is not a real AI brow design.\n";
'
