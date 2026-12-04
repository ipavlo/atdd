# ATDD plugin workflow analysis: case-project Claude Code sessions (5 days)

Transcripts were only read. Sessions are numbered S1..S17 in chronological order; subagent transcripts are counted but not named.

## 1. Sessions

| Session | Day | Wall | Active | ATDD | Cost USD* | Main out tok | Main cache-read M | Main cache-create M | Sub out tok | Sub cache-read M | Sub cache-create M | Subagents | Gate runs |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| S1 | 1 | 9m | 3m |  | 0.4 | 2,711 | 0.7 | 0.1 | 0 | 0.0 | 0.0 | 0 | 0 |
| S2 | 1 | 1m | 0m |  | 0.3 | 428 | 0.1 | 0.0 | 0 | 0.0 | 0.0 | 0 | 0 |
| S3 | 1 | 77m | 30m | yes | 11.1 | 132,225 | 13.0 | 0.3 | 37,141 | 4.9 | 0.3 | 3 | 0 |
| S4 | 1 | 298m | 122m | yes | 11.5 (partial snapshot; est. ~60) | 135,250 | 71.7 | 0.4 | 1,329,254 | 166.7 | 5.2 | 35 | 42 |
| S5 | 1 | 425m | 454m | yes | 96.7 | 133,208 | 62.2 | 0.4 | 1,745,383 | 297.2 | 7.2 | 30 | 41 |
| S6 | 1 | 1m | 0m |  | 0.2 | 1,045 | 0.1 | 0.0 | 0 | 0.0 | 0.0 | 0 | 0 |
| S7 | 2 | 359m | 389m | yes | 71.2 | 129,503 | 53.2 | 0.4 | 1,251,484 | 218.0 | 5.2 | 28 | 39 |
| S8 | 3 | 58m | 19m |  | 6.4 | 68,595 | 14.1 | 0.1 | 0 | 0.0 | 0.0 | 0 | 0 |
| S9 | 3 | 2m | 1m |  | 0.5 | 5,378 | 1.5 | 0.1 | 0 | 0.0 | 0.0 | 0 | 0 |
| S10 | 3 | 12m | 9m |  | 2.0 | 45,172 | 8.4 | 0.2 | 0 | 0.0 | 0.0 | 0 | 0 |
| S11 | 3 | 18m | 8m |  | 1.9 | 42,522 | 7.8 | 0.1 | 0 | 0.0 | 0.0 | 0 | 0 |
| S12 | 4 | 1362m | 23m |  | 7.4 | 142,279 | 32.8 | 0.6 | 0 | 0.0 | 0.0 | 0 | 0 |
| S13 | 4 | 23m | 19m |  | 1.1 | 36,598 | 2.2 | 0.1 | 0 | 0.0 | 0.0 | 0 | 0 |
| S14 | 4 | 9m | 3m |  | 1.2 | 46,770 | 1.6 | 0.1 | 0 | 0.0 | 0.0 | 0 | 0 |
| S15 | 4 | 9m | 4m |  | 0.9 | 33,202 | 1.6 | 0.1 | 0 | 0.0 | 0.0 | 0 | 0 |
| S16 | 5 | 310m | 270m | yes | 26.1 | 128,723 | 36.8 | 0.4 | 537,251 | 68.4 | 2.6 | 26 | 30 |
| S17 (this analysis) | 5 | 7m | 3m |  | - | 6,493 | 0.5 | 0.1 | 14,190 | 1.5 | 0.2 | 3 | 0 |

\* Cost comes from the last `cost-state` record of each session, which includes subagents. S4 has only one early snapshot. Scaling its token volume against S5 gives roughly $60. "Active" is the sum of `turn_duration` records. Turns overlap with background work, so it can exceed wall time.

**Totals (17 sessions plus 125 subagent transcripts):** about $240 recorded, or about $290 with the S4 estimate. Output tokens: 1.09M in main threads and 4.9M in subagents. Cache reads: 308M in main threads and 757M in subagents. Cache creation: 3.5M in main threads and 20.9M in subagents.

**The ATDD work is 5 sessions:** S3, S4, S5, S7 and S16. Together they took about 24 h of wall time and about $265, and delivered 160 scenarios. That is roughly $1.65 and 9 minutes per scenario. The two most expensive sessions are S5 ($97, capabilities 5 to 8) and S7 ($71, the web UI slice).

## 2. Tools, skills, agents

| Tool (main threads) | Calls | | Tool (subagents) | Calls |
|---|---|---|---|---|
| Bash | 878 | | Bash | 4,756 |
| Agent | 128 | | SubagentHandback | 170 (67 implementers; 20 of them sent 2–6 handbacks) |
| ArtifactData | 76 | | Read | 66 |
| SendMessage | 53 (19 of them "re-review") | | Monitor | 35 |
| Write / Edit / Read | 38 / 19 / 15 | | Skill | 31 |
| AskUserQuestion | 10 | | `bash` (wrong case, an error) | 21 |

