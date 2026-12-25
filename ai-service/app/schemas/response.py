from typing import Any, Literal
from pydantic import BaseModel, Field


class AcceptResponse(BaseModel):
    task_id: str
    ai_job_id: str
    status: Literal["accepted"] = "accepted"


class BrowResult(BaseModel):
    preview_asset_key: str | None = None
    left_brow_path: list[dict[str, Any]] = Field(default_factory=list)
    right_brow_path: list[dict[str, Any]] = Field(default_factory=list)
    confidence: float | None = None
    model_version: str
    provider: str
    is_mock: bool


class CallbackBody(BaseModel):
    task_id: str
    ai_job_id: str
    status: Literal["succeeded", "failed"]
    result: BrowResult | None = None
    error: dict[str, Any] | None = None
