"""C1 User shortens a long URL (docs/acceptance/link-shortening.md)"""


def test_r1_e1_shortened_link_redirects_to_the_long_url(links, visitor):
    links.shorten("alice", "article", url="https://example.com/articles/2026/how-to-share-long-links")

    visitor.attempt_follow("article")

    visitor.confirm_redirected_to("https://example.com/articles/2026/how-to-share-long-links")


def test_r1_e2_something_that_is_not_a_url_cannot_be_shortened(links):
    links.attempt_shorten("alice", url="not a url")

    links.confirm_shorten_rejected("alice", "invalid_url")


def test_r1_e3_unknown_short_code_does_not_redirect(visitor):
    visitor.attempt_follow_code("no-such-code")

    visitor.confirm_not_redirected("not_found")


def test_r2_e1_custom_code_is_used_for_the_link(links, visitor):
    links.shorten("alice", "sale", url="https://shop.example.com/campaigns/summer-2026", code="summer-sale")

    links.confirm_short_code("sale", "summer-sale")
    visitor.attempt_follow("sale")
    visitor.confirm_redirected_to("https://shop.example.com/campaigns/summer-2026")


def test_r2_e2_code_already_taken_by_another_user_is_rejected(links, visitor):
    links.shorten("bob", "bobs-sale", url="https://bob.example.com/sale", code="summer-sale")

    links.attempt_shorten("alice", url="https://alice.example.com/sale", code="summer-sale")

    links.confirm_shorten_rejected("alice", "code_taken")
    visitor.attempt_follow("bobs-sale")
    visitor.confirm_redirected_to("https://bob.example.com/sale")


def test_r2_e3_code_already_taken_by_the_same_user_is_rejected(links):
    links.shorten("alice", "first", url="https://example.com/first", code="summer-sale")

    links.attempt_shorten("alice", url="https://example.com/second", code="summer-sale")

    links.confirm_shorten_rejected("alice", "code_taken")


def test_r2_e4_code_of_an_expired_link_stays_taken(links, clock):
    clock.set_now("2026-12-01")
    links.shorten("bob", "bobs-sale", code="summer-sale", expires="2026-12-31")
    clock.set_now("2027-01-05")

    links.attempt_shorten("alice", code="summer-sale")

    links.confirm_shorten_rejected("alice", "code_taken")


def test_r2_e5_malformed_custom_code_is_rejected(links):
    links.attempt_shorten("alice", code="summer sale!")

    links.confirm_shorten_rejected("alice", "invalid_code")
