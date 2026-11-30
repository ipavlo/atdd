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
test('R2.E1 second member is queued behind the first', async ({ catalog, member }) => {
  await catalog.addTitle('Dune', { copies: 1 });
  await catalog.lendCopy('Dune');
  await member.reserve('alice', 'Dune');

  await member.reserve('carol', 'Dune');

  await member.confirmQueuePosition('carol', 'Dune', 2);
});
```

## Skills

| Step | Skill | Produces |
|---|---|---|
| all | `atdd:orchestrate` | Runs the whole workflow and resumes from the project's state. Existing project: setup if the gate is missing, then analysis, DSL and the scenario loop. Greenfield: analysis first, then the language and stack decision, a minimal scaffold, setup, DSL and the scenario loop. It stops for the user only at the analysis checkpoint, the stack choice, or when blocked |
| 0 | `atdd:setup` | Analyzes the project (CI config, linters, formatters, type checkers, test suites, SonarQube, security scanners) and writes `.atdd/checks`: the read-only, non-interactive commands the scenario gate runs. It proves each one, adds the acceptance work-in-progress skip, and suggests missing tools without installing them |
| 1 | `atdd:analyze-requirements` | `docs/acceptance/<feature>.md`: actors and channels, glossary, rules with concrete Given/When/Then examples (IDs like `R1.E2`), open questions and assumptions, and a candidate DSL vocabulary |
| 2 | `atdd:create-dsl` | The DSL (per-test alias registry, optional parameters with defaults, checks in domain language), a protocol-driver interface with a `PendingDriver`, and one acceptance test per example. Tests run and fail with "not implemented", the correct ATDD red state |
| 3 | `atdd:implement-scenario` | One scenario taken from red to green, outside-in: the real protocol-driver operations it needs (in-process, API or UI), the production code, and unit and integration tests at lower levels where the rules have more cases than the example. Other scenarios stay red for the right reason |

## Scenario gate and reviewer

`scripts/gate.sh "<scenario IDs and title>"` decides when a scenario is done. `atdd:orchestrate` and `atdd:implement-scenario` run it from the project root whenever they close a scenario, in every project that has an `.atdd/` directory:

1. Every check in `.atdd/checks` (`name | command` per line) must pass. Failures keep the scenario open and show the last 40 lines of output (full logs in `.atdd/logs/`). Acceptance tests run with `ACCEPTANCE_SKIP_WIP=1`, which skips scenarios listed in `acceptance/wip.txt`, so the gate can require green before every scenario is done.
2. Checks must not change the working tree: artifacts must be gitignored, and formatters must run in check mode.
3. The `atdd:reviewer` agent (`agents/reviewer.md`) must have approved the exact code state. Its verdict is stored in `.atdd/reviews/<tree hash>`, so any later change makes the approval stale.

The gate exits 0 when the scenario is done and 2 otherwise, with what to do next on stderr. It needs `git` and `bash` (Git Bash on Windows). A known limit: the main agent could write a review record itself. The rules forbid it, but the script can't prove who wrote the file.

The gate needs no hooks and no task tools. If your session has Claude Code's task tools, the orchestrator may mirror the backlog as tasks, but nothing depends on them.

## Progress

`scripts/progress.sh` lists every example in `docs/acceptance/*.md` by capability, marked `[x]` done (not in `acceptance/wip.txt`, so kept green by the gate) or `[ ]` open, with a `Done: N of M` total. The orchestrator shows it when it summarizes the state, after scenarios, and in its final report.

In a project with `.atdd/`, the plugin's hooks module (`hooks/register.tsx`, a Claude Code mod) opens an **ATDD progress** pane beside the chat: `Done N of M`, each capability with its scenarios done or open, and `h` to hide the done ones. It runs `progress.sh` again whenever `acceptance/wip.txt` or `docs/acceptance/*.md` change. `/atdd-progress` reopens it. Test it with `claude plugin test .`.

Language is detected from the project. References are included for TypeScript, Python, Java, Kotlin, C#, Go and Common Lisp.

More steps will be added later.

## Install

```bash
/plugin marketplace add /path/to/atdd      # or the git URL
/plugin install atdd@atdd
```

## Layout

```
.claude-plugin/        plugin.json, marketplace.json
agents/                reviewer.md (scenario-gate reviewer)
scripts/               gate.sh (scenario gate), progress.sh (done / open per scenario)
hooks/                 register.tsx (progress pane mod), progress.ts, register.test.tsx
types/                 index.d.ts (the pane's state contract)
skills/
  orchestrate/           SKILL.md
  setup/                 SKILL.md, references/checks-catalog.md
  analyze-requirements/  SKILL.md, references/example-analysis.md, evals/
  create-dsl/            SKILL.md, references/<language>.md, evals/
  implement-scenario/    SKILL.md, references/drivers.md, evals/
```

Run a skill's evals with `claude plugin eval skills/<skill> --allow-tools Write,Edit,Bash --scaffold`.
