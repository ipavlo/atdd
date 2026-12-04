# ATDD plugin 0.3.0 audit

Plugin version 0.3.0 (paths below are relative to the plugin root). The "case project" is a private project built with the plugin; it is described only generically.
Line numbers are for the files with CR stripped.
Not repeated here (already known): CRLF scripts, progress.sh has no in-progress state and lists all features, single global `acceptance/wip.txt`.

Severity: high = undermines ATDD's guarantees or costs a lot on every scenario; med = real gap or noticeable waste; low = polish.

---

## A. Gate script (scripts/gate.sh)

### G1 (high) The gate re-runs every check just to read a verdict
- Evidence: `scripts/gate.sh:61-95` runs all checks on every call; the review lookup comes after them (`:117-127`). The normal flow is gate (checks) -> reviewer -> gate again (checks again) -> on CHANGES_REQUESTED fix -> gate -> reviewer -> gate. `orchestrate/SKILL.md:100`, `implement-scenario/SKILL.md:102`.
- Case project: one gate run took about 3 minutes, with 12 checks including two full acceptance runs. 79 review records (63 APPROVED, 16 CHANGES_REQUESTED) mean at least 79 extra full runs whose only purpose was to read a file, about 4 hours of wall clock and the tokens for each wait.
- Why it matters: slow feedback is the opposite of what the gate is for. It also tempts the agent to batch scenarios.
- Fix: cache check success per tree hash. After all checks pass, write `.atdd/logs/passed/<tree_hash>`. At start, if that marker exists for the current hash, skip straight to the review step. Optionally add `gate.sh --review-only`. Keep the "checks didn't change the tree" check for when checks actually run.

### G2 (high) The gate never checks that the named scenario actually ran
- Evidence: `gate.sh:20` takes `subject` as free text and uses it only in messages. Acceptance runs with `ACCEPTANCE_SKIP_WIP=1` (`setup/SKILL.md:47`), so a scenario still listed in `wip.txt` is skipped and the gate passes. Removing the ID from WIP is left to the agent (`implement-scenario/SKILL.md:85`), and the reviewer is asked to judge it from the diff (`agents/reviewer.md:25`).
- Why it matters: "done" means the gate passed. Right now the gate can pass for a scenario whose test was skipped, or whose ID in the test name doesn't match the analysis.
- Fix: parse scenario IDs (for example `AC\d+\.E\d+`) from the first argument. Fail if any of them is still in `wip.txt`, or if no test name in the acceptance sources contains it (grep the normalized ID). Better still, have acceptance checks emit JUnit XML and check that the test for each ID *passed* (not skipped).

### G3 (high) The reviewer can't tell what "the change" is
- Evidence: `agents/reviewer.md:18` reviews `git diff HEAD` plus untracked files. The review key is a tree hash with no base (`gate.sh:38-48,133`). Orchestrate commits once per scenario only after the gate passes (`orchestrate/SKILL.md:103`), and with no commits (the default) changes pile up across scenarios.
- Why it matters: with no commits, scenario N's reviewer sees scenarios 1..N mixed together, which costs tokens and blurs responsibility. If the user commits mid-scenario, `git diff HEAD` is empty and the reviewer reviews nothing. After CHANGES_REQUESTED, the fresh reviewer re-reviews everything instead of checking the fix.
- Fix: `git write-tree` already stores tree objects. Record the last APPROVED tree hash in `.atdd/reviews/last-approved`, and have the gate print `base=<hash>`. The reviewer then runs `git diff <base> <key>` (tree-to-tree diff works without commits). Pass the previous CHANGES_REQUESTED record to the next reviewer so it verifies those findings first and doesn't move the goalposts.

### G4 (med) No per-check timeout
- Evidence: `gate.sh:73` runs `bash -c "$cmd"` with no time limit. UI drivers (Playwright, a browser) and servers started by the test command are the usual cause of hangs.
- Fix: add an optional third field `name | timeout | command`, or wrap commands in `timeout ${ATDD_CHECK_TIMEOUT:-900}`. On a timeout, report "hung", not just a failure.

