"""DSL for anyone following short links."""
from acceptance.drivers.driver import FollowRejection, FollowResult

from .context import Context


class Visitor:
    def __init__(self, ctx: Context) -> None:
        self._ctx = ctx
        self._last: tuple[str, FollowResult] | None = None

    def follow(self, link: str, *, times: int = 1) -> None:
        """Strict: fails the test unless every follow redirects."""
        for _ in range(times):
            result = self.attempt_follow(link)
            assert result.redirected, f"expected '{link}' to redirect, but it did not: {result.reason}"

    def attempt_follow(self, link: str) -> FollowResult:
        return self._record(f"'{link}'", self._ctx.driver.follow(self._ctx.link(link).code))

    def attempt_follow_code(self, code: str) -> FollowResult:
        """Follow a raw short code that no link in this test was created with."""
        real = self._ctx.aliases.real(code, "code")
        return self._record(f"code {code}", self._ctx.driver.follow(real))

    def confirm_redirected(self) -> None:
        what, result = self._require_last()
        assert result.redirected, f"expected {what} to redirect, but it did not: {result.reason}"

    def confirm_redirected_to(self, url: str) -> None:
        what, result = self._require_last()
        assert result.redirected_to == url, (
            f"expected {what} to redirect to {url}, but got "
            f"{result.redirected_to or 'no redirect (' + str(result.reason) + ')'}"
        )

    def confirm_not_redirected(self, reason: FollowRejection) -> None:
        what, result = self._require_last()
        assert not result.redirected, f"expected {what} not to redirect ({reason}), but it redirected to {result.redirected_to}"
        assert result.reason == reason, f"expected {what} not to redirect because {reason}, but because {result.reason}"

    def _record(self, what: str, result: FollowResult) -> FollowResult:
        self._last = (what, result)
        return result

    def _require_last(self) -> tuple[str, FollowResult]:
        assert self._last, "no follow recorded"
        return self._last
