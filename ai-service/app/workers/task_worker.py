import asyncio
import logging
import uuid

import httpx

from app.config import settings
from app.schemas.request import BrowDesignTaskRequest
from app.schemas.response import CallbackBody
from app.security.signature import sign
from app.services.brow_generation import run_brow_generation

logger = logging.getLogger(__name__)


async def process_brow_design_task(payload: BrowDesignTaskRequest, ai_job_id: str) -> None:
    await asyncio.sleep(settings.mock_process_delay_seconds)

    try:
        result = run_brow_generation(payload.input)
        body = CallbackBody(
            task_id=payload.task_id,
            ai_job_id=ai_job_id,
            status="succeeded",
            result=result,
            error=None,
        )
    except Exception as exc:  # noqa: BLE001 - worker must always callback
        logger.exception("Mock brow generation failed")
        body = CallbackBody(
            task_id=payload.task_id,
            ai_job_id=ai_job_id,
            status="failed",
            result=None,
            error={"code": "mock_provider_error", "message": str(exc)},
        )

    raw = body.model_dump_json().encode("utf-8")
    ts, signature = sign(raw, settings.ai_service_shared_secret)

    async with httpx.AsyncClient(timeout=30.0) as client:
        response = await client.post(
            payload.callback_url,
            content=raw,
            headers={
                "Content-Type": "application/json",
                "X-Service-Timestamp": ts,
                "X-Service-Signature": signature,
                "X-Request-Id": str(uuid.uuid4()),
            },
        )
        if response.status_code >= 400:
            logger.error(
                "Callback failed status=%s body=%s",
                response.status_code,
                response.text[:500],
            )