| Skill invocation | Count | Where |
|---|---|---|
| atdd:orchestrate (slash command) | 4 | S3, S7, S5, S16, plus one `/atdd:orchestrate continue` via Skill |
| atdd:implement-scenario | 30 | 28 inside implementer subagents, 1 in main (S16) |
| atdd:create-dsl | 3 | main |
| atdd:analyze-requirements | 2 | main |
| atdd:setup | 1 | main (S3) |

| Agent spawns (subagent_type / model) | Count | Median duration | Total time |
|---|---|---|---|
| general-purpose / sonnet (implementers) | 58 | 13 min | 15.8 h |
| atdd:reviewer / opus (default) | 37 | 4.0 min | 4.4 h |
| atdd:reviewer / sonnet (after the user switched models) | 21 | **0.4 min** | 12 min |
| general-purpose / opus | 5 | 1.2 min | 8 min |
| Explore / opus | 4 | 2.1 min | 9 min |

At most 1 or 2 implementers ran at a time in each session, so the main thread mostly runs implementers in series and waits.

## 3. Gate runs

152 `gate.sh` invocations: 148 from the main thread and 4 from implementers. They covered 65 gate subjects: 42 scenario groups and 23 "hardening/external-review fix" batches.

| Outcome | Runs | Wall time |
|---|---|---|
| REVIEW_NEEDED (all checks passed, reviewer required) | 81 | 107 min |
| PASS (exit 0 after approval) | 64 | 57 min |
| FAIL_CHECKS | 2 | 7.6 min |
| BLOCKED (exit 2, but the commit still ran because of `;`) | 1 | 0.8 min |
| Unclear (output piped away) | 4 | 2 min |
| **Total** | **152** | **175 min** (mean 69 s, max 255 s) |

- **Runs per subject:** 1 run for 2 subjects, 2 runs for 44, 3 runs for 15, 4 runs for 3, and 5 runs for 1. Two runs is the minimum by design: one before the review and one after.
- **Failed checks:** acceptance twice (in S16). A web driver timed out on a button and 3 pre-existing tests failed, with the suite taking 168–171 s. There were also linter warnings. Neither was caused by the scenario. Both came from flaky or pre-existing problems that the agent then escalated to the user.
- **Check failures stay inside implementers.** Implementers spent 183 min on acceptance/`make check` runs and 73 min on unit-test runs, so the gate almost never fails. It mostly re-runs the same checks.
- **Re-review loops:** 16 subjects got more than one review key (17 extra keys). The tree changed between the review and the second gate run, often because the agent edited a state file or the WIP list or applied reviewer nits, so the approval no longer matched and a new review was needed.
- **Gate time grew:** about 60 s per run in capabilities 1–5 (acceptance 11 s) became 2.5–4.3 min in capability 18 (acceptance-web 109 s plus acceptance 171 s), and every run waited in the foreground.
- **Retries:** 6 consecutive identical gate commands, all of them the post-approval re-run (intended). No other retry loops showed up in Bash.
- **Bypass:** in one session, `gate.sh ... >/dev/null 2>&1; echo gate=$? && git commit` printed `gate=2` and committed anyway.

## 4. Reviewer cycles

There are 80 verdict writes to `.atdd/reviews/`, matching the 79 files on disk: 63 APPROVED and 16 CHANGES_REQUESTED.

| Reviewer model | Reviewer sessions | Verdicts | CHANGES_REQUESTED | Rate |
|---|---|---|---|---|
| Opus | 37 | 59 | 15 | 25% |
| Sonnet | 21 | 21 | 1 | 5% |

- **Rounds:** subjects needed 1–3 review rounds; 15 had 2 keys and 1 had 3. Second rounds usually came from a reviewer resumed via SendMessage: 15 reviewer transcripts hold 2 verdicts and 3 hold 3. Not every extra round followed a CHANGES_REQUESTED. Several followed an APPROVED review whose key went stale because the tree changed afterwards (see the re-review loops in section 3).
- **Sonnet reviews look thin:** they took a median of 26 s and about 3.2k output tokens, against about 13k for Opus. After the switch, real findings almost disappeared. The only Sonnet CHANGES_REQUESTED was for one analysis/example inconsistency.
- **Implementers read the verdict files:** in two cases an implementer ran `cat .atdd/reviews/<key>`.

## 5. User interventions (human-typed only)

There were 157 human prompts; 54 were in the ATDD sessions.

| Category (ATDD sessions) | Count | Examples (paraphrased) |
|---|---|---|
| Confirm an agent suggestion | 12 accepted suggestions + 5 typed | "yes, start with the next scenario", "yes, close them and continue" |
| Continue/retry nudge | 8 | "continue", "retry the external review", "rerun it, it had a login issue" |
| Correction/redirect | 9 | see below |
| Domain decisions | 4 | choosing between offered options |
| Questions | 7 | where tracking panels live; where the gates come from |
| Slash commands | 4 | `/atdd:orchestrate` |

