# ATDD plugin review (external model cross-review)

The plugin established traceable examples, a reusable acceptance DSL, and an independent review before closure. Its weakest boundary was the meaning of green: a browser scenario could pass without its decisive action or observation going through the browser. The gate also paid for a full second check run to confirm an approval for the same tree, while its own pre/post comparison could miss changes to the contents of already-modified files.

## Key metrics

| Metric | Computed result | Method |
|---|---:|---|
| Repository and documentation | 71 commits, 3 analyses, 160 example-like bullets | `git rev-list --count HEAD` and the bullet pattern used by `progress.sh` (83 + 28 + 49). This counts documentation rows, including parity umbrellas. |
| Transcript corpus | 16 top-level files (34.0 MB), 96 nested files (127.0 MB) | Streamed the named JSONL files and matching subdirectories. Excluded both meta-analysis sessions. MB is decimal. |
| Claude tokens, top-level | 0.955M output, 3.058M cache creation, 270.889M cache reads, 2,908 uncached input | Summed assistant `message.usage` fields, checking message IDs within files. Cache reads count repeated processing of prefixes. |
| Claude tokens, nested | 4.363M output, 17.995M cache creation, 686.793M cache reads, 8,564 uncached input | Same method. Nested files carry 82% of output and 85% of cache creation. These sessions include non-ATDD work and exclude the external reviewer's own token usage. |
| Tool output | 2.06 MB top-level, 19.85 MB nested | UTF-8 text bytes in tool results. Nested Bash alone contributes 17.57 MB. The 183 results of at least 20,000 bytes contribute 5.14 MB, about 23% of measured result bytes. |
| Repeated reads and instructions | 53 of 117 native Read calls repeat a path in the same file. 52 ATDD Skill invocations, 45 nested. | Compared file paths, including reads of different ranges. Bash reads are outside this count. The cached five skill texts occupy 49,426 bytes and the ten references 70,628 bytes. The transcripts include other plugin paths, so current file sizes are sizing proxies. |
| Gate and reviews | 12 configured checks, 241 Bash calls matching a gate invocation, 38 distinct captured review-required outputs within files, 44 explicitly identified reviewer dispatches | Parsed tool calls and visible output. Gate call count includes wrappers and retries. Review outputs are a lower bound. |
| Gate failures by check | 0 recoverable structured check-failure rows across the 12 check names | Searched for emitted `FAIL <name> (exit N)` rows in the selected transcripts and inspected all 12 retained check logs. The logs are last-run snapshots, and commands often capture only a tail. Historical counts by check are unavailable. A CRLF startup failure and a browser acceptance connection-cap incident are evidenced separately below. |
| Verdicts and external findings | 79 verdict files, 63 approved, 16 changes requested (20%). 241 numbered findings across 14 capability review files. | Counted verdict first lines and numbered review headings. Verdict files represent tree revisions, so 20% is a revision-level ratio. Findings include overlaps and plausible issues. 22 commit subjects mention the external review. |
| Timing and context | About 7h05m, 4h54m and 5h59m for the three longest sessions. Latest API and web specs report 20.607s and 87.963s. | Session spans use first and last timestamps and include idle time. Package durations come from the two acceptance logs, excluding builds and other checks. No structured `compact_boundary` rows surfaced. Visible compaction references establish context turnover, but neither a reliable event count nor its attributable tokens. |

## Findings

### F1 · High · Green does not reliably prove the promised channel or outcome

- **Evidence.** In one capability a scenario originally skipped its sign-in When via setup, even after the in-loop review improved negative observations. The external review found the skipped action and the repair landed in a hardening commit. In another capability the approval explicitly treated API-driven re-onboarding as nonblocking; the external review separately showed the missing browser proof of fresh data. A third capability's reviewer flagged synthetic refusal and idempotent replay, while the external review additionally found credential handling on the submitting screen and checks using internal markers.
- **Why it matters.** A driver can return the desired answer while the user workflow remains broken. Reviewing spec-file edits alone misses a weak original oracle and lower-layer shortcuts.
- **Plugin fix.** Require evidence for the When and Then at the declared actor boundary in `agents/reviewer.md:25`. Allow fixture shortcuts in Given when they preserve the precondition. Require one negative control for an ambiguous oracle, such as a test that fails when a decisive browser action is bypassed. Treat scenario strengthening as a documented, reviewed change. An approved addition of a check in an early capability is a useful precedent.

