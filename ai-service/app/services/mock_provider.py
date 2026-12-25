"""
Mock Provider — NOT a real AI model.

This module deliberately fabricates geometric placeholders so the
Laravel ↔ Python ↔ callback loop can be exercised before a real model
is integrated. Never describe its output as a real AI brow design result.
"""

from __future__ import annotations

from app.schemas.request import BrowDesignInput
from app.schemas.response import BrowResult

PROVIDER_NAME = "MockProvider"
MODEL_VERSION = "mock-brow-0.1"


def generate_brow_candidates(task_input: BrowDesignInput) -> BrowResult:
    """Return clearly marked mock brow paths derived only from image size heuristics."""
    width = task_input.image_width or 1000
    height = task_input.image_height or 1000

    # Simple normalized placeholders; confidence stays null because no model scored it.
    left = [
        {"cmd": "M", "x": 0.28, "y": 0.36},
        {"cmd": "C", "x1": 0.32, "y1": 0.30, "x2": 0.38, "y2": 0.30, "x": 0.42, "y": 0.35},
    ]
    right = [
        {"cmd": "M", "x": 0.72, "y": 0.36},
        {"cmd": "C", "x1": 0.68, "y1": 0.30, "x2": 0.62, "y2": 0.30, "x": 0.58, "y": 0.35},
    ]

    _ = (width, height, task_input.template_id)  # kept for future real provider parity

    return BrowResult(
        preview_asset_key=None,
        left_brow_path=left,
        right_brow_path=right,
        confidence=None,
        model_version=MODEL_VERSION,
        provider=PROVIDER_NAME,
        is_mock=True,
    )
