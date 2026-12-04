---
name: create-dsl
description: Step 2 of acceptance test-driven development (ATDD). From a requirements analysis (the output of `analyze-requirements`, or any acceptance criteria or Given/When/Then examples), it builds an acceptance-test DSL in the project's own language, with domain-level calls such as `shop.login("alice")`, `catalog.search("dune")` and `cart.confirmTotal(12.50)`. It follows Dave Farley's four-layer model (test cases → DSL → protocol drivers → system under test) and writes the executable acceptance tests in that DSL, so each test is a few readable lines. Use it whenever the user wants acceptance tests, an acceptance-test or testing DSL, executable specifications, a driver layer for end-to-end tests, or to turn acceptance criteria or user-story examples into code, in any language (TypeScript, Python, Java, Kotlin, C#, Go, Common Lisp and others).
---

# Create the acceptance-test DSL (ATDD step 2)

The goal: every acceptance test reads like the example it came from.

```
test "AC2.E1 second member is queued behind the first":
    catalog.addTitle("Dune")
    catalog.lendCopy("Dune")
    member.reserve("alice", "Dune")
    member.reserve("carol", "Dune")
    member.confirmQueuePosition("carol", "Dune", 2)
```

No HTTP, no selectors, no SQL, no JSON, no sleeps, no assertions on raw data. All of that lives in layers below.

The shared rules are in `<plugin>/CONTRACT.md` (the plugin root is two levels above this skill's base directory): §3 IDs and matching, §4 work in progress, §9 acceptance-test rules. Follow them; this file does not repeat them.

## The four layers (Dave Farley)

```
┌──────────────────────┐  What the system should do, in domain language.
│ 1. Test cases        │  One test per example. Only DSL calls.
├──────────────────────┤
│ 2. DSL               │  Turns intent into operations: fills in defaults,
│                      │  maps aliases to unique real values, runs checks.
│                      │  Reaches the system ONLY through drivers.
├──────────────────────┤
│ 3. Protocol drivers  │  Knows how to talk to the system through ONE
│                      │  channel (UI, REST, CLI, in-process, ...).
├──────────────────────┤
│ 4. System under test │
└──────────────────────┘
```

Each layer can change without touching the one above. A UI redesign changes a driver. Adding a mobile channel adds a driver. A new rule adds a test and maybe a DSL call. If the tests would have to change because of *how* the system is built, a lower layer is leaking upward. That is the main failure mode to watch for.

**This step builds layers 1 and 2, plus the driver interface for layer 3** with a placeholder implementation. Real drivers come in step 3 (`implement-scenario`), one scenario at a time. So when you're done, the tests compile and run, and fail with a clear "not implemented" error from the driver. That is the correct red state for ATDD: the specification exists and the system doesn't satisfy it yet.


## Workflow

### 1. Find the analysis

Look for the analysis the user points to, or `docs/acceptance/*.md` (or `analysis_dir`). Use its criteria and examples (the tests), its glossary (the names), and its candidate DSL vocabulary (the starting point for the DSL surface).

**Check its `Status:` header** (CONTRACT §2). If it is `draft`, refuse to build tests and ask for approval. Build from a draft only if the user explicitly says to proceed. Then set `Status: auto-approved <date> (unreviewed)` and say so in the report. **An example that asserts the result of an `[open]` assumption is not implemented as a test until the assumption is confirmed or the example is rewritten.** Don't write it; list it in the report, and orchestrate asks the user at that point (a stop point, CONTRACT §10), not at capability close. Examples that merely touch an assumption without asserting its outcome are fine.

If there is no analysis but the user gave acceptance criteria, pull out concrete examples and the step vocabulary yourself and **write the analysis file first** (`docs/acceptance/<feature>.md`, CONTRACT §2 format) with `Status: draft`. Get approval before generating any test; `Status: auto-approved <date> (unreviewed)` is allowed only if the user said to proceed without review. Never generate tests from criteria that exist only in chat. If the requirements are too vague to produce concrete examples, say so and suggest running `analyze-requirements` first. A DSL built on vague requirements locks in the vagueness.

### 2. Detect the language and test setup

| Marker | Language | Reference |
|---|---|---|
| `package.json`, `tsconfig.json` | TypeScript / JavaScript | `references/typescript.md` |
| `pyproject.toml`, `setup.cfg`, `requirements*.txt` | Python | `references/python.md` |
| `pom.xml`, `build.gradle` | Java | `references/java.md` |
| `build.gradle.kts`, `*.kt` | Kotlin | `references/kotlin.md` |
| `*.csproj`, `*.sln` | C# | `references/csharp.md` |
| `go.mod` | Go | `references/go.md` |
| `*.asd`, `qlfile` | Common Lisp | `references/common-lisp.md` |

Read **only** the matching reference file. It has the idiomatic layout, test runner, fixture pattern and a complete small example. Use the test framework the project already has. If there isn't one, use the reference's default and add it the way the project manages dependencies. If the project has no code yet and the user didn't name a language, ask. For a language not listed, apply the principles here using that language's idioms.

### 3. Check for an existing DSL

Search for an existing acceptance DSL (`acceptance/`, `dsl/`, `drivers/`). If one exists, **extend it**: reuse its objects, naming, alias mechanism and fixture, and add only the calls the new examples need. Two DSLs in one codebase split the domain language in two.

### 4. Design the DSL surface

Start from the candidate vocabulary and refine it.

- **Objects**: one DSL object per actor or area (`member`, `catalog`, `admin`), all reachable from one per-test entry point (a fixture or a constructed `dsl` object). Keep the object count small. Tests should not need to import many things.
- **Names**: domain verbs from the glossary, converted to the language's conventions (`reserveBook` / `reserve_book`). Actions are verbs. Checks start with `confirm` (or the house style, if the project has one).
- **Parameters**: only domain values (aliases, titles, amounts, dates, enums from the glossary). **Everything a test doesn't care about is optional with a sensible default**, using the language's natural mechanism (options object, keyword arguments, default arguments, builder). This is what keeps each test down to the lines that matter for its rule.
- **Checks live in the DSL.** Tests contain no `assert`/`expect` of their own. A check gets observations from the driver and compares them with the expected domain values, failing with a domain-level message ("expected carol to be 2nd in the queue for Dune, but was 1st").
- **Strict actions, explicit attempts.** If the system rejects an action, the DSL fails the test right there with a domain message. A given that failed silently would make every later check meaningless. When the rejection *is* the point of the example, offer an explicit `attempt…` form (`attemptLogin`, `attemptReserve`). It records the outcome for a following check such as `confirmLoginRejected("alice", reason="badCredentials")`. Add an attempt form only where an example needs one. Use it only in tests whose Then checks a rejection. Happy-path tests use the strict form, including in the When step, so an unexpected rejection fails there with a clear message instead of further down.
- **DSL state is per test.** The DSL may remember things within a test: the password `alice` registered with, so `login("alice")` needs no password, or the last search results, for the next check. It never carries state between tests.
- **Return values**: actions usually return nothing. If a later step needs a reference, the test uses the alias it already chose.

#### Aliasing (functional isolation)

Tests talk about `"alice"` and `"Dune"`. The DSL maps each **alias** to a unique real value for this test run (`alice-k3f9`, `Dune-k3f9`) the first time it's used, and reuses it after that. As a result:

- tests never collide on shared state, so they can run in parallel against one long-lived deployed system with no cleanup between them;
- tests stay readable, because the uniqueness tricks stay hidden;
- checks translate back: the driver reports `alice-k3f9`, and the DSL compares it with the alias.

Implement this once, as a small alias registry created per test (in the fixture), and use it in every DSL call. Each reference file shows the pattern.

### 5. Define the protocol driver interface

- One driver interface for the system, or one per area if the system is large. Its methods are **system operations with concrete values**: `reserve(memberId, titleId) → ReservationResult`, `queuePosition(memberId, titleId) → number`. They are still channel-neutral (no URLs, selectors, or status codes in the signature), so a UI driver and an API driver can both implement it.
- Drivers return plain data (results, small records). The DSL decides pass or fail.
- Provide a single **`PendingDriver`** whose methods all throw a clear `NotImplemented("<operation>")`. The fixture picks the driver through one factory, e.g. from an env var such as `ACCEPTANCE_DRIVER`, so later steps can plug in real drivers without touching the DSL or tests. Make the pending driver extensible (not `final`/`sealed`, methods overridable): real drivers subclass it and override operations as scenarios get implemented.
- Test-environment interfaces (clock control, fakes of external systems) exist only for third-party edges and test-controlled time, never for the system's own components. They sit next to the driver, also pending for now.
- The factory supports an in-process target and a deployed one (`ACCEPTANCE_TARGET_URL`); clocks are per test (CONTRACT §9).

### 6. Write the acceptance tests

- **One test per example** in the analysis, never an umbrella test for several examples. The name is the example ID plus its title (`AC3.E2 fourth reservation is rejected`; CONTRACT §3). Group the tests by capability, one file per capability or per feature.
- **Channel coverage:** when the system has several channels, keep a matrix in the analysis of which examples run on which channel. An example that cannot run on a channel is exempted in `acceptance/wip-<channel>.txt` with a `# reason`.
- Body: DSL calls only, typically 3 to 8 lines that mirror Given / When / Then. Blank lines between the three parts help.
- No loops, conditionals, try/catch, literals for ids, or sleeps in tests. If a test seems to need them, the DSL is missing a call.
- A given like "Bob owes Alice 30.00" may deserve its own DSL call (e.g. `addDebt`) when several tests share it. Build it from the existing actions, and make sure it relies only on rules the analysis states. If building it needs an unconfirmed assumption (say, that a payer may be left out of the split), choose a combination of actions that avoids the assumption. If none exists, record the assumption in the DSL's doc comment and in your report.

### 7. Wire it up and run it

- **Work-in-progress list:** add every new test's example ID to `acceptance/wip.txt` (CONTRACT §4); the fixture snippets per framework are in the `setup` skill's `references/checks-catalog.md`.

- Keep acceptance tests apart from unit tests (their own directory, plus their own command or tag such as `npm run test:acceptance`, a `pytest` marker, or a Gradle task). They will run against a deployed system later and must not slow down the unit-test loop.
- Run them. Expect **every test to fail with the PendingDriver's not-implemented error**. Failures caused by compile errors, imports, missing fixtures, or typos are bugs in what you wrote, so fix them. If the runner can't be executed in this environment, at least type-check or compile, and say what you couldn't run.

### 8. Self-review, then report

Before reporting, re-read the tests as a product owner would:
- Could each test be read aloud to a stakeholder unchanged?
- Would any test change if the web UI became a mobile app, or REST became gRPC? If yes, move that detail down a layer.
- Does every test state only what its rule needs? If not, add defaults.
- Is every example from the analysis covered, and does every DSL call have a user?

Then tell the user:
- the files created, grouped by layer,
- the DSL surface as a compact list of objects and calls,
- the tests: how many, and the result of running them (expected: all fail with not-implemented),
- anything from the analysis you couldn't express, plus assumptions you made,
- that the next step is implementing scenarios one by one with a real driver (the `implement-scenario` skill).
