# Capability close

The steps of CONTRACT §8, in detail. Run them when the last scenario of a capability passes the gate. Record `capability` and `last_external_review` in `.atdd/state`. `capability_start=<tree>` was recorded when the capability's first scenario started (orchestrate loop step 1). Everything here that changes files goes through the gate (scenario mode, or `--chore`).

## 1. Fresh gate

`bash <plugin>/scripts/gate.sh --fresh --chore "close <capability>"` runs every check without the receipt. Fix any failure before going on.

## 2. External review (if `external_review` is set)

One review of the **whole capability**: the diff from `capability_start` in `.atdd/state` (a tree: `git diff <capability_start>` against the working tree, plus untracked files; if the line is missing, say so and use the oldest commit of the capability), not per scenario. It is read-only and its report goes to `.atdd/logs/external-<capability>.md`.

Write the prompt to `.atdd/logs/external-<capability>.prompt` from the template below, then run in the background (the Bash tool's `run_in_background`). Prefix the command with `timeout 1800` (or `gtimeout 1800`) if either exists (`command -v timeout || command -v gtimeout`); otherwise run it without a limit and say so in the report. Branch on the value:

- `external_review=none` (the default): skip this step.
- `external_review=codex`:
  `<timeout> codex exec --skip-git-repo-check -s read-only -o .atdd/logs/external-<cap>.md - < .atdd/logs/external-<cap>.prompt`
- any other value is a project-configured command (trusted config, run as shell): run `<command>` with the prompt on stdin, and read the report from its stdout (redirect to the same file).

Wait for completion (you are notified when the background command exits); don't poll with `sleep` loops. Retry at most twice, and only for infrastructure errors (login expired, network, timeout with no output). A report with findings is a result, never retried. If it still fails, tell the user and continue without it; don't block the close silently.

Prompt template:

```
Review the whole capability "<name>" of this project: all changes since <start>. Read-only; do not edit files.
Rules: <plugin>/CONTRACT.md §1 and §9 (criteria first; channel fidelity; DSL only through drivers; isolation; no storage access in tests; doubles only at the edge; no weakened tests). Analysis: <file>. Project probes: .atdd/review-checklist.md.
Look for: wrong behavior, missing or weak tests for the examples, behavior with no example in the analysis, stale/replayed/retried records, external write then storage failure, concurrency, auth, destructive writes.
Report: one finding per item with ID, severity (High/Medium/Low), file:line, evidence (the failing path or scenario), and a suggested fix. End with "No findings" if none.
```

## 3. Triage

For every external finding and every entry in `.atdd/followups.md`, decide and record in the file (one line each):

- **Analysis-first example:** a missing behavior becomes a new example in the analysis (with a reason), then a test (WIP), then a scenario through the loop.
- **Fix:** a defect in covered behavior. Fix through the gate (scenario mode if it changes a scenario, else `--chore`).
- **Won't fix:** record the reason.

**Re-review fix batches.** After a batch of fixes, review the patched surface again: external review on those files, or `atdd:reviewer` with the boundary checklist and the touched invariants. Fix diffs are where real bugs hide.

## 4. Assumptions

List every `[open]` assumption of the capability to the user, with the examples it affects. Settle each in the analysis as `[confirmed]` or `[rejected]`; a rejected one changes its examples analysis-first. This is a stop point only if there are open assumptions; if the user said to proceed without review, leave them `[open]` and report them.

## 5. Retro

Compare the capability's findings with earlier ones. A defect class seen twice becomes one of: a DSL given that makes the precondition easy and honest, a check in `.atdd/checks`, or a line in `.atdd/review-checklist.md` (a short, project-specific probe). Keep the checklist short; merge duplicates.

## 6. Test-layer refactor

Split oversized DSL and driver files, long constructors and duplicated helpers. No behavior change: `gate.sh --chore "refactor test layer <capability>"`. Tests must stay green and unchanged in meaning.

## 7. Deployed smoke

If the project has a deployed or production-like target, run the acceptance suite (or its smoke subset) with `ACCEPTANCE_TARGET_URL=<url>`. Failures that don't occur in-process are real findings: triage as in step 3. If there's no target, say so in the report.

Finish with one line per step done and the open items, then continue with the next capability.
