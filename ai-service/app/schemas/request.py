from typing import Any
from pydantic import BaseModel, Field, HttpUrl


class DesignOptions(BaseModel):
    style: str = "natural"
    symmetry: bool = True


class BrowDesignInput(BaseModel):
    image_read_url: str
    image_width: int | None = None
    image_height: int | None = None
    face_landmarks: dict[str, Any] = Field(default_factory=dict)
    template_id: str = "natural_brow"
    template_version: str = "1.0"
    design_options: DesignOptions = Field(default_factory=DesignOptions)


class BrowDesignTaskRequest(BaseModel):
    task_id: str
    callback_url: str
    input: BrowDesignInput
