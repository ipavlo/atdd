"""Layer 3 interface: channel-neutral system operations with concrete values.

A web-UI driver, a REST driver and an in-process driver can all implement
these protocols. Drivers return plain data; the DSL decides pass or fail.
"""
from dataclasses import dataclass
from datetime import date, datetime
from typing import Literal, Protocol

ShortenRejection = Literal["invalid_url", "code_taken", "invalid_code", "expiry_in_past"]
FollowRejection = Literal["expired", "not_found"]
ClickCountRefusal = Literal["not_owner"]


@dataclass(frozen=True)
class ShortenResult:
    ok: bool
    code: str | None = None  # the link's short code, when ok
    reason: ShortenRejection | None = None


@dataclass(frozen=True)
class FollowResult:
    redirected_to: str | None = None  # long URL, when redirected
    reason: FollowRejection | None = None

    @property
    def redirected(self) -> bool:
        return self.redirected_to is not None


@dataclass(frozen=True)
class ClickCountResult:
    count: int | None = None  # when visible
    reason: ClickCountRefusal | None = None


class LinkShortenerDriver(Protocol):
    def register_user(self, user_id: str) -> None: ...

    def shorten(
        self,
        user_id: str,
        long_url: str,
        custom_code: str | None,
        expires_on: date | None,
    ) -> ShortenResult: ...

    def follow(self, code: str) -> FollowResult: ...

    def click_count(self, user_id: str, code: str) -> ClickCountResult: ...


class ClockDriver(Protocol):
    """Test-environment: controls what "now" is for the system under test."""

    def set_now(self, now: datetime) -> None: ...
