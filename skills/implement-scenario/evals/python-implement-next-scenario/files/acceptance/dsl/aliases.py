import uuid


class Aliases:
    """Maps test aliases ('alice', 'summer-sale') to values unique to this test.

    Lets tests run in parallel against one long-lived system without colliding
    on user names or custom codes, while still reading naturally.
    """

    def __init__(self) -> None:
        self._suffix = uuid.uuid4().hex[:5]
        self._to_real: dict[tuple[str, str], str] = {}

    def real(self, alias: str, kind: str = "user") -> str:
        """'alice' -> 'alice-k3f9x', stable within one test."""
        return self._to_real.setdefault((kind, alias), f"{alias}-{self._suffix}")

    def alias_of(self, real: str, kind: str = "user") -> str | None:
        """Reverse lookup; None if the value belongs to another test."""
        return next((a for (k, a), r in self._to_real.items() if k == kind and r == real), None)