The agent also ended turns with a "Q1:" question 28 times in the ATDD sessions and called AskUserQuestion 9 times.

**Corrections that point at plugin guidance:**
- The user asked the orchestrator not to ask, but to continue in acceptance-test order: it had stopped after every batch with "Q1: Start X next?" (S16).
- The user asked for external review once per capability, not per item (S7).
- The user asked to switch the reviewer to a cheaper model (cost), reversing the earlier choice to keep the stronger one. The reviewer model is not configurable in the plugin, and the agent offered to edit `agents/reviewer.md`.
- The agent asked whether it should fix pre-existing failing checks that blocked the gate.
- The user asked to pause after a capability review, write a state file and a handoff file for a new session, and later to remove the handoff: session handoff is handled by hand.
- Side effect: some scenarios "already pass as a side effect" and were left in the WIP list, which cost an extra question and an extra gate round.
- A complaint about the single global `wip.txt`: the user sees the whole list of unrelated items.

## 6. Compactions, handoffs, interruptions, errors

- **Compactions:** 0. Every long run ended in a manual `/clear` plus a handoff file (a state file, touched in 58 Bash calls, or a handoff file). There were 7 `/clear` boundaries in total.
- **Interrupts:** 2 (`[Request interrupted by user]`).
- **Tool errors:** 120 in total.
  - 70 Bash non-zero exits: lint, unit-test and acceptance runs inside implementers, mostly expected red/green steps.
  - 22 calls to a nonexistent `bash` tool plus 3 to `bash_placeholder`, all from Sonnet implementers.
  - 11 `sleep N; …` polling commands blocked by the harness, while waiting on the external reviewer or acceptance runs.
  - 2 Monitor validation errors.
  - 2 Read calls that were too large.
- **Permission denials:** 9 (4 auto-mode blocks, 2 auto-mode unavailable, 2 safety checks, 1 user rejection). The user also had to approve the external reviewer's test-run prompt inside a terminal multiplexer pane several times.

## 7. Waiting time

| Main-thread gap (>2 min) | Minutes |
|---|---|
| Waiting on background implementers or the external reviewer (queued notifications) | 812 (S5: 300, S7: 230, S4: 190, S16: 92) |
| Waiting on human replies | 265 (S16: 109) |
| Foreground tool running (mostly gate.sh) | 97 (S16: 57) |

| Bash time by category | Minutes |
|---|---|
| Implementers: acceptance / make check | 183 |
| Main: gate.sh | 175 (107 of it before review, 57 re-running after approval) |
| Implementers: unit tests | 73 |
| Implementers: other | 51 |
| Main: unit tests | 23 |
| Main / implementers: external-review polling | 11 / 1 (126 external-review-related calls in main) |

The single longest call was 12.1 min, a teammate's test run. The external reviewer failed 3 times on login/token-refresh errors, and each time the user had to re-authenticate and nudge the agent.

## 8. Top inefficiencies

1. **The gate runs the full suite twice per subject, and the second run is pure verification.** It ran 152 times and took 175 min, 57 of them after approval. When a state file, the WIP list or a reviewer nit changes after the review, the review key goes stale; this happened on 16 subjects and cost 17 extra reviews. *Fix:* exclude docs and progress files from the tree hash; let the post-approval run check only the hash plus a cheap check; run the gate in the background.
2. **The orchestrator stops to ask permission between batches.** That added 17 "yes, continue" confirmations, 28 "Q1:" turn-endings, 109 min of human-wait in S16, and the explicit request to just continue. *Fix:* default to autonomous in-order progress and stop only for real domain decisions.
3. **Checks are duplicated across layers.** Implementers spent 256 min on check, acceptance and test runs. The main thread then spent 175 min re-running them through the gate, and reviewers ran more on top. *Fix:* let the implementer run `gate.sh` itself, or share check results keyed by tree hash.
4. **Review quality depends on the model, and the model isn't a plugin setting.** Sonnet reviewers took a median of 26 s with a 5% change rate, against Opus at 4 min with 25%. The user switched models on cost, in both directions, by hand. *Fix:* a reviewer model and effort setting in `.atdd/`, plus a minimum-evidence checklist in the reviewer agent.
5. **State and handoff are manual, and WIP is one global file.** Every session started from a hand-written state or handoff file after `/clear`. `progress.sh` ran 48 times. Scenarios that already passed stayed in the WIP list until someone asked. *Fix:* per-feature WIP and in-progress tracking, auto-removal of passing scenarios from WIP, and a plugin-managed resume file.

**Other findings:**
- External reviews run through a terminal multiplexer are fragile: 3 login failures, 11 blocked `sleep` polls, and the user had to approve prompts inside the reviewer's pane.
- Sonnet implementers called a nonexistent `bash` tool 22 times and sent duplicate handbacks (20 of 67).
- In one case `; echo gate=$?` let a blocked gate commit.
- Only about 1–2 implementers ran in parallel, so roughly 13.5 h of main-thread time went to waiting on background work.