### G5 (med) No fail-fast or parallel mode
- Evidence: `setup/SKILL.md:46` says "every check still runs". The checks run one after another (`gate.sh:65-84`).
- Why it matters: a formatting error still costs the full 3 minutes before the agent sees it. Independent checks (back-end lint vs. front-end types) could run in parallel.
- Fix: `ATDD_FAIL_FAST=1` for the inner loop (stop after the first failure). Optionally allow `&`-groups or a `parallel` marker. The final closing run can stay complete.

### G6 (med) No escape hatch for disputed reviews or non-scenario changes
- Evidence: a CHANGES_REQUESTED record blocks that exact tree for good (`gate.sh:123-126`). The only way out is to change code. Nothing documents what to do when the author or user disagrees with a finding, or when the change isn't a scenario (docs, a handoff file, tooling commits; the case project has several such commits).
- Fix: document a user-only override, for example the user writes `.atdd/reviews/<key>` as `APPROVED-BY-USER <reason>`, and the gate prints a warning. Also document that non-scenario changes are closed with `gate.sh "chore: ..."`, with the reviewer told to check only for regressions.

### G7 (low) Check names aren't trimmed
- Evidence: `gate.sh:69` `name="${line%% | *}"` keeps the alignment padding, so you get log files like `format-go___.log` and `vet_________.log`, and padded names in the summary.
- Fix: trim with `name="${name%"${name##*[![:space:]]}"}"`, and trim `cmd` the same way.

### G8 (low) Checks run before the git precondition is checked
- Evidence: `gate.sh:112-115` reports "needs a git repository" only after every check has run.
- Fix: move the git test to just after the `.atdd/checks` test.

### G9 (low) The trust gap could be narrowed
- Evidence: README:44 admits the main agent could write the review file itself.
- Fix (cheap): the gate writes `.atdd/reviews/<key>.request` with a random nonce and shows the nonce only in the spawn instruction. The reviewer must echo it on line 2. This doesn't prove who wrote the file, but it stops accidental self-approval and stale copy-pastes.

---

## B. ATDD practice deviations

### P1 (high) No production-like deployed system, ever
- Evidence: `implement-scenario/SKILL.md:51` makes in-process or HTTP the default "cheapest channel". `references/drivers.md:56-57` says the in-process driver builds a fresh app per test with `InMemoryStore`. `create-dsl/SKILL.md:109` says tests "will run against a deployed system later", but no skill or check ever does that. Setup explicitly skips deploy steps (`setup/SKILL.md:38`).
- Case project: the test harness starts the system in-process with a fresh database per test. There is no `ACCEPTANCE_BASE_URL` path: the API driver always points at the harness's own URL. The suite can't run against a deployed release candidate.
- Why it matters: in Farley's model, acceptance tests are the deployment pipeline's acceptance stage and run against a release candidate deployed the way production is. Without that, deployment, configuration, migrations and real wiring are never covered by acceptance tests.
- Fix: add a "deployed" step, either a skill or a section in setup and orchestrate. It needs a driver target selected by `ACCEPTANCE_BASE_URL` with no in-process harness, a script that deploys or starts the built artifact (container or binary) with production config and stubbed third parties, and a CI acceptance stage. Name the in-process driver as a fast commit-stage variant, not as the acceptance stage.

### P2 (high) Back-door probes into storage are allowed in the DSL
- Evidence: nothing in `create-dsl/SKILL.md` or `agents/reviewer.md:26` forbids the DSL or test environment from reading the SUT's database. The reviewer checks only "the DSL holds no channel details".
- Case project: the test-environment interface exposes several operations that read or mutate the database directly (stored-record reads, job counters, expiring time-limited claims). Checks in several DSL files use them.
- Why it matters: these checks assert implementation state, not observable behaviour. They tie the specs to the schema and can't run against a deployed system (see P1). Expiring time-limited claims straight in the DB is time travel that skips the system's own clock seam.
- Fix: add a rule to create-dsl, implement-scenario and the reviewer. Checks observe only what an actor or external system could see through a channel. Test-environment calls may control only the edges: clock, third-party stubs, fault injection at a declared port. If a rule truly needs a storage-level probe, mark it as a test-environment capability with an ADR-style note, and make it fail loudly on a deployed target.

