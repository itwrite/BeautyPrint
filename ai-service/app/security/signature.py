import hashlib
import hmac
import time
from fastapi import Header, HTTPException, Request


def sign(raw_body: bytes | str, secret: str, timestamp: int | None = None) -> tuple[str, str]:
    ts = str(timestamp if timestamp is not None else int(time.time()))
    if isinstance(raw_body, str):
        raw_body = raw_body.encode("utf-8")
    digest = hmac.new(secret.encode("utf-8"), f"{ts}.".encode("utf-8") + raw_body, hashlib.sha256).hexdigest()
    return ts, digest


async def verify_service_signature(
    request: Request,
    x_service_timestamp: str = Header(...),
    x_service_signature: str = Header(...),
) -> None:
    from app.config import settings

    if not x_service_timestamp.isdigit():
        raise HTTPException(status_code=403, detail="Invalid timestamp")
    skew = abs(int(time.time()) - int(x_service_timestamp))
    if skew > settings.ai_signature_max_skew:
        raise HTTPException(status_code=403, detail="Timestamp expired")

    raw = await request.body()
    expected = hmac.new(
        settings.ai_service_shared_secret.encode("utf-8"),
        f"{x_service_timestamp}.".encode("utf-8") + raw,
        hashlib.sha256,
    ).hexdigest()
    if not hmac.compare_digest(expected, x_service_signature):
        raise HTTPException(status_code=403, detail="Invalid signature")
