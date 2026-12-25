from app.schemas.request import BrowDesignInput
from app.schemas.response import BrowResult
from app.services import mock_provider


def run_brow_generation(task_input: BrowDesignInput) -> BrowResult:
    """Dispatch to the active provider. Currently only MockProvider is wired."""
    return mock_provider.generate_brow_candidates(task_input)
