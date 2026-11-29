import pytest

from acceptance.dsl import Dsl, create_dsl


@pytest.fixture
def dsl() -> Dsl:
    return create_dsl()


@pytest.fixture
def links(dsl):
    return dsl.links


@pytest.fixture
def visitor(dsl):
    return dsl.visitor


@pytest.fixture
def clock(dsl):
    return dsl.clock
