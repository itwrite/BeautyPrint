from fastapi import FastAPI

from app.api.brow_design import router as brow_router

app = FastAPI(
    title="BeautyPrint AI Service",
    version="0.1.0",
    description="Independent AI inference service. Current brow generation uses MockProvider only.",
)

app.include_router(brow_router)


@app.get("/healthz")
def healthz() -> dict[str, str]:
    return {"status": "ok"}


@app.get("/readyz")
def readyz() -> dict[str, object]:
    return {
        "status": "ready",
        "provider": "MockProvider",
        "is_mock": True,
        "note": "Real AI model is not integrated yet.",
    }
