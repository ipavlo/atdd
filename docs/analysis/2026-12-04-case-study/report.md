# ATDD plugin 0.3.0: analytics report and improvements

Scope: weaknesses in the plugin's design, its compliance with ATDD practice, and its efficiency, for any project that uses it.
One real project serves as the case study: a web app built across 18 capabilities with the plugin.
Its evidence is cited as *example* only. Findings and fixes apply to any language, stack and project.

Sources (4 independent reviews), in this folder:
- `plugin-audit.md`: plugin audit against ATDD practice (30 findings)
- `case-study-history.md`: git, external reviews, reviewer verdicts
- `case-study-sessions.md`: 18 sessions, 125 subagent transcripts
- `codex-review.md`: external-model cross-review

## 1. Case-study metrics (what one plugin-driven project looked like)

| Metric | Value | General signal |
|---|---|---|
| Size | ~160 scenarios, 18 capabilities, 71 commits, ~24 h wall time | — |
| Cost | ~$1.65 and ~9 min per scenario | Baseline for improvements |
| Token split | Subagents: 757M cache-read tokens; main thread: 308M | Delegation dominates cost |
| Gate | 152 runs; only 2 check failures; 33% of gate time spent re-running after approval | Gate is costly and rarely fails |
| In-loop review | 20% changes requested, all fixed in 1 round | Review passes easily |
| External review after approval | 241 defects (36 High) found in already-approved code | **The in-loop gate is shallow** |
| Rework | Fix commits = 68% of feature-commit lines; more wall time than the features took | Defects found late cost more |
| Friction | 17 user "continue" nudges; 28 turns ended by asking permission | Workflow too interactive |
| Waiting | Main thread spent ~812 min waiting on 1–2 implementers | Low parallelism |

## 2. What the plugin gets right

- Teaches Farley's four-layer model; specs end up DSL-only, with real channel drivers.
- Guidance on isolation and aliasing leads to a fresh app, database and clock per test, so tests can run in parallel.
- A walking skeleton and red scaffold come first, so the start is genuinely outside-in.
- The gate ties the reviewer's verdict to the exact code state, so unreviewed code can't close a scenario.
- Implementers check their own work well: the gate's checks rarely fail.

## 3. Findings

Severity is the impact on any project that uses the plugin.

### A. ATDD fidelity

| ID | Sev | Plugin weakness | Example from case study | General fix |
|---|---|---|---|---|
| A1 | High | Nothing requires the When/Then to go through the actor's channel, so a driver can reach the result through a shortcut and still pass | A sign-in step was skipped through setup; a "browser" scenario's check was answered by an API call | Reviewer rule: When + Then must go through the declared channel; shortcuts only in Given; for unclear checks, show the test fails when the action is bypassed |
| A2 | High | Skills and reviewer don't forbid the DSL from reading or writing storage directly → tests check storage, not behaviour, and can't run against a deployed system | DSL called DB queries and lease-expiry helpers | create-dsl + reviewer: the DSL talks only through drivers; storage probes belong in integration tests |
| A3 | High | Only an in-process harness; no deployed, production-like lane | Harness always starts the app in-process; no target-URL mode | Optional deployed smoke lane (`ACCEPTANCE_TARGET_URL`) run when a capability closes |
| A4 | High | Assumptions pile up with no owner or review → the spec becomes developer-owned (breaks the three-amigos idea) | Header says "2 assumptions"; the document has 53 | Each assumption gets a status (open/confirmed/rejected); product owner reviews them when a capability closes; reviewer flags new ones |
| A5 | Med | WIP tests are skipped, not expected to fail → accidental passes and wrong-reason failures stay hidden | 2 scenarios passed before implementation; 3 passing ones stayed listed as WIP | Run WIP tests as strict expected failures (`xfail(strict)`, `test.fails`, …); gate fails if one passes |
| A6 | Med | Spec changes aren't treated as explicit, reviewed decisions | One scenario's expected action was changed and never restored | A spec change needs a reason in the analysis plus reviewer sign-off |
| A7 | Med | Nothing keeps specs and analyses in sync → the living documentation drifts | 9 tests had no analysis entry | Gate checks every test ID is in an analysis and every analysis example has a test |
| A8 | Med | Umbrella scenarios are allowed → it's unclear which behaviour is checked on which channel | One example per capability for "web parity" | One ID per behaviour + a channel coverage matrix |
| A9 | Med | No refactoring step for the test layers → the DSL and drivers rot | One DSL file reached 1,057 lines; a 12-argument fixture constructor | Refactor the test layers when a capability closes |
| A10 | Low | No guidance on controlling the clock under parallel runs; no flaky-test policy | — | Add both to the create-dsl references |

### B. Gate (`scripts/gate.sh`)