### F2 · High · Gate approval and check evidence can refer to different bytes

- **Evidence.** `scripts/gate.sh:54` records a tree hash before checks. Lines 97–109 compare porcelain status and reuse the original hash. If a check or concurrent edit changes an already-modified file while its status stays the same, that comparison can pass. Lines 61–95 run all checks before looking up approval at lines 117–122. Both acceptance lanes and a separate frontend build run under `.atdd/checks:12–15`.
- **Why it matters.** The exact-state claim has a content-level hole, and successful review routinely triggers the most expensive part of the gate again. The current log names also overwrite earlier results, preventing historical attribution.
- **Plugin fix.** Compare content hashes before and after checks, then issue a check receipt bound to tree, check plan and relevant environment. Finalize using the matching independent verdict and receipt, with an explicit fresh-run option for environment-dependent checks. Record check name, exit, duration, tree and run ID in append-only summaries with per-run logs.

### F3 · High · Review catches implementation defects when it probes boundaries, but the default prompt underspecifies those probes

- **Evidence.** One verdict blocked a capability on two real provider-contract defects hidden by the scripted model, then approved specific tests. In contrast, another approval identified rail and stale-screen concerns but missed deletion of a same-ID replacement after an old confirmation, which the external review later found. A third approval already identified replay-without-a-key and permission classification, so those external overlaps are corroboration. The external review added credential-replacement races, and in another capability found that a sign-off could certify a different revision.
- **Why it matters.** Per-scenario review sees the happy-path change well. Cross-scenario invariants such as identity across replacement, retries and durable effect ordering emerge at capability scope.
- **Plugin fix.** Make reviewer probes conditional on the changed boundary. For destructive writes, ask which immutable instance or revision was authorized and check stale/replayed operations. For external calls, exercise the real adapter against a provider-contract fixture when production uses serialization the fake bypasses. Re-review the patched surface plus affected invariants, with a full capability review where crossing those boundaries warrants one.

### F4 · Medium · Four layers and isolation work locally, with deployment and seam gaps

- **Evidence.** `create-dsl/SKILL.md:19–39` correctly specifies Farley's case → DSL → driver → SUT boundary. The case project's DSL implements per-test context and aliasing, and its harness gives each scenario a fresh app, clock, database and external fakes. It uses production app wiring, a real database, actual HTTP and browser contexts. It also injects an in-process model and internal fault hooks, and hosts the system via an in-process test server with a direct SQL probe. The browser frontend is served by a test server. A shared database server needed pool caps after a "too many clients" error, and one commit replaced timing dependence with explicit cut/completion synchronization.
- **Why it matters.** Fresh state and clock control support repeatable parallel runs. In-process seams and direct probes leave deployed configuration and customer-visible behavior partially untested, even when the fast harness uses real components.
- **Plugin fix.** Keep the fast acceptance lane and add a small deployed-artifact lane at capability boundaries. Use real first-party components and protocol-shaped doubles for external providers. Put direct persistence/fault probes under integration or durability checks with explicit labels. Prefer injected time and targeted event waits with deadlines where a scenario depends on time or concurrency.

### F5 · Medium · Example mapping and the double loop are clear, but capability parity compresses too much meaning into a green row

- **Evidence.** `analyze-requirements/SKILL.md:34–57` calls for concrete Given/When/Then examples, stable IDs and explicit assumptions. The walking skeleton and initial red scaffold show the outside-in sequence. `implement-scenario/SKILL.md:14` and `:85–102` prescribe inner red/green/refactor and closure. One analysis groups whole capabilities under individual parity examples, and a spec file exposes umbrella entry points. Some hardening is demonstrably covered, but the history alone cannot prove a unit red and a refactor for every scenario.
- **Why it matters.** An umbrella is a reasonable reporting unit, but can mask which behavior is exercised on which channel. Analyses and tests are living documentation only when the claimed examples match executed steps.
- **Plugin fix.** Keep per-behavior example IDs in the runner, add a channel coverage matrix for shared cases and derive capability summaries from executed example results. Let implementation handoffs carry one sentence each on outer red, inner evidence and refactor outcome. Apply the full suite at closure and keep focused checks during the inner loop.

