# Link shortening: acceptance analysis

> Source: user story in conversation ("As a user I want to shorten a long URL so I can share it ...")
> Status: draft, 9 open questions / assumptions

## Summary
A signed-in user shortens a long URL into a short link and shares it. They may choose their own short code, which must be unique. A link may have an expiry date, after which it stops redirecting. Every redirect counts as a click, and the owner of a link (and only the owner) can see its click count.

## Actors and channels
| Actor | Goal(s) | Channel(s) |
|---|---|---|
| User (link owner) | Shorten URLs, choose a short code, set an expiry, see click counts of their own links | Not stated. Likely web app and/or REST API (⚠ Q1) |
| Visitor | Follow a short link to reach the long URL | HTTP redirect (browser) |
| Clock | Makes links expire | Time passing (test-environment: controlled clock) |

## Glossary
| Term | Meaning | Notes / synonyms to avoid |
|---|---|---|
| User | A person with an account who creates links | "Owner" when talking about a specific link |
| Visitor | Anyone who follows a short link; need not be a user | Not "clicker" |
| Long URL | The original address a link points to | Not "target", "destination" |
| Short code | The unique token identifying a link (`summer-sale`, `x7Kp2`) | Not "slug", "alias", "key" |
| Custom code | A short code the owner picked instead of a generated one | |
| Link | A short code + long URL + owner + optional expiry date | Not "short URL" when meaning the record |
| Shorten | Create a link for a long URL | |
| Follow | A visitor opens a short code and is redirected to its long URL | |
| Click | One successful redirect of a link | Failed follows (expired, unknown) are not clicks |
| Expiry date | Last day on which a link still redirects | |
| Expired | Past its expiry date: no longer redirects | |

## Capabilities

### C1. User shortens a long URL

**R1. Shortening a long URL creates a link whose short code redirects to it**
- **R1.E1 Shortened link redirects to the long URL**
  Given Alice is a user
  When Alice shortens `https://example.com/articles/2026/how-to-share-long-links`
  Then following the link redirects to `https://example.com/articles/2026/how-to-share-long-links`
- **R1.E2 Something that is not a URL cannot be shortened** ⚠ Assumption A2
  When Alice shortens `not a url`
  Then the shortening is rejected as an invalid URL
- **R1.E3 Unknown short code does not redirect**
  Given no link has the short code `no-such-code`
  When a visitor follows `no-such-code`
  Then the visitor is not redirected, because the link is not found

**R2. A user may pick a custom code; it must be unique**
- **R2.E1 Custom code is used for the link**
  When Alice shortens a URL with the custom code `summer-sale`
  Then the link's short code is `summer-sale`
  And following it redirects to the long URL
- **R2.E2 Code already taken by another user is rejected**
  Given Bob has a link with the code `summer-sale`
  When Alice shortens a URL with the custom code `summer-sale`
  Then the shortening is rejected because the code is taken
  And `summer-sale` still redirects to Bob's long URL
- **R2.E3 Code already taken by the same user is rejected**
  Given Alice has a link with the code `summer-sale`
  When Alice shortens another URL with the custom code `summer-sale`
  Then the shortening is rejected because the code is taken
- **R2.E4 Code of an expired link stays taken** ⚠ Assumption A3
  Given Bob's link `summer-sale` expired on 2026-12-31 and it is now 2027-01-05
  When Alice shortens a URL with the custom code `summer-sale`
  Then the shortening is rejected because the code is taken
- **R2.E5 Malformed custom code is rejected** ⚠ Assumption A4
  When Alice shortens a URL with the custom code `summer sale!`
  Then the shortening is rejected as an invalid code

### C2. User limits how long a link works

**R3. A link with an expiry date redirects through the end of that date, and not after** ⚠ Assumption A5
- **R3.E1 Link redirects before its expiry date**
  Given Alice's link expires on 2026-12-31 and it is now 2026-12-30 10:00
  When a visitor follows the link
  Then the visitor is redirected to the long URL
- **R3.E2 Link still redirects on the last minute of its expiry date**
  Given Alice's link expires on 2026-12-31 and it is now 2026-12-31 23:59
  When a visitor follows the link
  Then the visitor is redirected
- **R3.E3 Link stops redirecting after its expiry date**
  Given Alice's link expires on 2026-12-31 and it is now 2027-01-01 00:00
  When a visitor follows the link
  Then the visitor is not redirected, because the link has expired ⚠ Assumption A6
- **R3.E4 Link without expiry date keeps redirecting**
  Given Alice shortened a URL without an expiry date on 2026-12-01
  When a visitor follows the link on 2036-12-01
  Then the visitor is redirected

**R4. The expiry date cannot be in the past** ⚠ Assumption A7
- **R4.E1 Expiry date in the past is rejected**
  Given it is now 2026-12-01
  When Alice shortens a URL that expires on 2026-11-30
  Then the shortening is rejected because the expiry date is in the past

### C3. User sees how often their links are followed

**R5. Each redirect counts as one click**
- **R5.E1 New link has no clicks**
  When Alice shortens a URL
  Then Alice sees 0 clicks for the link
