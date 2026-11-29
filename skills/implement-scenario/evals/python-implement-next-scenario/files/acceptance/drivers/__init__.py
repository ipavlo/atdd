"""Driver factory. Select a channel with ACCEPTANCE_DRIVER (default: pending)."""
import os

from .driver import ClockDriver, LinkShortenerDriver
from .pending import PendingClock, PendingDriver


def create_drivers() -> tuple[LinkShortenerDriver, ClockDriver]:
    kind = os.environ.get("ACCEPTANCE_DRIVER", "pending")
    if kind == "pending":
        return PendingDriver(), PendingClock()
    raise ValueError(f"Unknown ACCEPTANCE_DRIVER: {kind}")
