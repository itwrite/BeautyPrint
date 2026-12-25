import hashlib
import hmac
import time

from fastapi.testclient import TestClient

from app.config import settings
from app.main import app
from app.schemas.request import BrowDesignInput
from app.services.mock_provider import generate_brow_candidates


client = TestClient(app)


def _sign(raw: bytes) -> dict[str, str]:
    ts = str(int(time.time()))
    sig = hmac.new(
        settings.ai_service_shared_secret.encode(),
        f"{ts}.".encode() + raw,
        hashlib.sha256,
    ).hexdigest()
    return {"X-Service-Timestamp": ts, "X-Service-Signature": sig}


def test_health():
    assert client.get("/healthz").json()["status"] == "ok"
    ready = client.get("/readyz").json()
    assert ready["is_mock"] is True


def test_mock_provider_marks_result():
    result = generate_brow_candidates(BrowDesignInput(image_read_url="http://example.invalid/x.jpg"))
    assert result.is_mock is True
    assert result.provider == "MockProvider"
    assert result.confidence is None


def test_reject_bad_signature():
    raw = b'{"task_id":"t1","callback_url":"http://127.0.0.1/cb","input":{"image_read_url":"http://x"}}'
    response = client.post(
        "/internal/v1/brow-design-tasks",
        content=raw,
        headers={"Content-Type": "application/json", "X-Service-Timestamp": str(int(time.time())), "X-Service-Signature": "nope"},
    )
    assert response.status_code == 403


def test_accept_signed_task(monkeypatch):
    called = {}

    async def fake_process(payload, ai_job_id):
        called["task_id"] = payload.task_id
        called["ai_job_id"] = ai_job_id

    monkeypatch.setattr("app.api.brow_design.process_brow_design_task", fake_process)

    body = {
        "task_id": "task_abc",
        "callback_url": "http://127.0.0.1:8000/internal/v1/ai-callbacks",
        "input": {"image_read_url": "http://example.invalid/photo.jpg", "image_width": 100, "image_height": 200},
    }
    import json
    raw = json.dumps(body).encode()
    response = client.post(
        "/internal/v1/brow-design-tasks",
        content=raw,
        headers={"Content-Type": "application/json", **_sign(raw)},
    )
    assert response.status_code == 200
    data = response.json()
    assert data["status"] == "accepted"
    assert data["task_id"] == "task_abc"
    assert called["task_id"] == "task_abc"
