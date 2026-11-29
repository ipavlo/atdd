"""C3 User sees how often their links are followed (docs/acceptance/link-shortening.md)"""


def test_r5_e1_new_link_has_no_clicks(links):
    links.shorten("alice", "promo")

    links.confirm_click_count("alice", "promo", 0)


def test_r5_e2_every_redirect_is_a_click(links, visitor):
    links.shorten("alice", "promo")

    visitor.follow("promo", times=3)

    links.confirm_click_count("alice", "promo", 3)


def test_r5_e3_follows_of_an_expired_link_are_not_clicks(links, visitor, clock):
    clock.set_now("2026-12-30")
    links.shorten("alice", "promo", expires="2026-12-31")
    visitor.follow("promo", times=2)
    clock.set_now("2027-01-02")

    visitor.attempt_follow("promo")

    links.confirm_click_count("alice", "promo", 2)


def test_r5_e4_clicks_are_counted_per_link(links, visitor):
    links.shorten("alice", "promo")
    links.shorten("alice", "docs")

    visitor.follow("promo", times=2)
    visitor.follow("docs")

    links.confirm_click_count("alice", "promo", 2)
    links.confirm_click_count("alice", "docs", 1)


def test_r6_e1_another_user_cannot_see_the_click_count(links, visitor):
    links.shorten("alice", "promo")
    visitor.follow("promo")

    links.attempt_view_clicks("bob", "promo")

    links.confirm_click_count_refused("bob", "promo", "not_owner")
