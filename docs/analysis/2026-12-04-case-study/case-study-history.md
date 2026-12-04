# ATDD workflow history analysis (case project)

A private project built with the ATDD plugin: 71 commits over 5 days (no commits on one of them). Read-only analysis. Sources: `git log`, WIP lists, the analysis documents, the acceptance specs, the gate checks, logs and review verdict files (79 files). Logs and reviews are gitignored, so their history exists only as file modification times.

Classification of findings and commits is manual, one primary category per item. Treat counts per category as approximate (±2–3). Project internals are intentionally omitted; capabilities are numbered C1..C18 and scenarios are not named.

---

## 1. Commit metrics

### 1.1 Commits per day

| Day | Commits | Scope |
|---|---|---|
| 1 | 38 | Slice 1 (API): scaffold, capabilities 1–8 (83 scenarios), migration squash |
| 2 | 18 | Slice 2 (web UI): capabilities 9–11 (28 new scenarios + web parity for the 83 earlier ones) |
| 3 | 10 | Dev setup and features with no ATDD |
| 4 | 0 | (Integration-tool work and its external reviews happened here, committed on day 5) |
| 5 | 5 | Tools commit, capability 18 (48 scenarios), 2 external-review fix commits, handoff removal |

### 1.2 Commits by kind

| Kind | Commits | Lines + | Lines − | Approx. wall time* |
|---|---|---|---|---|
| Feature, ATDD (scenarios closed) | 29 | 57,083 | 4,290 | ~500 min |
| External-review fix / hardening | 21 | 38,771 | 5,620 | ~605 min |
| Feature with no acceptance scenario | 6 | 8,323 | 175 | ~60 min |
| Analysis + DSL + red specs (scaffold) | 2 | 8,770 | 10 | – |
| Docs (state file, handoff) | 5 | 42 | 67 | ~30 min |
| Infra / refactor (migration squash, env config, local emulator) | 4 | 818 | 1,589 | ~30 min |
| Other fix-ups (flake fix, CSS, logging removal, squash follow-up) | 4 | 161 | 56 | ~15 min |

*Wall time = gap since the previous commit when under 3 h; rough.

- **External-review fix vs ATDD feature: 21 : 29 commits (0.72), 38.8k : 57.1k inserted lines (0.68).** About 40% of the ATDD-phase code arrived after the gate and the reviewer had approved, through hardening driven by an external model review. More wall time went into those fixes than into features.
- Each capability had 1–3 fix commits (capability 5: 3 batches; capability 11: 3 batches; capability 18: 2).
- Six commits added product behaviour with no analysis entry and no acceptance scenario. One of them (+5,549 lines, external-integration tools for skills) and an admin editor are product features with unit tests only. Three external reviews covered the tools (35 findings).

### 1.3 Commit size

- Median inserted lines per commit: **1,397**. Max: **10,573** (capability 18, 81 files).
- Other large commits: an integration-tools commit (+5,549), a web review-and-complete commit (+4,106), two hardening commits (+3,064, +2,914) and one feature commit (+2,873).
- The "one commit per scenario group" rule held for slice 1. It broke down for capability 18: analysis doc (+258), DSL, 48 specs and the implementation all landed in one commit, although 11 reviewer verdicts (over about 2 hours) show it was built in ~10 groups.

### 1.4 Scenarios per commit and capability

159 scenarios in the analysis docs (83 + 28 + 48), plus 9 spec tests outside the analysis (see §5.3).

| Cap | Feature commits | Scenarios | External findings | Findings / scenario | Fix commits |
|---|---|---|---|---|---|
| C1 | 6 | 18 | 27 | 1.5 | 3 |
| C2 | 1 | 9 | 17 | 1.9 | 1 |
| C3 | 1 | 5 | 14 | 2.8 | 1 |
| C4 | 1 | 10 | 22 | 2.2 | 1 |
| C5 | 2 | 14 | 20 | 1.4 | 3 |
| C6 | 1 | 3 | 23 | 7.7 | 1 |
| C7 | 3 | 19 (+3 hardening) | 28 | 1.5 | 2 |
| C8 | 2 | 5 | 24 | 4.8 | 2 |
| C9 | 1 | 4 | 9 | 2.3 | 1 |
| C10 | 2 | 12 | 12 | 1.0 | 1 |
| C11 | 8 | 12 (+107 web-driver enablements) | 27 (10+6+11) | 2.3 | 3 |
| C18 | 1 | 48 | 18 | 0.4 | 2 |