| ID | Sev | Plugin weakness | Example | General fix |
|---|---|---|---|---|
| B1 | High | Runs every check before looking up the verdict, so the run after approval repeats everything | 57 of 175 gate minutes | Record a pass per content hash; later runs only look up the review |
| B2 | High | Never checks that the named scenario actually ran; a scenario still in WIP can "close" | Subject text is only used in messages | Parse the IDs; fail if one is still in WIP or has no test; confirm the result in the test report (JUnit etc.) |
| B3 | High | The exact-state check compares `git status`, not file contents | `gate.sh:54,97-109` | Hash file contents before and after the checks |
| B4 | Med | Runs checks one by one with no fail-fast → a formatting slip costs a full run | Full run ~3 min | Stages: static → types → unit → acceptance → slow channels; stop after a failed stage; run checks in parallel within a stage |
| B5 | Med | Editing state or progress files after approval makes the approval stale | 17 extra reviews | Leave plugin state files out of the tree hash |
| B6 | Med | Nothing stops a commit when the gate is blocked | `gate; echo $? && git commit` committed with exit 2 | Gate writes a pass marker; pre-commit hook requires it |
| B7 | Low | Logs are overwritten, with padded names and no durations or history | `vet_________.log` | Append-only run summary (check, exit code, duration, tree) plus a log per run |
| B8 | Low | No per-check timeout; no route for changes outside scenarios (chores, tooling) | — | `timeout` column; `gate.sh --chore` |
| B9 | Low | `setup` doesn't spot duplicate work between checks | Frontend built twice | Setup warns about duplicate builds |

### C. Review (`agents/reviewer.md`)

| ID | Sev | Plugin weakness | Example | General fix |
|---|---|---|---|---|
| C1 | High | Blocks only on the current scenario; real defects filed as "non-blocking" are lost | 256 untracked notes; 3 later rated High by the external review | Non-blocking notes go to `.atdd/followups.md` and are triaged when the capability closes |
| C2 | High | No probes across scenarios → misses stale or replaced records, replays, retries, and "external write then database failure" | Same defect class came back in 7+ capabilities | Checklist chosen by what the change touches: destructive writes, external calls, concurrency, auth |
| C3 | Med | No feedback loop for recurring defect classes | Weak acceptance checks in every capability | Capability retro: each repeated class becomes a DSL given, a reviewer item or a check |
| C4 | Med | Fix batches from external review aren't re-reviewed at the same depth | All 8 change requests on fix diffs were real bugs | Re-review the patched code and the invariants it touches |
| C5 | Med | Diff scope unclear (`git diff HEAD`); earlier findings aren't passed on | Diffs pile up or go empty after a commit | Diff against the last approved state; include previous findings |
| C6 | Med | How strict the review is depends on a model the user picks by hand | Weaker model: 26 s, 5% changes requested; stronger: ~4 min, 25% | `reviewer_model` setting; default to the strongest model |
| C7 | Low | Implementers can read reviewer verdicts | 2 cases | Keep verdicts out of the implementer's scope |

### D. Workflow and token efficiency

| ID | Sev | Plugin weakness | Example | General fix |
|---|---|---|---|---|
| D1 | High | Orchestrator stops between scenarios to ask permission | 17 nudges; user: "don't ask me, just continue" | Autonomous by default; stop only at decision points: open questions, review rejected twice, capability end |
| D2 | Med | Test suites run 3 times: implementer, gate, reviewer | Implementers spent 256 min, the gate 175 min | Implementer runs focused tests; the gate does the only full run; reviewer reads the gate's results |
| D3 | Med | Scenarios run one at a time | ~812 min of waiting | Independent scenarios in parallel worktrees |
| D4 | Med | Handoff between sessions is manual (`STATE.md` + `/clear`) | 58 state-file edits, 9 manual clears | Plugin-owned state file updated by the gate; orchestrate resumes from it |
| D5 | Med | Large tool outputs enter context | ~23% of tool-output bytes came from results ≥20 KB | Gate prints a summary and log path; the log tail only on failure |
| D6 | Med | Gate, WIP and closure rules repeated across 4 skills (not DRY); long skill text reloaded per scenario | ~49 KB of skills reloaded 30+ times | One shared contract file that the skills reference |
| D7 | Med | External (second-model) review isn't part of the plugin; ad-hoc runs are fragile | Login failures, blocked polling, permission prompts | First-class `external-review` step: bounded retry, wait without polling, resumable |
| D8 | Low | Implementer brief doesn't pin tool names or ask for a single report | Calls to a nonexistent tool, duplicate reports | Exact tool names and a single-report rule in the brief |

### E. Progress and packaging

| ID | Sev | Plugin weakness | Example | General fix |
|---|---|---|---|---|
| E1 | High | Scripts ship with Windows (CRLF) line endings → they fail on Linux and macOS | Startup failure seen in transcripts | `.gitattributes *.sh eol=lf`; `bash -n` in release CI |
| E2 | High | `progress.sh` counts "not in WIP" as done, even when no test exists | `progress.sh:24-28` | Done = a test exists and passed in the last run |
| E3 | Med | Lists every feature; has no in-progress state; ignores per-channel exemptions | Noisy output; web-only exemptions not shown | Collapse finished features, a filter argument, an `# active` marker, list exemptions |

