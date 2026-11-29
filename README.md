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
| 1 | `atdd:atdd-analyze-requirements` | `docs/acceptance/<feature>.md`: actors and channels, glossary, rules with concrete Given/When/Then examples (IDs like `R1.E2`), open questions and assumptions, and a candidate DSL vocabulary |
| 2 | `atdd:atdd-create-dsl` | The DSL (per-test alias registry, optional parameters with defaults, checks in domain language), a protocol-driver interface with a `PendingDriver`, and one acceptance test per example. Tests run and fail with "not implemented", the correct ATDD red state |

Language is detected from the project. References are included for TypeScript, Python, Java, Kotlin, C#, Go and Common Lisp.

More steps (implementing protocol drivers per channel, stubbing external systems, driving the implementation to green) will be added later.

## Install

```bash
/plugin marketplace add /path/to/lish      # or the git URL
/plugin install atdd@lish
```

## Layout

```
.claude-plugin/               plugin.json, marketplace.json
skills/
  atdd-analyze-requirements/  SKILL.md, references/example-analysis.md, evals/
  atdd-create-dsl/             SKILL.md, references/<language>.md, evals/
```

Run a skill's evals with `claude plugin eval skills/<skill> --allow-tools Write,Edit,Bash --scaffold`.