- Average **5.5 scenarios per ATDD feature commit** (159 / 29). Range: 1 to 48.
- Rhythm per capability: features, then external review, then 1–3 hardening batches, then the next capability.

---

## 2. External deep reviews: what slipped past gate + reviewer

### 2.1 Counts and severity

| Review | Findings | High | Med | Low | "plausible" |
|---|---|---|---|---|---|
| C1 | 27 | 5 | 15 | 7 | 2 |
| C2 | 17 | 3 | 7 | 7 | 3 |
| C3 | 14 | 0 | 6 | 8 | 0 |
| C4 | 22 | 5 | 10 | 7 | 0 |
| C5 | 20 | 3 | 11 | 6 | 0 |
| C6 | 23 | 2 | 13 | 8 | 3 |
| C7 | 28 | 6 | 15 | 7 | 2 |
| C8 | 24 | 5 | 13 | 6 | 2 |
| C9 | 9 | 0 | 5 | 4 | 2 |
| C10 | 12 | 0 | 7 | 5 | 1 |
| C11a | 10 | 0 | 3 | 7 | 1 |
| C11b | 6 | 1 | 3 | 2 | 0 |
| C11 | 11 | 1 | 7 | 3 | 0 |
| C18 | 18 | 5 | 10 | 3 | 1 |
| **Capabilities total** | **241** | **36** | **125** | **80** | 17 |
| Integration tools review A | 10 | 0 | 5 | 5 | 0 |
| Integration tools review B | 14 | 2 | 9 | 3 | 0 |
| Integration tools review B, round 2 | 11 | 1 | 7 | 3 | 0 |
| **All** | **276** | **39** | **146** | **91** | |

Every finding was raised after the scenario gate passed (all checks green) and the `atdd:reviewer` returned APPROVED for the same code.

### 2.2 Classification (241 capability findings)

| Category | Count | % | Typical examples |
|---|---|---|---|
| D. Functional correctness / edge cases / parsing / spec gaps | 69 | 29% | Table-parsing edge cases; a feature that never received the data it claims to use (High); live runs with no path into a later capability (High) |
| A. Concurrency, TOCTOU, stale identity, retry/idempotency | 40 | 17% | An in-flight job writing into a replacement record; a stale confirmation modifying a replacement; concurrent confirms and retries with no exclusive write claim |
| E. Import / migration fidelity | 35 | 15% | 17 of one capability's 24 findings; re-import onto replacement work |
| F. Acceptance-test / oracle weakness, test gaps | 31 | 13% | Oracles that pass when the wrong value is sent or no write occurs; a When step skipped; a scenario green through an API shortcut |
| H. UI state, UX, accessibility | 23 | 10% | Stale data after actions, withdrawn permissions still reflected on screen, keyboard navigation |
| B. Security / authz / privacy | 20 | 8% | Authentication, input-limit, transport and error-disclosure defects; an access-control gap on drafts |
| G. Resource limits, performance, ops, migration rollback | 16 | 7% | No admission control or cumulative resource budget; rollback migrations |
| C. Durability of external side effects (remote write then local failure) | 6 | 2% | External writes that become durable only after the remote effect |
| I. Doc/spec drift | 1 | <1% | – |

Keyword cross-check on finding titles: 42 of 241 titles mention stale/replacement/in-flight/race/concurrent/late/lost/retry/replay; 35 mention test/acceptance/check/"can pass"/"can be green".

Tools reviews (35): mostly incomplete pagination or silently partial results, plus disclosure issues. Round 2 found that 5 round-1 fixes were incomplete ("still ...").

### 2.3 What the in-loop gate + reviewer systematically missed

