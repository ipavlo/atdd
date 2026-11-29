"""Per-test state shared by the DSL objects. Never shared between tests."""
from dataclasses import dataclass, field

from acceptance.drivers.driver import ClockDriver, LinkShortenerDriver

from .aliases import Aliases


@dataclass(frozen=True)
class KnownLink:
    owner: str  # user alias
    code: str  # real short code in the system
    url: str


@dataclass
class Context:
    driver: LinkShortenerDriver
    clock: ClockDriver
    aliases: Aliases = field(default_factory=Aliases)
    _registered: set[str] = field(default_factory=set)
    _links: dict[str, KnownLink] = field(default_factory=dict)

    def user(self, alias: str) -> str:
        """Real user id for an alias; registers the user on first use."""
        real = self.aliases.real(alias, "user")
        if alias not in self._registered:
            self.driver.register_user(real)
            self._registered.add(alias)
        return real

    def remember_link(self, alias: str, link: KnownLink) -> None:
        assert alias not in self._links, f"test bug: link alias '{alias}' is used twice"
        self._links[alias] = link

    def link(self, alias: str) -> KnownLink:
        assert alias in self._links, f"test bug: no link '{alias}' was created in this test"
        return self._links[alias]
