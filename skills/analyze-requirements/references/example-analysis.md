# Book reservations
Status: approved 2026-12-04 by product owner
Source: ticket LIB-142 "Let members reserve books that are checked out"

## Summary
Members can reserve a book whose copies are all on loan. Reservations form a first-come, first-served queue per title. When a copy is returned, the first member in the queue is notified and has 3 days to pick it up before the hold passes to the next member.

## Actors and channels
| Actor | Goal(s) | Channel(s) |
|---|---|---|
| Member | Reserve a book, see their place in the queue, cancel a reservation | Web app, mobile app |
| Librarian | Check books in and out | Staff desk app |
| Clock | Expire uncollected holds | Scheduled job |

## Glossary
| Term | Meaning | Notes / synonyms to avoid |
|---|---|---|
| Title | A book as a catalog entry ("Dune") | Not "book" when the distinction matters |
| Copy | A physical item of a title | |
| Reservation | A member's place in the queue for a title | Ticket says "hold request", don't use |
| Hold | A returned copy set aside for the first member in the queue | Different from a reservation |
| Queue position | 1-based rank of a reservation for a title | |

## Capabilities

### C1. Member reserves a title that is unavailable

**AC1. A title can be reserved only when no copy is on the shelf**
- **AC1.E1 Reserve a fully loaned title**
  Given *Dune* has 1 copy, on loan to Bob
  When Alice reserves *Dune*
  Then Alice is 1st in the queue for *Dune*
- **AC1.E2 Cannot reserve a title with a copy on the shelf**
  Given *Dune* has 2 copies, 1 on loan and 1 on the shelf
  When Alice reserves *Dune*
  Then the reservation is rejected because a copy is available

**AC2. Reservations are queued first come, first served**
- **AC2.E1 Second member is queued behind the first**
  Given *Dune* is fully on loan and Alice has reserved it
  When Carol reserves *Dune*
  Then Carol is 2nd in the queue for *Dune*

**AC3. A member may hold at most 3 reservations**
- **AC3.E1 Third reservation is accepted**
  Given Alice has reservations for 2 titles
  When Alice reserves a 3rd fully loaned title
  Then the reservation is accepted
- **AC3.E2 Fourth reservation is rejected**
  Given Alice has reservations for 3 titles
  When Alice reserves a 4th fully loaned title
  Then the reservation is rejected because the limit of 3 is reached

**AC4. A member cannot reserve the same title twice**
- **AC4.E1 Duplicate reservation**
  Given Alice has reserved *Dune*
  When Alice reserves *Dune* again
  Then the reservation is rejected as a duplicate, and Alice stays 1st in the queue

### C2. First member in the queue gets the returned copy

**AC5. A returned copy becomes a hold for the first member in the queue**
- **AC5.E1 Return triggers a hold**
  Given Alice is 1st and Carol 2nd in the queue for *Dune*
  When Bob returns his copy of *Dune*
  Then Alice has a hold on *Dune* and is notified
  And Carol is 1st in the queue

**AC6. Uncollected holds expire after 3 days and pass on**
- **AC6.E1 Hold expires**
  Given Alice has had a hold on *Dune* since 2026-03-01 and Carol is 1st in the queue
  When it is 2026-03-04 and Alice has not collected it
  Then Alice no longer has a hold, and Carol has a hold on *Dune*
- **AC6.E2 Hold still valid on day 3** (assumes A1)
  Given Alice has had a hold on *Dune* since 2026-03-01 09:00
  When it is 2026-03-03 23:59
  Then Alice still has a hold on *Dune*

### C3. Member cancels a reservation
**AC7. Cancelling moves everyone behind up by one**
- **AC7.E1 Cancel from the middle of the queue**
  Given Alice, Carol and Dave are 1st, 2nd and 3rd for *Dune*
  When Carol cancels her reservation
  Then Dave is 2nd in the queue for *Dune*

## Out of scope
- Reserving a specific copy or branch (single-branch library for now)
- Fees for uncollected holds

## Candidate DSL vocabulary

### `catalog` (librarian / catalog setup)
| Call | Kind | Parameters (default) | Meaning | Used in |
|---|---|---|---|---|
| `addTitle(title, copies?=1)` | action | title, number of copies | Title exists with N copies on the shelf | all |
| `lendCopy(title, member?=new member)` | action | | One copy goes on loan | AC1–AC7 |
| `returnCopy(title)` | action | | A loaned copy comes back | AC5.E1 |

### `member` (a member, by alias: alice, carol, ...)
| Call | Kind | Parameters (default) | Meaning | Used in |
|---|---|---|---|---|
| `registerMember(name)` | action | name is an alias | Member exists and can log in | all |
| `reserve(member, title)` | action | | Member asks to reserve a title | AC1–AC4, R7 |
| `cancelReservation(member, title)` | action | | | AC7.E1 |
| `confirmQueuePosition(member, title, position)` | check | | | AC1.E1, AC2.E1, AC4.E1, AC7.E1 |
| `confirmReservationRejected(member, title, reason)` | check | reason ∈ {copyAvailable, limitReached, duplicate} | | AC1.E2, AC3.E2, AC4.E1 |
| `confirmHold(member, title)` / `confirmNoHold(member, title)` | check | | | AC5, AC6 |
| `confirmNotified(member, about?=holdReady)` | check | | | AC5.E1 |

### Test-environment
| Call | Purpose | Used in |
|---|---|---|
| `clock.setNow(datetime)` | Control "today" for hold expiry | AC6 |
| `notifications` (fake inbox) | Observe notifications without real email/push | AC5.E1 |

## Open questions and assumptions
- **A1** [open] The 3 days are calendar days: the hold is valid through the end of the 3rd day. Open: 72 hours or end of day 3? (affects AC6.E1, AC6.E2)
- **Q2** [open] Does a hold count toward the limit of 3 reservations? Assumed meanwhile: no, only queued reservations count. (affects AC3)
- **Q3** [open] How is the member notified: email, push, both? Not relevant to acceptance; "notified" via any channel. (affects AC5.E1)
