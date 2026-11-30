---
name: implement-scenario
description: Step 3 of acceptance test-driven development (ATDD). Picks one failing acceptance scenario (named by the user, or the next sensible one) and makes it pass outside-in. It implements just the protocol-driver operations that scenario needs for a real channel, then drives the production code test-first, adding unit and integration tests at lower levels where they pay off, until the acceptance test is green and nothing else broke. Use it whenever the user wants to implement a scenario, example, acceptance test or user story ("make R2.E1 pass", "implement the next scenario", "turn the acceptance tests green", "build the feature behind these specs"), work outside-in or double-loop TDD, or write a real driver for an acceptance DSL. Use it even if they just say "implement it" after acceptance tests exist.
---

# Implement a scenario (ATDD step 3)

The acceptance tests from `create-dsl` say **what** the system must do. They fail because the protocol driver is pending and the system doesn't exist yet. This skill takes **one** scenario from red to green by working outside-in, a technique also called double-loop TDD:

```
outer loop  ┌─ acceptance test (one scenario) ── red ──────────────────────────► green
            │        │
            │        ▼  driver operation needs real system behavior
inner loop  │   ┌─ unit / integration test ─ red → green → refactor ─┐  (repeat)
            │   └────────────────────────────────────────────────────┘
```

One scenario at a time keeps each step small, keeps the codebase always shippable, and makes the acceptance test the definition of done. Don't implement scenarios nobody picked, even if the code is "right there". Leave them red, and the next run of this skill picks them up.


## Ground rules

- **The specification is fixed.** Don't edit the acceptance test, and don't weaken a DSL check to make it pass. If the scenario looks wrong or contradicts another one, stop and tell the user. That's a requirements conversation, not a coding decision. Adding DSL calls or defaults that keep the language channel-neutral is fine.
- **Red for the right reason first.** Before writing code, run the chosen test and see it fail the way you expect. A test that's already green, or that fails for an unrelated reason, means your mental model is off.
- **Production code is driven by a failing test.** Every piece of behavior you add exists because a test, acceptance or lower level, needed it. That's how the suite stays a complete description of the system.
- **Nothing else breaks.** Previously green acceptance tests stay green. Scenarios not yet implemented stay red **for an understandable reason**. That's either the driver's not-implemented error, or, when they share operations with this scenario, their own domain check failing ("expected the expense to be rejected, but it was accepted"). Don't add logic to the driver or stub behavior to keep them "pending". A test failing on its own Then is an honest red. A raw crash from the system (`KeyError`, a stack trace from deep inside) is a weak reason, so prefer the domain-level failure if the code naturally gives one. Never implement the other scenario just to make its failure prettier.

## Workflow

### 1. Pick the scenario

- If the user named one (`R2.E1`, "the duplicate-code one"), use it.
- Otherwise list the acceptance tests and their status, and pick the next one in this order:
  1. a **walking skeleton** first, if nothing is green yet: the simplest happy path that forces the whole path to exist end to end (entry point, domain, persistence if any),
  2. scenarios whose capability is already partly green, before opening a new capability,
  3. within a rule, happy path before boundaries, and boundaries before rejections,
  4. scenarios that rest on open questions or unconfirmed assumptions, last. Flag them, because the answer may change them.
- Tell the user which scenario you picked and why, in one line, then continue. They can redirect you.

### 2. Read the context

- The scenario's test, the DSL calls it uses, and the example in the analysis (`docs/acceptance/*.md`), including its rule and any assumptions marked on it.
- The project's existing structure and conventions: language, frameworks, how unit tests are organized, existing domain code. Fit in with what's there.
- **Greenfield?** The walking skeleton also sets up the production code structure. Choose the simplest structure that fits the channels in the analysis, using the language's mainstream tools. Make no big framework decisions the scenario doesn't need. State what you chose. Ask only if a choice is expensive to reverse and the analysis doesn't settle it (e.g. "web app or CLI?").

### 3. Choose or extend the protocol driver

The acceptance test reaches the system only through a driver. You need a **real driver** for at least one channel.