- **R5.E2 Every redirect is a click**
  Given Alice has a link
  When visitors follow it 3 times
  Then Alice sees 3 clicks for the link
- **R5.E3 Follows of an expired link are not clicks**
  Given Alice's link expires on 2026-12-31, and it was followed twice on 2026-12-30
  When a visitor tries to follow it on 2027-01-02
  Then Alice sees 2 clicks for the link
- **R5.E4 Clicks are counted per link**
  Given Alice has links *promo* and *docs*
  When *promo* is followed twice and *docs* once
  Then Alice sees 2 clicks for *promo* and 1 click for *docs*

**R6. Only the owner can see a link's click count**
- **R6.E1 Another user cannot see the click count**
  Given Alice has a link that was followed once
  When Bob asks for the link's click count
  Then Bob is refused because he is not the owner

## Out of scope
- Editing or deleting links, changing an expiry date after creation (⚠ Q8)
- Click analytics beyond a count (referrers, geography, time series)
- Sign-up / sign-in itself: tests assume users exist; how they authenticate is a driver concern
- Rate limiting, abuse / malicious-URL detection
- The format and length of generated codes (only that they are unique and redirect)

## Candidate DSL vocabulary

Links are referred to in tests by a **link alias** (`promo`, `docs`) chosen by the test, because generated short codes are not known in advance. Users are aliases too (`alice`, `bob`) and are registered on first use.

### `links` (user / link owner)
| Call | Kind | Parameters (default) | Meaning | Used in |
|---|---|---|---|---|
| `shorten(owner, link, url?=a default long URL, code?=generated, expires?=none)` | action | owner alias, link alias, custom code, expiry date | Owner creates a link; fails the test if rejected | R1–R6 |
| `attemptShorten(owner, link?, url?, code?, expires?)` | action | same | Like `shorten`, but a rejection is recorded, not a failure | R1.E2, R2.E2–E5, R4.E1 |
| `confirmShortenRejected(owner, reason)` | check | reason ∈ {invalidUrl, codeTaken, invalidCode, expiryInPast} | Last attempt was rejected for that reason | R1.E2, R2.E2–E5, R4.E1 |
| `confirmShortCode(link, code)` | check | | Link's short code is the custom code | R2.E1 |
| `confirmClickCount(owner, link, count)` | check | | Owner sees exactly N clicks | R5 |
| `attemptViewClicks(user, link)` | action | | A user asks for a link's click count | R6.E1 |
| `confirmClickCountRefused(user, link, reason?=notOwner)` | check | | That request was refused | R6.E1 |

### `visitor` (anyone following links)
| Call | Kind | Parameters (default) | Meaning | Used in |
|---|---|---|---|---|
| `follow(link, times?=1)` | action | | Visitor follows the link; fails the test unless redirected | R5 |
| `attemptFollow(link)` | action | | Follow, recording the outcome | R1, R2, R3, R5.E3 |
| `attemptFollowCode(code)` | action | raw short code no link alias refers to | Follow a code directly | R1.E3 |
| `confirmRedirectedTo(url)` | check | | Last follow redirected to the long URL | R1, R2, R3 |
| `confirmRedirected()` | check | | Last follow redirected (URL irrelevant) | R3 |
| `confirmNotRedirected(reason)` | check | reason ∈ {expired, notFound} | Last follow did not redirect | R1.E3, R3.E3 |

### Test-environment
| Call | Purpose | Used in |
|---|---|---|
| `clock.setNow(datetime)` | Control "now" for expiry | R2.E4, R3, R4, R5.E3 |

## Open questions and assumptions
| ID | Question | Assumption used meanwhile | Affects |
|---|---|---|---|
| Q1 | Which channels: web UI, REST API, both? | Irrelevant to the tests; decides which protocol drivers to build first | drivers |
| A2 | Which URLs are acceptable (only `http`/`https`? max length? our own domain?) | Only absolute `http`/`https` URLs; anything else is an invalid URL | R1.E2 |
| A3 | Is the custom code of an expired link released for reuse? | No, codes are never reused (avoids old shared links pointing somewhere new) | R2.E4 |
| A4 | What is a valid custom code (characters, length, case sensitivity)? | Letters, digits and `-`, 3–40 characters; case-sensitive | R2.E5 |
| A5 | Is the expiry a date or a timestamp, and in which time zone? | A date; the link works through 23:59:59 UTC of that date | R3 |
| A6 | What does a visitor see for an expired link: "expired" or the same as "not found"? | A distinct "expired" outcome | R3.E3 |
| A7 | May the expiry date be today or in the past at creation? | Today is allowed; earlier dates are rejected | R4.E1 |
| Q8 | Can an owner change or remove the expiry, or delete a link? | Not in this story | out of scope |
| Q9 | Must a user be signed in to shorten? Does shortening the same URL twice give the same link? Do the owner's own follows count as clicks? | Signed in (needed for ownership); each shortening creates a new link; every redirect counts, including the owner's | all |
