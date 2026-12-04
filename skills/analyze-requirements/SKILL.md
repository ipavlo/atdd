---
name: analyze-requirements
description: Step 1 of acceptance test-driven development (ATDD). Turns raw requirements (user stories, PRDs, tickets, feature descriptions, meeting notes, a chat message) into a structured acceptance analysis covering actors, ubiquitous language, business rules, concrete examples, open questions, and a candidate DSL vocabulary of domain-level actions and checks (like `login`, `search`, `confirmResults`) that the next step turns into executable acceptance tests. Use it whenever the user wants to analyze, clarify or break down requirements or a user story, write acceptance criteria, do example mapping or specification by example, prepare acceptance tests, or start a feature "ATDD-style", "outside-in" or "spec first", even if they never say "ATDD".
---

# Analyze requirements (ATDD step 1)

You are turning loose requirements into an **acceptance analysis**: a short document that a product owner can read and agree with, and that a developer (or the `create-dsl` skill, step 2) can turn almost mechanically into executable acceptance tests.

The format, IDs, status values and assumption rules are in `<plugin>/CONTRACT.md` §1–2 (the plugin root is two levels above this skill's base directory). Follow it; this file only adds how to do the analysis.

Three things make an analysis useful downstream, so put your effort there:

1. **Concrete examples.** "Members can reserve books" is a wish. "Alice reserves *Dune*, which has 0 copies on the shelf → she is 1st in the queue" is a test. Every acceptance criterion needs at least one example with real-looking values.
2. **One consistent domain language.** The words chosen here become method names in the DSL and live in the test suite for years. Pick one term per concept and stick to it.
3. **What, not how.** Requirements describe what the system does for someone, not which button they click. If a step would change when the UI is redesigned or the API is swapped for a CLI, it is describing *how*, and it does not belong here.


## Workflow

### 1. Gather the input and existing language

- Read whatever the user gave you: pasted text, files, issue links, earlier conversation.
- Look around the repo, briefly and only when there is one, for the language already in use:
  - earlier analyses (`docs/acceptance/*.md` or wherever the project keeps them),
  - an existing acceptance DSL (search for `dsl`, `acceptance`, `drivers` directories),
  - domain names in the code (entity and service names).
  Reuse those terms. If the requirements use a different word for an existing concept, note it in the glossary ("*Patron* in the ticket = *Member* in the DSL") instead of inventing a third.

### 2. Find actors, goals and channels

- **Actors**: who interacts with the system (people, roles, other systems, time/schedulers).
- **Goals**: what each actor is trying to achieve. Each goal usually becomes one capability section.
- **Channels**: how actors will reach the system (web UI, REST API, CLI, message queue, mobile). Tests won't mention them, but later steps build one protocol driver per channel, so record them now.

### 3. Map criteria and examples (example mapping)

For each capability, work through **Acceptance criterion → Examples → Questions**:

- An **acceptance criterion** (AC) is one business rule or behavior ("A member may hold at most 3 reservations"). Keep an optional source link (story or ticket) per AC.
- **Examples** illustrate the rule with concrete data. Cover the happy path, then the boundaries (exactly at the limit, one over), then failures and edge cases (empty, duplicate, unauthorized, not found, concurrent). Two to five examples per rule is typical. More usually means the AC is really two.
- Phrase each example as **Given / When / Then** in domain language, with concrete values. Keep it to the facts that matter for this AC and leave out incidental data. The DSL will supply defaults for everything else.
- Give every criterion and example an ID (`AC1`, `AC1.E2`). Tests reference these IDs. Legacy `R1` / `R1.E2` ids in older analyses stay valid.
- One example = one behavior. No umbrella example that stands for a whole capability (such as "works the same on the web").
- If an example cannot be automated, mark it `(not automated: reason)`.

**Separating what from how:**

| Leaks the *how* | States the *what* |
|---|---|
| Alice clicks "Login", types her password and presses Enter | Alice logs in |
| The API returns 409 | The reservation is rejected as a duplicate |
| A row is inserted into `reservations` | Alice holds a reservation for *Dune* |
| The search box shows a spinner, then a list | Searching "dune" finds *Dune* and *Dune Messiah* |

### 4. Questions and assumptions

Don't silently invent business rules. Assumptions are about requirements only. Implementation decisions (transactions, leases, locks, internal states, storage) are design, not requirements: keep them out of the analysis. When something is ambiguous or missing:

- If a few answers would **change the shape** of the analysis (who the actors are, whether a whole capability exists), ask the user before writing, and keep it to a handful of pointed questions with a suggested default for each.
- Otherwise keep going: make a reasonable **assumption** and list it at the end as `- **A2** [open] ... (affects AC1.E1)`; questions are `- **Q1** [open] ...`. An example that relies on an assumption says `(assumes A2)`. The user confirms or rejects them in one pass; update the status.

A good analysis surfaces the questions the stakeholders hadn't thought of yet. Finding them is a big part of what this step is for.

### 5. Derive the candidate DSL vocabulary

Read across all examples and pull out the **steps** they share. Each one becomes a candidate DSL call:

- **Actions**: things an actor does (`registerMember`, `reserveBook`, `cancelReservation`). Givens are usually actions too: "given Alice has reserved Dune" is the action `reserveBook` run during setup. Avoid separate "setup-only" calls unless the setup can't happen through the system's real behavior.
- **Checks**: observable outcomes in domain terms (`confirmQueuePosition`, `confirmReservationRejected`). Prefix checks consistently with `confirm` so tests read uniformly. The DSL step adapts the prefix to the language if needed.

For each call, list its **parameters**, marking which are essential and which are optional with a sensible default. Defaults are what keep tests short: `registerMember("alice")` shouldn't have to spell out an email, an address and a birth date that this test doesn't care about.

Group calls by the **DSL object** they belong to: usually one per actor or area (`library`, `member`, `catalog`, `admin`). Write names in neutral camelCase. Step 2 converts them to the target language's conventions.

Granularity: one call is one meaningful intent of the actor. `placeOrder(items)` is right. `addToCart` + `openCheckout` + `enterCard` + `submit` is usually a UI script in disguise, unless the test really is about those individual steps.

Some details are about the test, not the domain. Examples are clock control ("given it is 2026-03-01") and external systems ("given the payment provider declines"). List them too, marked as *test-environment* calls, because they become stubs and fakes in later steps.

### 6. Write the document

Save to `docs/acceptance/<feature-slug>.md` (or `analysis_dir` from `.atdd/config`, or a path the user names). Use the template below. Start with `Status: draft`. Keep it tight: the reader should be able to review it in a few minutes.

### 7. Report back

Tell the user, briefly:
- where the file is,
- how many criteria and examples it has, and the DSL objects you proposed,
- the open questions and assumptions that most need their answer,
- that the analysis is `draft` and ask for approval. On approval set `Status: approved <date> by <who>`. If the user said to proceed without review, set `Status: auto-approved <date> (unreviewed)` and say so,
- that the next step is building the DSL and tests from it (the `create-dsl` skill).

## Template

```markdown
# <Feature name>
Status: draft
Source: <ticket, doc or conversation>

## Summary
<2–4 sentences: what this feature does and for whom.>

## Actors and channels
| Actor | Goal(s) | Channel(s) |
|---|---|---|

## Glossary
| Term | Meaning | Notes / synonyms to avoid |
|---|---|---|

## Capabilities

### C1. <Capability, phrased as the actor's goal>

**AC1. <Acceptance criterion: one business rule>**  (source: <story/ticket>, optional)
- **AC1.E1 <short example title>**
  Given <context, concrete values>
  When <single action>
  Then <observable outcome>
- **AC1.E2 <title>** (assumes A1)
- **AC1.E3 <title>** (not automated: <reason>)

**AC2. ...**

## Out of scope
- <explicitly excluded behavior, so nobody writes tests for it>

## Candidate DSL vocabulary

### `<dslObject>` (<actor or area>)
| Call | Kind | Parameters (default) | Meaning | Used in |
|---|---|---|---|---|
| `registerMember(name, email?=generated)` | action | ... | ... | AC1.E1, AC2.E3 |
| `confirmQueuePosition(member, book, position)` | check | ... | ... | AC3.E1 |

### Test-environment
| Call | Purpose | Used in |
|---|---|---|

## Open questions and assumptions
- **Q1** [open] <question>
- **A2** [open] <assumption used meanwhile> (affects AC1.E1)
```

A complete worked example lives in `references/example-analysis.md`. Read it when you want to calibrate the level of detail, especially for your first analysis in a session.