- If one exists, extend it with just the operations this scenario calls.
- If none exists, create one. Default to the **cheapest channel that still exercises real behavior**: usually an in-process driver calling the application's service or API layer directly, or the HTTP API if the system is already a service. A UI driver is slower and more brittle, so add it when the user wants UI-level coverage. See `references/drivers.md` for patterns.
- Operations the scenario doesn't need stay not-implemented in the real driver, with the same error as the pending driver. Subclass the pending driver. If it blocks that (`final`/`sealed`, non-virtual methods, signatures narrower than the interface), fix that minimally. It's test infrastructure, not specification. That way unimplemented scenarios fail for the right reason under every driver.
- Register the driver in the factory (`ACCEPTANCE_DRIVER=inprocess`, `=api`, ...), and make it what the normal acceptance command runs: the factory default or the script's env. Otherwise the green test only exists for whoever knows the magic variable. `pending` stays available.
- Test-environment needs (a controllable clock, fake notifications, stubs for external services) are seams the production code must offer: an injectable clock, a port for the notifier. Build the seam in production code (driven by the tests). The driver wires the fake into it, in process, or through a test-only configuration of a deployed system.

The driver translates and does nothing more. It maps DSL-level operations onto the system's interface and returns plain results. Business logic in a driver is logic the system doesn't have.

### 4. Inner loop: drive the implementation

Run the acceptance test. It now fails *inside the system* (missing endpoint, missing class, wrong result). Then work inward:

1. Find the next piece of behavior the failure points at.
2. Decide which **level** should specify it (see below), write that test, and see it fail.
3. Write the simplest production code that makes it pass.
4. Refactor production and test code while everything is green.
5. Re-run the acceptance test. Repeat until it's green.

#### Choosing the test level

The acceptance test covers *this example* end to end. Push everything else down to the cheapest level that can specify it:

| Add a… | when… | e.g. |
|---|---|---|
| **unit test** | domain logic has more cases than the scenario shows: branches, boundaries, rounding, state transitions | split 10.00 three ways, 0 participants, 1 participant, negative amount |
| **integration test** | code crosses into technology: database, HTTP handler, message broker, file system, third-party SDK | the repository persists and reloads a reservation, or the handler maps a domain rejection to a 409 |
| **contract test** | the system talks to an external service you don't own | the payment client against the provider's sandbox or a recorded contract |
| **no new test** | the code is pure wiring that the acceptance test already exercises, with nothing to vary | composing the service in `main` |

Rule of thumb: the acceptance suite proves the *examples*, and the lower levels prove the *rules* exhaustively and fast. If you're tempted to add a fifth acceptance test for another rounding case, write a unit test instead. If an inner-level failure is hard to understand from the acceptance test alone, that's a sign a lower-level test is missing.

Put lower-level tests where the project keeps them, with its existing unit-test framework, and keep them fast. They're the tests developers run on every change.

### 5. Verify

- Remove the scenario's ID from `acceptance/wip.txt` once its test passes, together with any other scenario that went green as a side effect. Leave the rest listed.
- The chosen acceptance test passes with the real driver.
- The whole acceptance suite, **run with the project's normal acceptance command** (not only with a hand-set env var): earlier green tests still pass, and each remaining red test fails for an understandable reason as above. Some scenarios may pass as a side effect because they need nothing more. That's fine: report them.
- All unit and integration tests pass, and the build, type-check and linters are clean where the project has them.
- Quick review of the diff: no code without a test that needed it, no test-only branches in production code (seams are fine, `if (testMode)` is not), and no business logic in the driver.

### 6. Report

Tell the user, briefly:
- the scenario implemented and why it was picked (if you chose it),
- production code added or changed, by layer or module,
- the driver operations implemented, and which channel,
- the tests added below the acceptance level, and what each one specifies,
- the suite status: acceptance (green, and red grouped by reason: not implemented vs. behavior missing), unit and integration,
- decisions and assumptions worth a look, and any requirement issue you hit,
- the suggested next scenario.

The scenario is done only when the plugin's gate passes: `bash <plugin>/scripts/gate.sh "<scenario IDs and title>"` from the project root, where `<plugin>` is two levels above this skill's base directory. Every check in `.atdd/checks` must pass, including the acceptance suite in WIP-skip mode, where everything not listed must be green. Then the `atdd:reviewer` agent must approve the exact code state. When the gate asks for a review, spawn the reviewer with the scenario IDs and title and the review key. Act on its findings, don't touch files between its approval and the next gate run, and run the gate again until it exits 0. (When `atdd:orchestrate` delegated the scenario to you, it runs the gate; stop at a green, verified scenario and report.)

Don't commit unless the user asks or the project's workflow clearly expects it. When committing, one commit per scenario (`R2.E1: queue second reservation behind first`) keeps history aligned with the specification.