1. **Concurrency and stale identity across requests.** The scenario examples are single-threaded. The reviewer reads one scenario's diff, so check-then-act gaps pass. The same defect class (a record deleted and re-created as a *replacement*, with a stale request acting on it) recurs in 7 capabilities. It was never turned into a DSL given, a checklist item or a check, so the external review found it again each time.
2. **Acceptance oracles that pass vacuously.** Weak oracles were flagged in every capability, 31 in total. The reviewer verifies that "spec and DSL are unchanged" (32 of 79 verdicts say so) and that drivers "only translate". It rarely tests whether the check would fail if the behaviour were broken. Exceptions show it can: one verdict caught a web driver assuming an empty screen, another a test that passes with the fix reverted.
3. **Cross-capability integration gaps.** Several High findings (data never reaching a run, live runs with no path to review) belong to no single scenario. A per-scenario reviewer cannot see them by construction.
4. **Security and resource hardening not named in the scenarios.** C1: 7 security findings plus a missing input limit, after 6 APPROVED verdicts.
5. **Durability of external effects** (remote write, then a local failure or an expired claim): 6 findings across C1, C6, C7, C18. The reviewer caught one instance but not the pattern.
6. **Front-end state after async actions and denials** (C10–C11, C18): 23 findings, against 1 CHANGES_REQUESTED on any UI change.

### 2.4 The reviewer often saw the issue but rated it non-blocking

63 APPROVED verdicts carry **256 non-blocking bullets** (~4 per approval). Several became External High or Medium findings:

| Reviewer note (APPROVED, non-blocking) | Later external finding |
|---|---|
| An authentication verifier would also accept a token type it should reject; "consider rejecting ... once the real registration is known" | C1 High: wrong token type satisfies the API credential check |
| "The JSON reader has no body size limit (pre-existing)" | C1 High: requests have no size or read deadline |
| "Lookup picks by title only ... ambiguous" | C1: completion can resolve a different item than the one selected |
| Reads resolve an ID, then read or write in separate statements outside the access check | C3: a stale import can expose one project's data to the owner of its replacement |
| A fake server reads pages with the production parser, so checks cannot catch a parser bug | C4: the fake's reader can certify a removal when the row still exists |
| An ID collision via model output "worth an assumption" | C5 / C6 findings |

The reviewer's blocking bar is "does this scenario's spec hold", so cross-cutting defects are downgraded to suggestions. Nothing tracks the suggestions afterwards.

---

## 3. `.atdd/reviews` verdicts

### 3.1 Counts

| | Count |
|---|---|
| Verdict files | 79 |
| APPROVED | 63 (80%) |
| CHANGES_REQUESTED | 16 (20%) |
| Of CR: on feature (scenario) diffs | 8 |
| Of CR: on hardening diffs | 8 |

By day:

| Day | Reviews | CR | CR rate | Avg words/verdict | External findings that day |
|---|---|---|---|---|---|
| 1 | 47 | 14 | 30% | 476 | 175 (C1–C8) |
| 2 | 18 | 1 | 6% | 417 | 48 (C9–C11) |
| 5 | 14 | 1 | 7% | 202 | 18 (C18) + tools |

The reviewer's CR rate fell 5x after day 1 and verdicts got shorter (202 words on C18, 52 words minimum). The external review still found 9–12 findings per web capability and 5 High findings on C18. This is consistent with the reviewer being moved to a cheaper model (the switch date is not recorded) or with lighter UI reviewing. It is not proven.

### 3.2 Review rounds

The key is a hash of the reviewed diff, so a re-review gets a new key. Pairing by time: **every CHANGES_REQUESTED was followed by an APPROVED 2–8 minutes later. No scenario needed more than 2 rounds.** That gives 16 two-round groups and about 47 one-round groups. 79 verdicts for ~50 gated commits: C18 had 11 verdicts squashed into 1 commit, and some hardening batches had a verdict before and after the fix.

### 3.3 Reasons for CHANGES_REQUESTED

