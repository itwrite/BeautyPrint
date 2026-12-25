import uuid

from fastapi import APIRouter, BackgroundTasks, Depends

from app.schemas.request import BrowDesignTaskRequest
from app.schemas.response import AcceptResponse
from app.security.signature import verify_service_signature
from app.workers.task_worker import process_brow_design_task

router = APIRouter()


@router.post(
    "/internal/v1/brow-design-tasks",
    response_model=AcceptResponse,
    dependencies=[Depends(verify_service_signature)],
)
async def create_brow_design_task(
    payload: BrowDesignTaskRequest,
    background_tasks: BackgroundTasks,
) -> AcceptResponse:
    ai_job_id = f"ai_job_{uuid.uuid4().hex[:12]}"
    background_tasks.add_task(process_brow_design_task, payload, ai_job_id)
    return AcceptResponse(task_id=payload.task_id, ai_job_id=ai_job_id, status="accepted")
