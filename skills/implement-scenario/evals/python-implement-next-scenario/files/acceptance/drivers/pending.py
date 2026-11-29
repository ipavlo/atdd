"""Placeholder drivers: every operation fails with a clear not-implemented error.

This is the expected red state of ATDD: the specification exists, the system
(and the driver that reaches it) does not yet.
"""


class NotImplementedDriverError(NotImplementedError):
    def __init__(self, operation: str) -> None:
        super().__init__(f"Protocol driver not implemented yet: {operation}")


class PendingDriver:
    def register_user(self, user_id):
        raise NotImplementedDriverError("register_user")

    def shorten(self, user_id, long_url, custom_code, expires_on):
        raise NotImplementedDriverError("shorten")

    def follow(self, code):
        raise NotImplementedDriverError("follow")

    def click_count(self, user_id, code):
        raise NotImplementedDriverError("click_count")


class PendingClock:
    def set_now(self, now):
        raise NotImplementedDriverError("clock.set_now")