| Reason | n | Evidence |
|---|---|---|
| Bug introduced **by a hardening fix** (regression or bypass) | 6 | A fix that made two edits of different items refuse each other, the exact outcome it was added to prevent; a fix that gave imports the wrong attribution; a closer reading from an invented field ("dead code"); a migration escape that breaks on a newer database version; a source check bypassed by a race; a chain follower reported applied while its lead is pending |
| New branch or fix without a test that would fail | 3 | Untested branches; a test that passes with the fix reverted; a behaviour "never seen red" |
| Concurrency / durability in feature code | 2 | A write that loses its durable record; a re-import not idempotent after a history cap |
| Silent data drops (import) | 1 | Errors discarded and unreported entries |
| Spec rule mismatch | 1 | A list ordered by the wrong field |
| External API contract | 1 | A provider rejects a request shape the code produced |
| Parser correctness | 1 | Unhandled markup constructs |
| Acceptance driver assumes the outcome | 1 | A web driver returns "empty" without reading the page |
| Analysis doc inconsistent with a changed example | 1 | An assumption contradicts an updated example |

Key point: **half of all CRs were on hardening diffs, and each of them was a defect in the fix itself.** Hardening was large (1.2k–3k lines per batch) and was the riskiest code in the project. The reviewer was the only thing standing between it and main. No second external pass ran for slice 1 and 2 hardening. A second pass did run for the integration tools and found the round-1 fixes incomplete.

---

## 4. Gate checks and logs

### 4.1 What exists

`.atdd/checks` defines 12 checks: formatters, vet/lint, type check, unit tests (back end and front end), acceptance (API), a front-end build, a generated-code freshness check and acceptance (web).

`.atdd/logs/*.log` hold **only the last run of each check** (overwritten, all passing, within a 3-minute window). There are no timestamps per run, no exit history and no durations. **It is not possible to say which checks failed most often.** This is an instrumentation gap.

### 4.2 Durations from the last run

| Check | Slowest part |
|---|---|
| acceptance-web | specs **88.0 s**, drivers 30.4 s, plus a front-end build |
| acceptance (API) | specs 20.6 s, drivers 9.0 s |
| unit (back end) | slowest packages 33.7 s, 19.0 s, 11.0 s |
| unit (front end) | 8.9 s (418 tests, 25 files) |

acceptance-web is the slowest check by far: specs run 4.3x slower than on the API driver. The whole gate likely runs 3–4 minutes.

### 4.3 Flakiness

- One hardening test flaked and was made deterministic in a later commit (wait for the real event instead of timing).
- Scenarios that were green before their implementation (never red): the state file records that two scenarios were listed in WIP but already passed; a later web-driver capability reported that earlier scenarios already passed there; a verdict quotes the author saying a behaviour "was never seen red". The gate skips WIP scenarios but never checks that a WIP scenario is still red, so the red-first step is not enforced.

---

## 5. Git: churn, spec edits, scenarios outside the analysis, WIP

### 5.1 Churn

The hand-off/state file was touched in 53 of 71 commits (75%). The other most-touched files were the HTTP handler file (40 commits), its test (35), the API driver (31), the store (30), the WIP list (30) and the app wiring (24). The handler and store are hotspot "god files". The largest line-change counts (excluding generated code) were in a lock file (2,869), the store (2,135), the handler (2,106), its tests (2,016), an importer (1,903) and several other files between 1,400 and 1,600.

One commit squashed 34 migrations into one baseline (−1,573 lines). Migrations had been edited in place during C2 (a review notes this).

### 5.2 Were acceptance specs edited after being written?

`git log -p` on the spec directory: nearly all changes are additions. The one material edit to existing scenarios was in the capability 7 commit, which changed three existing tests:
- A delete-cascade test: "apply" decision changed to "dismiss".
- A snapshot test: decision mix changed and expected outcomes changed accordingly.
- A repeated-signing test: three *partial* completions replaced by decide-all plus complete/reopen x3.
- Reason: a new rule made partial completion illegal, and "apply" needed a capability not built yet. The analysis was updated in the same commit and the reviewer accepted it ("keep their scenario intent").
- **Residual weakening:** after the missing capability landed, the delete-cascade test was never restored to "apply". Today it deletes a project whose only review was dismissed, so no applied ledger row, page write or fold has to be cascaded. The snapshot test also no longer covers an "applied" item.

