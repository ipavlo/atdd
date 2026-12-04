# ATDD plugin contract

The single source of the rules every skill, the reviewer and the scripts share. Skills reference it as `<plugin>/CONTRACT.md` (the plugin root is two levels above a skill's base directory). Rules stated here are not repeated in skills.

## 1. Flow

**Requirements → analysis (acceptance criteria + examples) → approval → acceptance tests → implementation, one scenario at a time.**

- Criteria come first. A test exists only for an example in an approved analysis. A behavior that has no example gets one in the analysis **before** its test is written ("analysis first"), whoever finds it: implementer, reviewer, external review, fix batch.
- An expected result changes in the analysis first, with a one-line reason; the test follows. A test diff that changes a Then without a matching analysis diff is a blocking review finding.
- User-visible behavior without an analysis doesn't ship. Work that isn't a scenario (tooling, refactoring, dependency bumps) goes through the chore gate (`gate.sh --chore "<reason>"`).

## 2. Analysis document (`docs/acceptance/<feature>.md`, or `analysis_dir`)

```markdown
# <Feature>
Status: draft | approved 2026-12-04 by <role or name> | auto-approved 2026-12-04 (unreviewed)
Source: <story / ticket links>

### C1. <Capability>
**AC1. <Acceptance criterion: one business rule>**  (source: <story/ticket>, optional)
- **AC1.E1 <example title>**: Given … When … Then …  (assumes A2)
- **AC1.E2 <example title>** (not automated: <reason>)

## Open questions and assumptions
- **Q1** [open] <question>
- **A2** [open | confirmed | rejected] <assumption> (affects AC1.E1)
```

- IDs: criterion `AC<n>`, example `AC<n>.E<m>`. Legacy `R<n>` / `R<n>.E<m>` stay valid everywhere.
- `Status` is the record of approval. Tests are built only from `approved` or `auto-approved` analyses; `auto-approved` is used only when the user said to proceed without review, and it stays visible in progress until a person approves. An analysis without a `Status` line (written before 0.5) counts as unapproved in progress but doesn't block the gate; `draft` does.
- An example that asserts the result of an `[open]` assumption is flagged by progress and review; the assumption is settled at the capability review (section 8).
- One example = one behavior. No umbrella examples that stand for a whole capability; a capability summary is derived from its examples.

## 3. Identifiers and matching

- Pattern: `(AC|R)[0-9]+\.E[0-9]+`. In test names any separator works (`AC1.E2`, `AC1_E2`, `TestAC1E2`).
- Normalize for comparison: lowercase, keep letters and digits, strip a leading `test`; the ID must be followed by a non-digit (`r1e1` ≠ `r1e12`).
- One acceptance test per example, its name starting with the example ID and title.

## 4. Work in progress

- `acceptance/wip.txt`: example IDs not implemented yet, one per line, `#` comments allowed.
- `acceptance/wip-<channel>.txt`: permanent per-channel exemptions (a scenario that can't run on that channel). Each line needs a `# reason`. Progress shows them as exempt, not open.
- Gate mode is **expected-failure**, not skip: with `ACCEPTANCE_WIP=xfail` the fixture runs a WIP test and inverts the result. A WIP test that fails passes as "expected failure"; a WIP test that **passes** fails the run with `<ID> passes but is listed in wip.txt: remove it`. `ACCEPTANCE_SKIP_WIP=1` (skip) remains supported for older projects. Without either variable every test runs normally.
- The scenario in progress is recorded by the gate in `.atdd/state` (`active=`), not in `wip.txt`.

## 5. Project files

| Path | Tracked | Written by | Purpose |
|---|---|---|---|
| `.atdd/checks` | yes | setup | Checks, in stages |
| `.atdd/config` | yes | setup | Settings (below) |
| `.atdd/followups.md` | yes | reviewer, orchestrate | Non-blocking findings to triage at capability close |
| `.atdd/review-checklist.md` | yes | orchestrate (retro) | Project-specific review probes learned from recurring defects |
| `.atdd/state` | no | gate, orchestrate | `active`, `active_since`, `last_approved`, `last_review`, `capability`, `last_external_review` |
| `.atdd/receipts/<hash>` | no | gate | All checks passed for this content hash |
| `.atdd/reviews/<hash>` | no | reviewer | Verdict for this content hash |
| `.atdd/passed/<hash>` | no | gate | Gate fully passed (checks + review); read by the commit guard |
| `.atdd/logs/` | no | gate | `<check>.log` (last run), `runs.tsv` (history: time, run, hash, check, exit, seconds) |

Untracked paths go in `.gitignore`. The content hash (section 7) excludes every `.atdd/` file above except `checks` and `config`, plus the paths in `hash_ignore`.

### `.atdd/config` (key=value, `#` comments)

```
analysis_dir=docs/acceptance
acceptance_dirs=acceptance            # space-separated dirs holding acceptance tests
results=                              # optional glob of JUnit XML the acceptance checks write
reviewer_model=opus                   # model for atdd:reviewer
check_timeout=1800                    # seconds per check
hash_ignore=                          # space-separated paths that never invalidate an approval (e.g. docs/STATE.md)
require_approved_analysis=1
external_review=none                  # none | codex | <command>; run at capability close
receipt_env=ACCEPTANCE_DRIVER ACCEPTANCE_TARGET_URL   # env vars a check pass depends on
test_list=                            # optional command printing registered acceptance test names, one per line
```

Every key is optional; the values above are the defaults.

### `.atdd/checks`

```
# comments and blank lines ignored
[static parallel]
format | npx prettier --check .
lint   | npx eslint .
[unit]
unit   | npm test
[acceptance]
acceptance | ACCEPTANCE_WIP=xfail npm run test:acceptance
```

- A `[stage]` header starts a stage; `parallel` runs its checks concurrently. Lines before any header form one stage.
- Stages run in order, cheapest first. All checks of a stage run and report; a stage with a failure stops the run.
- Checks that share a resource (database, ports) go in separate stages or a non-parallel stage.
- A check must not change tracked or unignored files.

## 6. Gate (`scripts/gate.sh`)

```
gate.sh "<IDs and title>"       # close a scenario (one or more example IDs)
gate.sh --chore "<reason>"      # close non-scenario work
gate.sh --fresh …               # ignore the check receipt and run every check
gate.sh --checks-only           # run the staged checks only (setup, diagnostics); closes nothing
```

Exit 0 = done. Exit 2 = blocked, reason on stderr, short: a one-line summary per check, log paths, and the log tail only for failures.

1. **Scenario identity** (scenario mode): the subject must contain at least one example ID. Each ID must exist in an analysis whose `Status` is approved (if `require_approved_analysis=1`), must not be in `wip.txt`, and must have an acceptance test. Records `active=` in `.atdd/state`.
2. **Traceability** (`scripts/trace.sh`, both modes): every acceptance test ID exists in an analysis; every example has a test unless marked `(not automated: …)`; example IDs are unique. Tests are found by `test_list` if set (names starting with an ID), otherwise by ID mentions in `acceptance_dirs`, so point it at spec files only. `Status:` counts only in the header (before the first `##`), and fenced code blocks are ignored.
3. **Checks**: skipped when `.atdd/receipts/<hash>` exists (unless `--fresh`). Otherwise staged, fail-fast, per-check timeout, history in `runs.tsv`. After the checks the content hash is recomputed; if it changed, the gate blocks and lists the changed files. On success the receipt is written.
4. **Results** (if `results` is set): each named ID must appear as a passed (not failed, not skipped) test case.
5. **Review**: `.atdd/reviews/<hash>`. Missing: the gate prints the reviewer request (model, review key, base `last_approved`, previous verdict file, mode). `CHANGES_REQUESTED`: blocks with the findings. `APPROVED`: writes `.atdd/passed/<hash>`, sets `last_approved=<hash>`, clears `active`, exits 0.

Receipts are named `<hash>-<env>`: `<env>` fingerprints the variables in `receipt_env`, so a run with another driver or target doesn't reuse a pass. With `results` set, the gate deletes the matching files before the checks run, and the receipt records which IDs passed in that run. A cached receipt only closes IDs it recorded as passed. Just before reading the verdict the gate recomputes the hash; any change blocks. The gate keeps the review and last approved trees alive with the refs `refs/atdd/review` and `refs/atdd/last-approved`.

The commit guard hashes the **staged** content (the index the commit records), not the working tree. Commit exactly the approved state (`git add -A`); partial staging is blocked.

**Trust boundary:** the gate runs `.atdd/checks`, `test_list` and `external_review` as shell commands. They are trusted project configuration: review changes to them like code.

Never edit files between an approval and the next gate run, never write review files yourself, never chain a commit after the gate in one command (`gate.sh … && git commit` only if you check the exit code; the commit guard blocks unapproved states anyway).

## 7. Content hash

`git write-tree` of a temporary index holding tracked + untracked, non-ignored files, minus the excluded paths (section 5). `scripts/lib.sh` is the only implementation; gate, commit guard and progress all use it.

Limits: files flagged `assume-unchanged`/`skip-worktree` count with their indexed content, and a submodule counts by its recorded commit, not its dirty files. Don't use those flags on files the checks read, and commit submodule changes before the gate.

## 8. Capability close

When the last scenario of a capability passes the gate (orchestrate runs this):

1. `gate.sh --fresh` on the whole capability's state (every check, no receipt).
2. External review if `external_review` is set: one review of the whole capability, read-only, report in `.atdd/logs/external-<capability>.md`. Infrastructure failures (login, network) retry at most twice; findings are never retried away.
3. Triage `.atdd/followups.md` and external findings: each becomes an analysis example (analysis first), a fix through the gate, or a recorded "won't fix" with reason.
4. Assumptions: list `[open]` assumptions to the user for confirmation; settle each in the analysis.
5. Retro: a defect class seen twice becomes a DSL given, a check, or a line in `.atdd/review-checklist.md`.
6. Test-layer refactor: split oversized DSL/driver files and constructors, through `gate.sh --chore`.
7. Deployed smoke (if the project has a deployed target): the acceptance suite or a smoke subset against `ACCEPTANCE_TARGET_URL`.

## 9. Acceptance-test rules (all layers)

- Test case → DSL → protocol driver → system under test. Test cases contain only DSL calls; the DSL talks to the system **only through drivers**; drivers translate, no business logic.
- **Channel fidelity:** the When and the Then of an example go through the channel its actor uses (browser for a browser user, API for an API client). Shortcuts (API seeding, fixtures) are allowed only in Given, and only when they produce the same precondition the real flow would.
- **No storage access from the DSL or tests.** No direct database queries, no internal fault injection. Storage and durability probes are integration tests below the acceptance layer.
- **Isolation:** every test creates its own data with aliased unique names; no shared mutable state; a controllable clock per test (never a process-global clock moved by parallel tests).
- **Doubles only at the edge:** fake third-party systems at their protocol boundary; never fake the system's own components.
- **Production-like target:** the suite can run against a deployed system (`ACCEPTANCE_TARGET_URL`) as well as an in-process one.
- **Flaky tests** are defects: fix the cause (wait for an event, not a time), never retry-until-green or skip.
- Never weaken a test, check or scenario to get green.

## 10. Agents

- **Implementer:** works on one scenario; runs focused tests (the scenario, the unit tests it touches), not the full suites (the gate does that); never reads `.atdd/reviews/` or `.atdd/receipts/`; uses only its available tool names; sends one final report: scenario, outer red → green, inner tests added, refactor done, analysis changes, open questions.
- **Reviewer** (`atdd:reviewer`, model from `reviewer_model`): reviews the diff between `last_approved` and the review key; receives the previous verdict on re-review; blocking findings stop the scenario, non-blocking ones go to `.atdd/followups.md`.
- **Autonomy:** orchestrate continues scenario after scenario without asking. It stops only for: analysis approval (unless told to proceed), open questions that change behavior, a scenario rejected by review twice, a capability close needing the user (assumptions), or a failing check it can't fix.
