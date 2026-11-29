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
| 0 | `atdd:setup` | Analyzes the project (CI config, linters, formatters, type checkers, test suites, SonarQube, security scanners) and writes `.atdd/checks`: the read-only, non-interactive commands the task-close gate runs. It proves each one, adds the acceptance work-in-progress skip, and suggests missing tools without installing them |
| 1 | `atdd:analyze-requirements` | `docs/acceptance/<feature>.md`: actors and channels, glossary, rules with concrete Given/When/Then examples (IDs like `R1.E2`), open questions and assumptions, and a candidate DSL vocabulary |
| 2 | `atdd:create-dsl` | The DSL (per-test alias registry, optional parameters with defaults, checks in domain language), a protocol-driver interface with a `PendingDriver`, and one acceptance test per example. Tests run and fail with "not implemented", the correct ATDD red state |
| 3 | `atdd:implement-scenario` | One scenario taken from red to green, outside-in: the real protocol-driver operations it needs (in-process, API or UI), the production code, and unit and integration tests at lower levels where the rules have more cases than the example. Other scenarios stay red for the right reason |

## Task-close gate and reviewer

A `TaskCompleted` hook (`hooks/task-completed.sh`) runs in every project that has an `.atdd/` directory:

1. Every check in `.atdd/checks` (`name | command` per line) must pass. Failures block the completion and show the last 40 lines of output (full logs in `.atdd/logs/`). Acceptance tests run with `ACCEPTANCE_SKIP_WIP=1`, which skips scenarios listed in `acceptance/wip.txt`, so the gate can require green before every scenario is done.
2. Checks must not change the working tree: artifacts must be gitignored, and formatters must run in check mode.
3. The `atdd:reviewer` agent (`agents/reviewer.md`) must have approved the exact code state. Its verdict is stored in `.atdd/reviews/<tree hash>`, so any later change makes the approval stale.

The gate needs `git` and `bash`. On Windows that means Git for Windows, whose Git Bash Claude Code uses as its hook shell. A known limit: the main agent could write a review record itself. The rules forbid it, but the hook can't prove who wrote the file.

## Session-start hook: task tracking

`hooks/hooks.json` runs a `SessionStart` hook that injects `hooks/task-rules.md` into every session where the plugin is enabled. The rule: all work goes through Claude Code's task management, and every scenario, or group of scenarios, is always its own task, named by its IDs (`R2.E1 Uneven cents: implement`). Edit `hooks/task-rules.md` to change the rule.

The hook is a single command that works in every shell Claude Code uses for hooks: `sh` on macOS and Linux, Git Bash on Windows, and PowerShell on Windows without Git Bash, where `cat` is an alias for `Get-Content`. Hooks have no OS filter, so separate bash and PowerShell entries would both fire on a Windows machine with Git Bash and inject the rule twice. Keep `task-rules.md` ASCII-only, because Windows PowerShell 5.1 reads UTF-8 without a BOM as ANSI.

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
agents/                reviewer.md (task-close reviewer)
hooks/                 hooks.json, task-rules.md (session-start rule), task-completed.sh (gate)
skills/
  orchestrate/           SKILL.md
  setup/                 SKILL.md, references/checks-catalog.md
  analyze-requirements/  SKILL.md, references/example-analysis.md, evals/
  create-dsl/            SKILL.md, references/<language>.md, evals/
  implement-scenario/    SKILL.md, references/drivers.md, evals/
```

Run a skill's evals with `claude plugin eval skills/<skill> --allow-tools Write,Edit,Bash --scaffold`.