Other edits were one-line additions strengthening capability 9 tests, and added givens plus an order check. Setup was widened so web offers can be observed; steps were not weakened.

DSL and driver changes are frequent (API driver in 31 commits, DSL in 22). Reviewers checked them ("DSL edits do not weaken any check"), but the external review still found 31 weak oracles. Strengthening went mostly into drivers, not specs.

### 5.3 Scenarios outside the analysis docs

- 9 spec tests have no ID in the analysis docs. All were added by hardening: two snapshot/chain tests, three hardening tests with IDs listed in the web WIP list but absent from the analysis, one share-change test and three key-wiring tests.
- 1 orphan ID is cited only in the DSL vocabulary table, with no example and no test.
- C18's analysis doc was written and committed together with its implementation, not as a separate red-spec commit like slices 1 and 2. The doc was then amended by both fix commits. Analysis docs were amended in 17 commits, most of them hardening (new assumptions A13–A58).
- 6 commits added product behaviour with no scenario at all (§1.2).

### 5.4 WIP lists

- The main WIP list was touched in 30 commits. It was filled once by two scaffold commits (83 and 28 IDs) and drained 1–10 IDs per commit. Nothing was re-added or removed without implementation. It is empty now apart from a C18 comment: C18's 48 IDs never went through it because they were written and implemented in one commit.
- The web WIP list was built with 113 IDs and drained by the web-parity commits, up to 22 per commit. **5 scenarios remain permanently skipped on the web driver** ("the UI has no step to drive"). These are authorization and stale-revision refusals, run only through the API driver. The external review of C18 then found High defects in exactly that area (stale revisions, another editor's draft).
- No scenario was deleted from a spec file. Skips go only through the WIP lists.

---

## 6. Top inefficiencies and quality gaps

1. **Most defect discovery happens after the gate, through external review: 241 findings (36 High) across 14 reviews, and 21 fix commits holding 38.8k lines (68% of feature lines) and more wall time than the features.** The per-scenario reviewer approved every one of those capabilities first. The external review is effectively the real quality gate, run in batches after each capability.
2. **The reviewer's blocking bar is scenario-scoped.** Cross-cutting defects (security, size limits, TOCTOU, stale identity) are noticed but filed as non-blocking: 256 suggestions with no follow-up tracking. The CR rate then fell from 30% to ~6% after day 1, and verdict length halved, while the external review kept finding defects.
3. **Recurring defect classes are not fed back into the workflow.** "Replacement record / stale request" (7+ capabilities), "external write then local failure", "oracle passes vacuously" (31) and "UI state stale after async" (23) were re-found capability after capability. None became a reviewer checklist item, a DSL given (for example a concurrent actor or a deleted-and-recreated record) or a check.
4. **Hardening batches are large and not re-reviewed externally.** All 8 CRs on hardening diffs were bugs in the fixes (an environment-specific escape, a race bypass, a regression of the exact property fixed, dead code against an invented field, tests that pass with the fix reverted). Only the tools work got a second external round, and that round found incomplete fixes.
5. **Gate weaknesses and lost telemetry.** Logs are overwritten and gitignored, so failure frequency and duration history are lost. WIP scenarios are never checked to still be red. acceptance-web is the slow path (88 s specs). 5 C18 authorization scenarios are permanently off the web driver. One spec weakening was never reverted once its blocker was gone. C18 abandoned the analysis → red specs → one-group-per-commit discipline (one 10.5k-line commit), and 6 feature commits bypassed ATDD entirely.

### Suggested remedies (brief)

- Make the reviewer list cross-cutting risks (authz/TOCTOU, external-effect durability, input limits, oracle strength via a "would this fail if reverted?" check) as **blocking or explicitly deferred to a tracked list**, and fail the gate if that list grows unreviewed.
- Add DSL givens for "a concurrent actor" and "a deleted-and-recreated record with the same identifier", and a reviewer rule that every state-changing scenario gets one.
- Run a short external pass on each hardening batch diff, not only on the capability.
- Gate additions: assert WIP scenarios are red; keep logs timestamped (append per run, or `logs/<ts>/`); record per-check durations.
- Keep one commit per scenario group, and route non-ATDD features through at least an analysis entry.
