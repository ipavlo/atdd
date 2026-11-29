"""Test-environment DSL: control what "now" is."""
from datetime import datetime, timezone

from .context import Context


class Clock:
    def __init__(self, ctx: Context) -> None:
        self._ctx = ctx

    def set_now(self, when: str) -> None:
        """'2026-12-31 23:59' or '2026-12-31' (midnight), always UTC."""
        self._ctx.clock.set_now(datetime.fromisoformat(when).replace(tzinfo=timezone.utc))