### P3 (med) Stub only external systems: the in-process pattern stubs the app's own storage
- Evidence: `references/drivers.md:42` `createApp({ clock, store: new InMemoryStore() })`. The seam table (`drivers.md:93-97`) is right for clock, notifier and third parties, but the example also swaps out the system's own persistence.
- Fix: in the in-process example, use the real store (a containerized or local DB) and stub only the clock and third parties. Say plainly that only third-party systems at the edge are faked. The case project already does this correctly with a real database, which shows it's feasible.

### P4 (med) No guidance on temporal isolation or shared clocks
- Evidence: `references/drivers.md:95` suggests "a test-only clock endpoint enabled by config" for a deployed system. `create-dsl/SKILL.md:84` claims aliasing lets tests "run in parallel against one long-lived deployed system". A global clock moved by one test changes time for every concurrent test.
- Fix: add a time section. Prefer relative time ("hold placed 3 days ago") built through the data rather than moving "now". If the clock must move, scope it per tenant or per alias, or put time-travel tests in a serial group. Never use a global clock endpoint in parallel runs. Also mention that the default clock is real time, so a test that doesn't care about time isn't pinned to it (the case project's harness does this).

### P5 (med) Alias suffixes are short and there's no guidance for constrained values
- Evidence: 5 base-36 characters in TS (`create-dsl/references/typescript.md:39`) and 5 hex characters in Go, Java, Kotlin and C# (about 1M values). On a long-lived shared environment that accumulates thousands of runs, birthday collisions become realistic. There's no advice for values with format limits (emails, max lengths, numeric IDs, case-insensitive uniqueness).
- Fix: use at least 8 characters, or a run ID plus a per-test counter. Add a paragraph on aliasing constrained fields (`alice+k3f9x@example.test`, truncating the alias rather than the suffix).

### P6 (high) Assumptions pile up without product-owner confirmation; the spec becomes developer-owned
- Evidence: the analysis checkpoint happens once (`orchestrate/SKILL.md:88`), and running on is allowed ("continue on the marked assumptions"). Later steps add assumptions ("record the assumption in the DSL's doc comment", `create-dsl/SKILL.md:103`; implement-scenario asks only for expensive choices), but nothing brings them back to the user.
- Case project: one analysis header says "confirmed ..., 2 assumptions", but the file has 53 `⚠ Assumption` markers (another analysis: header 6, actual 17). Many are implementation decisions written as rules (transactions, time-limited claims, internal states). A grep finds 42 lines with transaction/database/serialization terms.
- Why it matters: ATDD's value is a shared, agreed specification (three amigos, PO involvement). An analysis an agent changes silently is no longer the contract, and the "confirmed" header is now untrue.
- Fix: (a) the analysis keeps an assumptions ledger with a status (`proposed` / `confirmed by <who> <date>`). (b) progress.sh prints the unconfirmed count per capability. (c) orchestrate holds a short "assumptions review" checkpoint at the end of each capability. (d) the reviewer flags any new `⚠ Assumption` added in the change as needing confirmation (non-blocking, but listed in the report). (e) apply the "what, not how" table (`analyze-requirements/SKILL.md:43-50`) to assumptions too.

### P7 (high) progress.sh reports "done" for anything not in WIP, including examples with no test
- Evidence: `scripts/progress.sh:26-30` counts an example as `[x]` when its ID isn't in `wip.txt`. It never checks that an acceptance test with that ID exists or that it passes.
- Why it matters: an example added to the analysis after create-dsl, or missed by create-dsl, shows as done. That's the reverse of living documentation.
- Fix: three states. `[x]` = a test with the ID exists and isn't WIP (ideally passed in the last JUnit report). `[ ]` = in WIP. `[?]` = no test found (grep normalized IDs in the acceptance sources). Also report WIP IDs that match no example (stale entries).

### P8 (med) WIP tests are skipped instead of required to stay red
- Evidence: the WIP skip (`setup/SKILL.md:72-78`, `references/checks-catalog.md:87-170`) skips WIP tests completely in gate mode. "Scenarios not implemented yet stay red for an understandable reason" (`implement-scenario/SKILL.md:26`) is verified only by hand.
- Why it matters: a WIP scenario that passes by accident stays hidden in WIP, and progress under-reports. A WIP scenario that now crashes for the wrong reason (panic, compile error in a helper) isn't noticed until someone picks it.
- Fix: replace skip with "expected failure, strict" (pytest `xfail(strict=True)`, Vitest `test.fails`, or an equivalent wrapper). In gate mode WIP tests run and must fail. A WIP test that passes fails the gate with "remove AC2.E1 from wip.txt". Optionally require the failure to be `NotImplemented` or a DSL check failure, not a raw crash.

### P9 (med) No sanctioned way to change a spec when requirements change
- Evidence: "The specification is fixed. Don't edit the acceptance test" (`implement-scenario/SKILL.md:23`). The reviewer blocks edited spec files (`agents/reviewer.md:25`). There is no workflow for changed requirements, only "stop and tell the user".
- Fix: add a change path. The user confirms the change in the analysis, which gives the example a new revision or ID. The spec edit then goes in its own gate subject (`spec: AC3.E2 limit raised to 5`), and the reviewer verifies the spec matches the changed analysis instead of blocking it.

### P10 (med) No outer-loop refactoring of the DSL and drivers
- Evidence: refactoring appears only in the inner loop (`implement-scenario/SKILL.md:65`). Nothing tells the agent to refactor the DSL or drivers as they grow, or to split the driver interface per area once it gets large (create-dsl mentions it once, `:92`).
- Case project: one DSL file is 1,057 lines, three driver files are 900, 872 and 367 lines, and one driver interface is 453 lines. A fixture constructor takes 12 positional function arguments.
- Fix: add a "refactor the test infrastructure" step after green, with thresholds that trigger a split (for example a DSL object over about 300 lines or a driver interface over about 25 operations). Give the reviewer a maintainability check for the test layers too.

### P11 (low) Nothing limits checks per scenario
- Evidence: create-dsl allows 3-8 lines but gives no rule against piling checks into the Then. In the case project one example confirms 6 different outcomes.
- Fix: in analyze-requirements, "one example = one behaviour. If the Then has more than about 2 independent outcomes, consider splitting the rule". The reviewer flags it as non-blocking.

### P12 (low) Technical values leak into specs
- Case project: one spec uses a literal system-generated record ID, and another uses a status check with a DB enum spelling. create-dsl forbids "literals for ids" (`:101`), but neither the self-review nor the reviewer catches these.
- Fix: in the reviewer's "Layering" check, add "no system identifiers or storage enum spellings in specs; use domain names or aliases". In the create-dsl self-review, grep specs for snake_case or ID-like literals.

### P13 (med) Multi-channel runs double the gate cost and there's no stage policy
- Evidence: the plugin says "add a variant per channel" (`references/drivers.md:114`) but doesn't say which channel the gate runs and which CI runs. The case project's gate runs the full acceptance suite twice, API and then web after a front-end build, and had to invent a per-channel WIP file.
- Fix: guidance that the gate (commit stage) runs the fastest real channel, while other channels run in a later stage (CI, nightly, or a separate `gate.sh --stage=channels` before a capability closes). A per-driver WIP is a natural part of that.

### P14 (med) No policy for flaky tests
- Evidence: setup says checks should be "deterministic" (`setup/SKILL.md:11,13`), but there's no procedure for a flaky acceptance test. It blocks every gate, and since every retry is a full 3-minute run (G1), the agent is tempted to "fix" by sleeping or loosening checks.
- Fix: a short policy in implement-scenario and setup. Reproduce with `-count=N` or repeat runs, treat flakiness as a bug in isolation or waiting (never add sleeps; wait on observable conditions, `drivers.md:86`), and allow a quarantine list only with user consent, reported in progress.

---

## C. Workflow and skill design

### W1 (med) The implementation skill duplicates the gate's verification
- Evidence: implement-scenario §5 (`:83-89`) runs the scenario, the whole acceptance suite, all unit tests and the linters, and then the gate runs all of them again (`:102`).
- Fix: in step 5, run only the scenario's test and the affected unit tests, then hand over to the gate as the single full verification. Keep the "normal acceptance command" requirement as a gate check (the default driver), not as a manual run.

### W2 (med) Content is duplicated across skills (drift risk, tokens)
- Evidence: gate mechanics are described in README:38-44, `orchestrate/SKILL.md:38,100`, `implement-scenario/SKILL.md:102` and `setup/SKILL.md:8,96`. The WIP rule appears in `setup/SKILL.md:72-78`, `create-dsl/SKILL.md:107`, `checks-catalog.md:87` and `implement-scenario/SKILL.md:85`. The scenario ordering is in implement-scenario (`:33-37`) and orchestrate (`:98`). "`<plugin>` is two levels above this skill's base directory" appears three times. The greenfield scaffold table (`orchestrate/SKILL.md:69-77`) overlaps the checks catalog.
- Fix: one `references/gate.md` (gate contract, WIP rule, review flow) that each skill links to with a one-line summary. Use `${CLAUDE_PLUGIN_ROOT}/scripts/gate.sh` if the harness exposes it, or have the scripts locate themselves, instead of path arithmetic.

### W3 (med) Every rework round gets a fresh reviewer with no context
- Evidence: the gate tells the agent to "spawn the atdd:reviewer agent" each time (`gate.sh:133`). It passes no earlier findings. The reviewer re-reads `docs/acceptance/*.md`, which is over 1,000 lines in the case project, and the full diff.
- Fix: see G3 (incremental diff plus the previous record). Also give the reviewer the analysis section for the named IDs only (the gate or orchestrate can extract `### C<n>` for the IDs), not the whole analysis.

### W4 (low) Subagent model and effort aren't specified
- Evidence: `orchestrate/SKILL.md:99` delegates scenarios to subagents with no model guidance. `agents/reviewer.md` frontmatter has no `model:`. The user had to add a memory rule to pass Sonnet.
- Fix: add `model:` to the reviewer frontmatter, or document the recommended model for each role.

### W5 (low) Decision points: user involvement is weak where it matters and absent at capability end
- Evidence: there's one analysis checkpoint plus stack choice, and "everything else runs without asking" (`orchestrate/SKILL.md:86-92`). Assumptions (P6), spec changes (P9) and quarantines (P14) have no checkpoint. Meanwhile implement-scenario says "tell the user which scenario you picked... continue" (`:38`), which is fine.
- Fix: add one checkpoint at the end of each capability: show it as done, list the new assumptions to confirm, and offer a demo. Keep everything else autonomous.

### W6 (low) Gate output is verbose on success
- Evidence: the "need review" message repeats the full PASS summary and three lines of instructions on every run (`gate.sh:129-135`). That's fine once, but costs tokens on every loop iteration.
- Fix: print the summary only on failure, or on a first pass for a given hash.

### W7 (low) The analysis Status header isn't maintained
- Evidence: the template has `> Status: draft, N open questions` (`analyze-requirements/SKILL.md:94`), but no skill updates it later. The case project's headers are stale (P6).
- Fix: progress.sh or orchestrate recomputes the counts and warns on a mismatch.

---

## D. What's good (keep it)
- The four-layer split, the strict vs. `attempt…` actions, checks living in the DSL, and aliasing with reverse lookup for shared environments are all well specified (`create-dsl/SKILL.md:72-88`).
- The pending driver plus subclassing gives an honest red state per operation.
- Tree-hash review keys tie approval to the exact code state.
- The "checks must not modify the tree" check catches non-read-only formatters.
- Only the matching language reference is loaded (`create-dsl/SKILL.md:62`). The references duplicate each other, but only one is ever read.
- The case project follows the layering well: specs are DSL-only and parallel, there's a real HTTP API driver plus a web UI driver, a real database per test, and fakes only for external integrations.
