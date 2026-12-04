# atdd: acceptance test-driven development for Claude Code

A Claude Code plugin that takes a feature from raw requirements to executable acceptance tests written in a domain-specific language, following Dave Farley's four-layer acceptance-testing model:

```
Test cases   →   DSL   →   Protocol drivers   →   System under test
(what)           (intent,     (how: UI / API /
                 defaults,    CLI / in-process)
                 aliases)
```

The tests end up as short as the examples they came from:

```ts
test('AC2.E1 second member is queued behind the first', async ({ catalog, member }) => {
  await catalog.addTitle('Dune', { copies: 1 });
  await catalog.lendCopy('Dune');
  await member.reserve('alice', 'Dune');

  await member.reserve('carol', 'Dune');

  await member.confirmQueuePosition('carol', 'Dune', 2);
});
```

## Flow

**Requirements → analysis (acceptance criteria + examples) → approval → acceptance tests → implementation, one scenario at a time.** A test exists only for an example in an approved analysis; new behavior gets its example first. `CONTRACT.md` is the single spec of these rules (analysis format and IDs `AC1.E2`, gate, WIP, state files, capability close, agent duties). Skills reference it instead of repeating it.

## Skills

| Step | Skill | Produces |
|---|---|---|
| all | `atdd:orchestrate` | Runs the whole workflow and resumes from `.atdd/state` and progress. Continues scenario after scenario without asking; stops only for analysis approval, behavior-changing questions, a scenario rejected twice, assumptions at capability close, or a failing check it can't fix. Closes each capability |
| 0 | `atdd:setup` | Analyzes the project and writes staged `.atdd/checks`, `.atdd/config`, `.gitignore` entries, the commit-guard hook and the WIP expected-failure fixture. Merges duplicate checks, proves the gate |
| 1 | `atdd:analyze-requirements` | `docs/acceptance/<feature>.md`: actors, glossary, acceptance criteria `AC<n>` with examples `AC<n>.E<m>`, `Status` (approval record), assumptions with status, candidate DSL |
| 2 | `atdd:create-dsl` | The four-layer DSL, drivers with a `PendingDriver`, one test per example. Red for the right reason |
| 3 | `atdd:implement-scenario` | One scenario red to green, outside-in, with focused tests only |

## Gate

`scripts/gate.sh "<IDs and title>"` closes a scenario; `gate.sh --chore "<reason>"` closes non-scenario work (tooling, refactoring); `--fresh` ignores the receipt. Exit 0 = done, 2 = blocked with a short reason. Steps (CONTRACT §6):

1. **Scenario identity:** each ID exists in an approved analysis, isn't in `wip.txt`, has a test.
2. **Traceability:** every test ID is in an analysis; every example has a test (or is `not automated`).
3. **Checks** from `.atdd/checks`, in **stages** (cheap static first, parallel within a stage, fail-fast between stages), per-check timeout, history in `.atdd/logs/runs.tsv`. A pass is a **receipt** per content hash, so after the review the checks aren't re-run. The hash is checked again after the checks; files changed by a check block the gate.
4. **Results:** with `results=` set, named IDs must be passed test cases in the JUnit XML.
5. **Review:** `atdd:reviewer` (model from `reviewer_model`) approves the exact content hash. The gate then writes `.atdd/passed/<hash>`.

The **commit guard** (`scripts/commit-guard.sh`, a pre-commit hook installed by setup) blocks commits whose state didn't pass. Acceptance tests run with `ACCEPTANCE_WIP=xfail`: a WIP test is expected to fail, and one that passes fails the run until removed from `acceptance/wip.txt`. `acceptance/wip-<channel>.txt` holds permanent per-channel exemptions with reasons. Needs `git` and `bash`.

## Config and state

`.atdd/config` (key=value, all optional): `analysis_dir`, `acceptance_dirs`, `results`, `reviewer_model`, `check_timeout`, `hash_ignore`, `require_approved_analysis`, `external_review` (`none`, `codex` or a command), `receipt_env` (env vars a check pass depends on; default `ACCEPTANCE_DRIVER ACCEPTANCE_TARGET_URL`). `test_list` (optional): a command printing the registered acceptance test names, one per line; when set, traceability uses it instead of scanning files. `acceptance_dirs` should point at spec files only, not DSL, drivers or unit tests. `.atdd/state`, receipts, reviews, passed markers and logs are untracked; `checks`, `config`, `followups.md` and `review-checklist.md` are tracked. See CONTRACT §5.

**Trust boundary.** The gate runs `.atdd/checks` lines and `external_review` commands as shell. Treat them as trusted project config and review changes to them like code.

## Progress

`scripts/progress.sh [--all] [filter]` lists examples by capability with a state per example: `[x]` done (a test exists and isn't in WIP; the gate keeps it green, but progress itself doesn't run tests), `[~]` active, `[ ]` open (WIP), `[!]` no test, `[-]` exempt on a channel, `[n]` not automated. It flags examples that rest on open assumptions, and counts unapproved analyses. A filter (analysis file, capability or ID prefix) shows one part; finished analyses collapse to one line unless `--all`. Orchestrate prints one line per scenario and the full listing at capability close.

In a project with `.atdd/`, the hooks module (`hooks/register.tsx`) opens an **ATDD progress** pane beside the chat; `/atdd-progress` reopens it. Test it with `claude plugin test .`.

## Capability close

When a capability's last scenario passes, orchestrate runs (CONTRACT §8, details in `skills/orchestrate/references/capability-close.md`): a fresh gate, one external review of the whole capability (`external_review`, e.g. Codex, bounded retry), triage of follow-ups and findings (analysis-first example, fix through the gate, or won't fix), assumption review with the user, a retro that feeds `.atdd/review-checklist.md`, a test-layer refactor via `--chore`, and a deployed smoke run with `ACCEPTANCE_TARGET_URL`.

## Upgrading from 0.4

Run `atdd:setup` in the project. It converts `.atdd/checks` to stages, writes `.atdd/config`, updates `.gitignore`, installs the commit guard and moves acceptance from `ACCEPTANCE_SKIP_WIP=1` (still supported) to `ACCEPTANCE_WIP=xfail`. Existing `R<n>.E<m>` IDs stay valid; renaming to `AC<n>` is not required. Add a `Status:` line to existing analyses. Hand-written STATE/handoff files can go, or be listed in `hash_ignore`.

Languages with references: TypeScript, Python, Java, Kotlin, C#, Go, Common Lisp.

## Install

```bash
/plugin marketplace add /path/to/atdd      # or the git URL
/plugin install atdd@atdd
```

## Layout

```
.claude-plugin/        plugin.json, marketplace.json
CONTRACT.md            shared rules for skills, reviewer and scripts
agents/                reviewer.md (scenario-gate reviewer)
scripts/               gate.sh, lib.sh, trace.sh, commit-guard.sh, progress.sh
hooks/                 register.tsx (progress pane mod), progress.ts, register.test.tsx
types/                 index.d.ts (the pane's state contract)
skills/
  orchestrate/           SKILL.md, references/capability-close.md
  setup/                 SKILL.md, references/checks-catalog.md
  analyze-requirements/  SKILL.md, references/example-analysis.md, evals/
  create-dsl/            SKILL.md, references/<language>.md, evals/
  implement-scenario/    SKILL.md, references/drivers.md, evals/
```

Run a skill's evals with `claude plugin eval skills/<skill> --allow-tools Write,Edit,Bash --scaffold`.