### F. Requirements → acceptance tests flow

Intended flow: **analyze requirements into acceptance criteria → build acceptance tests from the criteria.**
By design the plugin follows it:
- `analyze-requirements` turns requirements into rules, and each rule into Given/When/Then examples with IDs.
- `orchestrate` asks for your approval of the analysis.
- `create-dsl` builds one test per example ID.

In practice the flow leaks in both directions. F1–F6 extend A4, A6, A7 and B8.

| ID | Sev | Plugin weakness | Example from case study | General fix |
|---|---|---|---|---|
| F1 | High | Tests can be created without a criterion → tests come first and criteria never catch up | 9 tests added during hardening and external-review fixes, never written into any analysis | **"Analysis first" rule** for implement-scenario, the reviewer and fix flows: a new behaviour is added to the analysis as an example before its test is written |
| F2 | High | No two-way check between tests and analysis | Same as F1; drift found only by manual audit | **Gate traceability check:** every test ID exists in an analysis, and every example in an analysis has a test |
| F3 | High | A test can change an expected result without the criterion changing first | One scenario's expected result changed in a test edit; the analysis was not updated | Changed results are edited in the analysis first (with a reason); reviewer rejects a test diff without a matching analysis diff |
| F4 | High | Assumptions become hidden criteria: tests assert behaviour nobody approved | 53 assumption markers, many implementation decisions, under a "2 assumptions" header | Assumptions carry a status (open/confirmed/rejected). A test can't assert an open assumption's result until it is confirmed |
| F5 | Med | Approval of the analysis isn't recorded and can be skipped silently | Checkpoint skipped when told "run without stopping"; no trace of approval | `Status: approved <date> by <role>` in the analysis header. `create-dsl` refuses an unapproved analysis unless explicitly told to proceed, and lists that in the report |
| F6 | Med | User-visible features can bypass the flow entirely | 6 feature commits (tool integrations, admin editor) with no analysis and no acceptance test | Changes outside any scenario go through `gate.sh --chore <reason>`. The reviewer blocks a chore that adds user-visible behaviour and routes it to `analyze-requirements` |
| F7 | Low | The term "acceptance criteria" isn't used, so a team's criteria don't map visibly onto the analysis | Template says "Rule" | Template: **Acceptance criterion `AC1`** + examples `AC1.E1`, with an optional story/ticket link per AC |

## 4. Improvement roadmap

| # | Change | Fixes | Effort | Expected gain (scaled from case study) |
|---|---|---|---|---|
| 1 | LF scripts + syntax check in release CI | E1 | XS | Plugin works on Linux and macOS |
| 2 | Trustworthy green: the gate checks the scenario ran, WIP tests must fail, specs and analyses stay in sync, progress counts real passes | B2 A5 A7 E2 | M | No false greens; honest progress |
| 2a | Criteria-first flow: AC template, recorded approval, the "analysis first" rule, two-way traceability check, assumption status, chore route | F1–F7 A4 A6 | M | Every test traces to an approved criterion; no hidden or bypassed behaviour |
| 3 | Deeper reviewer: channel-fidelity rule, boundary checklist, follow-ups file, diff against last approval, previous findings, model setting | A1 A2 C1 C2 C5 C6 | M | Moves defects from external review into the loop → less rework (rework was 68% of feature lines) |
| 4 | Cheaper gate: pass receipt per content hash, fail-fast stages, ignore state files, compact output, commit guard | B1 B3 B4 B5 B6 B7 D5 | M | ~⅓ less gate time; failing run ~3 min → <1 min; fewer stale reviews |
| 5 | Autonomous orchestrator + plugin-owned state + parallel worktrees | D1 D3 D4 | M | No permission nudges; shorter wall time |
| 6 | Capability-close step: external review, follow-up triage, assumption review with the product owner, test-layer refactor, deployed smoke, defect-class retro | A3 A4 A9 C3 C4 D7 | M | Spec stays owned by the product owner; recurring defects prevented at the source |
| 7 | One shared contract file; implementer runs focused tests only | D6 D2 | S | Fewer tokens per scenario; one consistent set of rules |
| 8 | Progress view: collapse, filter, active marker, exemptions | E3 | S | Focused progress |

## Conclusion

The plugin follows ATDD structure well, but its definition of green is weak and its gate is expensive.
- Gate and reviewer verify scope, not depth → defects surface after approval → rework costs more than the features did.
- The gate spends its time re-running checks, not proving the scenario.

- The requirements → tests flow exists by design but isn't enforced, so tests drift ahead of the criteria.

Priority: items 2, 2a and 3 (stronger green, criteria-first flow), then 4 (cheaper gate), then 5–6 (autonomy and closing a capability).
