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
| 1 | `atdd:analyze-requirements` | `docs/acceptance/<feature>.md`: actors and channels, glossary, rules with concrete Given/When/Then examples (IDs like `R1.E2`), open questions and assumptions, and a candidate DSL vocabulary |
| 2 | `atdd:create-dsl` | The DSL (per-test alias registry, optional parameters with defaults, checks in domain language), a protocol-driver interface with a `PendingDriver`, and one acceptance test per example. Tests run and fail with "not implemented", the correct ATDD red state |
| 3 | `atdd:implement-scenario` | One scenario taken from red to green, outside-in: the real protocol-driver operations it needs (in-process, API or UI), the production code, and unit and integration tests at lower levels where the rules have more cases than the example. Other scenarios stay red for the right reason |

## Session-start hook: task tracking

`hooks/hooks.json` runs a `SessionStart` hook that injects `hooks/task-rules.md` into every session where the plugin is enabled. The rule: all work goes through Claude Code's task management, and every scenario, or group of scenarios, is always its own task, named by its IDs (`R2.E1 Uneven cents: implement`). Edit `hooks/task-rules.md` to change the rule.

The hook is a single command that works in every shell Claude Code uses for hooks: `sh` on macOS and Linux, Git Bash on Windows, and PowerShell on Windows without Git Bash, where `cat` is an alias for `Get-Content`. Hooks have no OS filter, so separate bash and PowerShell entries would both fire on a Windows machine with Git Bash and inject the rule twice. Keep `task-rules.md` ASCII-only, because Windows PowerShell 5.1 reads UTF-8 without a BOM as ANSI.

Language is detected from the project. References are included for TypeScript, Python, Java, Kotlin, C#, Go and Common Lisp.

More steps will be added later.

## Install

```bash
/plugin marketplace add /path/to/lish      # or the git URL
/plugin install atdd@lish
```

## Layout

```
.claude-plugin/        plugin.json, marketplace.json
hooks/                 hooks.json, task-rules.md (session-start rule)
skills/
  analyze-requirements/  SKILL.md, references/example-analysis.md, evals/
  create-dsl/            SKILL.md, references/<language>.md, evals/
  implement-scenario/    SKILL.md, references/drivers.md, evals/
```

Run a skill's evals with `claude plugin eval skills/<skill> --allow-tools Write,Edit,Bash --scaffold`.
