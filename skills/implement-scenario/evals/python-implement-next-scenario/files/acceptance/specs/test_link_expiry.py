"""C2 User limits how long a link works (docs/acceptance/link-shortening.md)"""


def test_r3_e1_link_redirects_before_its_expiry_date(links, visitor, clock):
    clock.set_now("2026-12-30 10:00")
    links.shorten("alice", "promo", url="https://example.com/promo", expires="2026-12-31")

    visitor.attempt_follow("promo")

    visitor.confirm_redirected_to("https://example.com/promo")


def test_r3_e2_link_still_redirects_on_the_last_minute_of_its_expiry_date(links, visitor, clock):
    clock.set_now("2026-12-31 23:59")
    links.shorten("alice", "promo", expires="2026-12-31")

    visitor.attempt_follow("promo")

    visitor.confirm_redirected()


def test_r3_e3_link_stops_redirecting_after_its_expiry_date(links, visitor, clock):
    clock.set_now("2026-12-01")
    links.shorten("alice", "promo", expires="2026-12-31")
    clock.set_now("2027-01-01 00:00")

    visitor.attempt_follow("promo")

    visitor.confirm_not_redirected("expired")


def test_r3_e4_link_without_expiry_date_keeps_redirecting(links, visitor, clock):
    clock.set_now("2026-12-01")
    links.shorten("alice", "promo")
    clock.set_now("2036-12-01")

    visitor.attempt_follow("promo")

    visitor.confirm_redirected()


def test_r4_e1_expiry_date_in_the_past_is_rejected(links, clock):
    clock.set_now("2026-12-01")

    links.attempt_shorten("alice", expires="2026-11-30")

    links.confirm_shorten_rejected("alice", "expiry_in_past")
