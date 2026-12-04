# Python

Default runner: **pytest**. Keyword arguments with defaults are the natural way to make parameters optional.

## Layout

```
acceptance/
  __init__.py
  conftest.py            # fixtures: one DSL per test
  dsl/                   # layer 2
    __init__.py          # Dsl + create_dsl()
    aliases.py
    shop.py
    catalog.py
  drivers/               # layer 3
    __init__.py          # create_driver()
    driver.py            # Protocol + result types
    pending.py
  specs/                 # layer 1
    __init__.py
    test_login.py
    test_search.py
```

In `pyproject.toml`, keep the default `pytest` run on unit tests and run acceptance tests explicitly with `pytest acceptance`:

```toml
[tool.pytest.ini_options]
testpaths = ["tests"]
pythonpath = ["."]
```

## Aliases

```python
# acceptance/dsl/aliases.py
import uuid


class Aliases:
    def __init__(self) -> None:
        self._suffix = uuid.uuid4().hex[:5]
        self._to_real: dict[str, str] = {}

    def real(self, alias: str) -> str:
        """'alice' -> 'alice-k3f9x', stable within one test."""
        return self._to_real.setdefault(alias, f"{alias}-{self._suffix}")

    def alias_of(self, real: str) -> str | None:
        """Reverse lookup; None if the value belongs to another test."""
        return next((a for a, r in self._to_real.items() if r == real), None)
```

## Driver interface and pending driver

```python
# acceptance/drivers/driver.py
from dataclasses import dataclass
from typing import Literal, Protocol

RejectReason = Literal["bad_credentials", "locked"]


@dataclass(frozen=True)
class LoginResult:
    ok: bool
    reason: RejectReason | None = None


class ShopDriver(Protocol):
    def register_user(self, username: str, password: str) -> None: ...
    def login(self, username: str, password: str) -> LoginResult: ...
    def add_product(self, title: str, price_cents: int) -> None: ...
    def search(self, query: str) -> list[str]: ...
```

```python
# acceptance/drivers/pending.py
class NotImplementedDriverError(NotImplementedError):
    def __init__(self, operation: str) -> None:
        super().__init__(f"Protocol driver not implemented yet: {operation}")


class PendingDriver:
    def register_user(self, username, password):
        raise NotImplementedDriverError("register_user")

    def login(self, username, password):
        raise NotImplementedDriverError("login")

    def add_product(self, title, price_cents):
        raise NotImplementedDriverError("add_product")

    def search(self, query):
        raise NotImplementedDriverError("search")
```

```python
# acceptance/drivers/__init__.py
import os

from .driver import ShopDriver
from .pending import PendingDriver


def create_driver() -> ShopDriver:
    # Real drivers read ACCEPTANCE_TARGET_URL: set, they talk to that deployed system (CONTRACT §9).
    kind = os.environ.get("ACCEPTANCE_DRIVER", "pending")
    if kind == "pending":
        return PendingDriver()
    raise ValueError(f"Unknown ACCEPTANCE_DRIVER: {kind}")
```

## DSL

```python
# acceptance/dsl/shop.py
from acceptance.drivers.driver import LoginResult, RejectReason, ShopDriver

from .aliases import Aliases

DEFAULT_PASSWORD = "Secret-123!"


class Shop:
    def __init__(self, driver: ShopDriver, aliases: Aliases) -> None:
        self._driver, self._aliases = driver, aliases
        self._passwords: dict[str, str] = {}
        self._last_login: tuple[str, LoginResult] | None = None

    def register_user(self, user: str, *, password: str = DEFAULT_PASSWORD) -> None:
        self._passwords[user] = password
        self._driver.register_user(self._aliases.real(user), password)

    def login(self, user: str, *, password: str | None = None) -> None:
        """Strict: fails the test if the login is rejected."""
        result = self.attempt_login(user, password=password)
        assert result.ok, f"expected {user} to log in, but was rejected: {result.reason}"

    def attempt_login(self, user: str, *, password: str | None = None) -> LoginResult:
        pw = password or self._passwords.get(user, DEFAULT_PASSWORD)
        result = self._driver.login(self._aliases.real(user), pw)
        self._last_login = (user, result)
        return result

    def confirm_login_rejected(self, user: str, reason: RejectReason = "bad_credentials") -> None:
        assert self._last_login, "no login attempt recorded"
        who, result = self._last_login
        assert who == user, f"last login attempt was by {who}, not {user}"
        assert result == LoginResult(ok=False, reason=reason), f"login of {user}: {result}"
```

```python
# acceptance/dsl/catalog.py
from acceptance.drivers.driver import ShopDriver

from .aliases import Aliases


class Catalog:
    def __init__(self, driver: ShopDriver, aliases: Aliases) -> None:
        self._driver, self._aliases = driver, aliases
        self._last_results: list[str] = []

    def add_product(self, title: str, *, price: float = 9.99) -> None:
        self._driver.add_product(self._aliases.real(title), round(price * 100))

    def search(self, query: str) -> None:
        self._last_results = self._driver.search(query)

    def confirm_results(self, *expected_titles: str) -> None:
        """Compares only products created by this test."""
        mine = [a for t in self._last_results if (a := self._aliases.alias_of(t))]
        assert sorted(mine) == sorted(expected_titles), f"search results: {mine}"
```

```python
# acceptance/dsl/__init__.py
from dataclasses import dataclass

from acceptance.drivers import create_driver

from .aliases import Aliases
from .catalog import Catalog
from .shop import Shop


@dataclass
class Dsl:
    shop: Shop
    catalog: Catalog


def create_dsl() -> Dsl:
    driver, aliases = create_driver(), Aliases()
    return Dsl(shop=Shop(driver, aliases), catalog=Catalog(driver, aliases))
```

```python
# acceptance/conftest.py
import pytest

from acceptance.dsl import Dsl, create_dsl


@pytest.fixture
def dsl() -> Dsl:
    return create_dsl()


@pytest.fixture
def shop(dsl):
    return dsl.shop


@pytest.fixture
def catalog(dsl):
    return dsl.catalog
```

## Tests

```python
# acceptance/specs/test_search.py
"""C2 Search the catalog"""


def test_r3_e1_search_matches_titles_case_insensitively(catalog):
    catalog.add_product("Dune")
    catalog.add_product("Dune Messiah")
    catalog.add_product("Emma")

    catalog.search("dune")

    catalog.confirm_results("Dune", "Dune Messiah")
```

```python
# acceptance/specs/test_login.py
"""C1 Log in"""


def test_r1_e2_wrong_password_is_rejected(shop):
    shop.register_user("alice")

    shop.attempt_login("alice", password="wrong")

    shop.confirm_login_rejected("alice", "bad_credentials")
```

Run with `pytest acceptance -v`. Expected first run: every test fails with `NotImplementedDriverError: Protocol driver not implemented yet: ...`.
