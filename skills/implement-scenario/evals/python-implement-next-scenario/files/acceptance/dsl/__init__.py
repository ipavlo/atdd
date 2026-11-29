"""Layer 2: the acceptance-test DSL for the link shortener."""
from dataclasses import dataclass

from acceptance.drivers import create_drivers

from .clock import Clock
from .context import Context
from .links import Links
from .visitor import Visitor


@dataclass
class Dsl:
    links: Links
    visitor: Visitor
    clock: Clock


def create_dsl() -> Dsl:
    driver, clock = create_drivers()
    ctx = Context(driver=driver, clock=clock)
    return Dsl(links=Links(ctx), visitor=Visitor(ctx), clock=Clock(ctx))