### F6 · Medium · Handoff and retry policy generates avoidable work

- **Evidence.** `orchestrate/SKILL.md:96–103` prescribes fresh delegation for a long backlog and repeated full gates. `implement-scenario/SKILL.md:102` repeats most of the gate instructions with a delegation exception. The user asked for deep external review per capability, nudged several retries after reviewer login failures, and explicitly corrected per-item external review to whole-capability review. Nested agents dominate the corpus, and repeated path reads and large Bash results are observable. The evidence does not establish how much nested work was redundant.
- **Why it matters.** A fresh agent limits parent context but reloads instructions and project evidence. An external reviewer startup failure or retry can occupy the critical path without improving coverage.
- **Plugin fix.** Define scenario, capability and repair scopes in one closure procedure. Keep the approved external-review cadence in resumable state and distinguish infrastructure retry from findings-driven re-review. Use a bounded retry for startup failures, compact handoffs with IDs/diffs/prior findings, and output limits with an on-demand log pointer. Centralize invariants in a short shared contract and leave language examples and tool setup in references. Existing grouping language in the reviewer can support this without a new workflow framework.

### F7 · Low · Progress and packaging assume one backlog and a Unix checkout

- **Evidence.** Both cached shell scripts have CRLF endings and fail `bash -n`. One session shows a startup error from this. `progress.sh:8–30` prints all analyses with binary open/done status from a single global WIP file. The case project's global file has zero pending IDs, while a channel-specific WIP file lists five explicit exceptions used by its DSL.
- **Why it matters.** Progress conflates complete, in progress and channel-exempt behavior, and a shell packaging fault blocks the gate before any check runs.
- **Plugin fix.** Package shell scripts with LF and run a syntax check in release CI. Add optional capability/channel filters and derive in-progress from the active handoff. Report explicit channel exemptions and their rationale, without introducing another backlog store.

## Top five recommendations by impact per effort

Savings are estimates for comparable work and overlap. Token ranges use roughly four bytes per token for emitted text, not cache-read totals. Timing estimates use observed package durations or stated assumptions and exclude provider billing and idle time.

| Rank | Change | Effort | Estimated savings and basis |
|---|---|---|---|
| 1 | Bind checks and approval to a content hash and finalize with a receipt (F2) | Medium | At least about 88s of web specs per reused run at the latest observed runtime. At 38 comparable clean approval cycles, about 56 minutes of that package alone. Assuming 0.2–0.6k tokens for each avoided gate turn, 8–23k tokens. Earlier gates may have had fewer checks. |
| 2 | Limit tool output and send concise handoffs (F6) | Low | Cutting half of the 5.14 MB in large results would remove roughly 0.64M input-equivalent tokens before caching. If 10–25% would have been processed at an effective 500–1,000 fresh input tokens/s, model time saved is about 1–5 minutes, excluding repeated context passes. |
| 3 | Check actor-channel fidelity and durable boundary invariants during capability review (F1, F3) | Medium | Preventing two of the observed hardening round trips at an assumed 5–15 minutes and 3–10k generated tokens per loop would save 10–30 minutes and 6–20k generated tokens. Earlier focused verification adds time. |
| 4 | Consolidate closure instructions and persist capability review cadence (F6) | Low | Removing 1–1.5k prompt tokens from each of 45 nested ATDD invocations would avoid 45–68k input-equivalent tokens, or roughly 45–135 seconds at an illustrative 500–1,000 fresh input tokens/s. Avoided review retries are extra and unquantified. |
| 5 | Preserve per-example channel results and run deployed smoke at capability closure (F4, F5, F7) | Medium | A focused 15–30s browser loop in place of a full 88s package run saves roughly 58–73s per focused iteration, or 10–12 minutes over ten iterations. Allow 1–3 minutes of added deployed smoke per capability and about 2–5k fewer diagnostic tokens across ten iterations if each emits 200–500 fewer tokens. Full closure checks still run. |

This review used static inspection, transcript aggregation and shell syntax validation. It used existing logs for runtime evidence and sampled verdict pairs for issue-level comparisons. The cached 0.3.0 files define the plugin design assessment. Multiple historical gate commands invoked a Windows-mounted working copy, so the observed workflow metrics apply to the sessions and cannot all be attributed to the cached release.
