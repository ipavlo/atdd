"""DSL for users acting on their links: shortening and click counts."""
from datetime import date

from acceptance.drivers.driver import (
    ClickCountRefusal,
    ClickCountResult,
    ShortenRejection,
    ShortenResult,
)

from .context import Context, KnownLink

DEFAULT_URL = "https://example.com/articles/2026/a-rather-long-path/that-nobody-wants-to-type?ref=newsletter"


class Links:
    def __init__(self, ctx: Context) -> None:
        self._ctx = ctx
        self._last_shorten: tuple[str, ShortenResult] | None = None
        self._last_view: tuple[str, str, ClickCountResult] | None = None
        self._unnamed = 0

    # --- shortening -------------------------------------------------------

    def shorten(
        self,
        owner: str,
        link: str,
        *,
        url: str = DEFAULT_URL,
        code: str | None = None,
        expires: str | None = None,
    ) -> None:
        """Strict: fails the test if the system rejects the shortening."""
        result = self.attempt_shorten(owner, link, url=url, code=code, expires=expires)
        assert result.ok, f"expected {owner} to shorten {url}, but it was rejected: {result.reason}"

    def attempt_shorten(
        self,
        owner: str,
        link: str | None = None,
        *,
        url: str = DEFAULT_URL,
        code: str | None = None,
        expires: str | None = None,
    ) -> ShortenResult:
        """Records the outcome (accepted or rejected) for a following check."""
        real_code = self._ctx.aliases.real(code, "code") if code is not None else None
        expires_on = date.fromisoformat(expires) if expires is not None else None
        result = self._ctx.driver.shorten(self._ctx.user(owner), url, real_code, expires_on)
        self._last_shorten = (owner, result)
        if result.ok:
            assert result.code, "system accepted the shortening but returned no short code"
            if link is None:
                self._unnamed += 1
                link = f"unnamed-link-{self._unnamed}"
            self._ctx.remember_link(link, KnownLink(owner=owner, code=result.code, url=url))
        return result

    def confirm_shorten_rejected(self, owner: str, reason: ShortenRejection) -> None:
        assert self._last_shorten, "no shortening attempt recorded"
        who, result = self._last_shorten
        assert who == owner, f"last shortening attempt was by {who}, not {owner}"
        assert not result.ok, f"expected {owner}'s shortening to be rejected ({reason}), but it was accepted"
        assert result.reason == reason, (
            f"expected {owner}'s shortening to be rejected because of {reason}, "
            f"but it was rejected because of {result.reason}"
        )

    def confirm_short_code(self, link: str, code: str) -> None:
        actual = self._ctx.link(link).code
        actual_alias = self._ctx.aliases.alias_of(actual, "code") or actual
        assert actual_alias == code, f"expected link '{link}' to have short code {code}, but was {actual_alias}"

    # --- click counts -----------------------------------------------------

    def confirm_click_count(self, owner: str, link: str, count: int) -> None:
        result = self._ctx.driver.click_count(self._ctx.user(owner), self._ctx.link(link).code)
        assert result.reason is None, f"{owner} was refused the click count of '{link}': {result.reason}"
        noun = "click" if count == 1 else "clicks"
        assert result.count == count, f"expected {owner} to see {count} {noun} for '{link}', but saw {result.count}"

    def attempt_view_clicks(self, user: str, link: str) -> None:
        result = self._ctx.driver.click_count(self._ctx.user(user), self._ctx.link(link).code)
        self._last_view = (user, link, result)

    def confirm_click_count_refused(self, user: str, link: str, reason: ClickCountRefusal = "not_owner") -> None:
        assert self._last_view, "no click-count request recorded"
        who, which, result = self._last_view
        assert (who, which) == (user, link), f"last click-count request was {who} for '{which}'"
        assert result.reason == reason, (
            f"expected {user} to be refused the click count of '{link}' ({reason}), "
            f"but got count={result.count}, reason={result.reason}"
        )
        assert result.count is None, f"{user} was refused but still shown a count of {result.count}"
