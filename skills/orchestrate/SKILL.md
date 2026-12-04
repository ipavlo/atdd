---
name: orchestrate
description: Runs the whole ATDD workflow end to end, and resumes it where it stopped. It inspects the project, runs `setup` if the quality gate isn't configured, and for a greenfield project analyzes the requirements first, then decides the language, stack and checks and scaffolds the project. After that it writes the acceptance DSL and tests and implements the scenarios one by one without asking between them, each closed through the scenario gate (all checks plus an independent reviewer), then closes each capability (external review, follow-up triage, assumptions, retro). Use it whenever the user wants to build a feature, product or project "ATDD-style", from requirements to working code, says "start ATDD here", "continue", "what's next" or "drive this to done" in a project using this plugin, or gives requirements for a new system without saying which step to run.
---

# Orchestrate ATDD

Rules live in `<plugin>/CONTRACT.md` (`<plugin>` is two levels above this skill's base directory): flow §1, gate §6, capability close §8, agents and autonomy §10. Read it first; don't restate it. You are the conductor; the specialist skills do the work:

| Step | Skill | Produces |
|---|---|---|
| gate | `atdd:setup` | `.atdd/checks`, config, commit guard |
| 1 | `atdd:analyze-requirements` | `docs/acceptance/<feature>.md` |
| 2 | `atdd:create-dsl` | DSL, pending driver, red tests, `acceptance/wip.txt` |
| 3 | `atdd:implement-scenario` | one scenario green, outside-in |

Work out **where the project is** from disk, run the next step, keep progress truthful, stop only at CONTRACT §10 stop points.

## 1. Read the state

State is on disk, not in memory or hand-written notes: `.atdd/state` (active scenario, last approval, capability), `bash <plugin>/scripts/progress.sh` (done / active / open per example), the analyses, `.atdd/followups.md`. Don't create STATE.md or handoff files. After compaction or `/clear`, re-read these and continue.

| Question | Evidence |
|---|---|
| Greenfield? | No production code and no build manifest (`package.json`, `pyproject.toml`, `pom.xml`, `build.gradle*`, `*.csproj`, `go.mod`, `Cargo.toml`, `*.asd`). Docs, a README or a git repo alone don't count. |
| Gate configured? | `.atdd/checks` exists and matches the toolchain; for an older setup (flat checks, no commit guard, `ACCEPTANCE_SKIP_WIP`) run `atdd:setup` to upgrade |
| Analyzed and approved? | `docs/acceptance/*.md` for the request, with `Status:` |
| Specs written? | `acceptance/` tests matching the examples |
| Progress? | `progress.sh`; `active=` in `.atdd/state` means a scenario was in flight: resume it |
| New input? | requirements, changes or answers in the user's message |

Summarize in two or three lines, then proceed.

## 2. Choose the path

### Existing project

1. No gate: `atdd:setup`.
2. New or changed requirements without an analysis: `atdd:analyze-requirements`, then the analysis checkpoint.
3. Approved analysis without tests: `atdd:create-dsl` (adds IDs to `wip.txt`).
4. Scenarios in WIP: the loop (section 4).
5. Nothing left: report; offer next steps (more requirements, another channel driver).

### Greenfield

1. **Analyze first** (`atdd:analyze-requirements`); its channels and constraints drive the decisions. Hold the checkpoint.
2. **Decide language and stack.** Use what the user named; otherwise propose one with a short rationale (AskUserQuestion, recommendation first), weighing channels, stated constraints, the team's ecosystem and the languages the plugin covers (TypeScript, Python, Java, Kotlin, C#, Go, Common Lisp). Expensive to reverse; don't decide silently.
3. **Scaffold the minimum:** `git init` if needed, build manifest, `.gitignore` (build output, caches), unit-test framework, mainstream formatter, linter and type checker, one trivial passing test. No application code yet; the first scenario's walking skeleton creates it.

   | Language | Scaffold default |
   |---|---|
   | TypeScript | npm, `typescript`, Vitest, ESLint (flat config) + Prettier, `tsc --noEmit` |
   | Python | uv (or the user's tool), pytest, Ruff, mypy |
   | Java | Gradle (Kotlin DSL), JUnit 5 + AssertJ, Spotless |
   | Kotlin | Gradle (Kotlin DSL), JUnit 5, ktlint or detekt |
   | C# | `dotnet new` solution with an xUnit project, `dotnet format` |
   | Go | `go mod init`, `testing`, `gofmt`, `go vet`, golangci-lint if available |
   | Common Lisp | ASDF system, FiveAM, compiler warnings as failures |

4. `atdd:setup`; every check passes on the scaffold.
5. `atdd:create-dsl`, then the loop.

The analysis is not gated; from the moment `.atdd/` exists, everything closes through the gate.

## 3. Checkpoints

- **After the analysis:** show capabilities, scenario count and the open questions and assumptions that most affect behavior. On approval, set `Status: approved <date> by <who>` in the analysis. If the user said to proceed without review, set `Status: auto-approved <date> (unreviewed)` and list it in the final report. Tests are built only from an approved or auto-approved analysis.
- **Stack choice (greenfield).**
- **Blocked:** a failing check you can't fix in scope, a requirements question, a contradiction between scenarios, a scenario rejected twice by review. Present the options. Never weaken checks, specs or review.

Everything else runs without asking.

## 4. The loop (autonomous)

Don't ask "start X next?". Continue scenario after scenario until WIP is empty (then do the capability close, `references/capability-close.md`) or a stop point is hit. For each scenario:

1. Pick the next one with `implement-scenario`'s ordering (walking skeleton, partly green capabilities, happy paths before boundaries, scenarios on open assumptions last). If this is the capability's first scenario, record the start tree in `.atdd/state` as `capability_start=<tree>` from `git rev-parse HEAD^{tree}` (e.g. `(. <plugin>/scripts/lib.sh; atdd_state_set capability_start "$(git rev-parse 'HEAD^{tree}')")`). **Stop point:** if the example asserts the result of an `[open]` assumption, don't implement it yet. Ask the user to confirm the assumption or rewrite the example (analysis first), then continue; if the user said to proceed without review, defer it and report it.
2. Delegate to one fresh `atdd:implement-scenario` subagent (brief below). Run the gate yourself afterwards.
3. `bash <plugin>/scripts/gate.sh "<IDs and title>"` (CONTRACT §6). On the reviewer request it prints, spawn `atdd:reviewer` with the gate's **whole review request verbatim** (subject, mode, key, model, base tree, diff command, previous verdict) and `model` = the requested model (`reviewer_model`, default `opus`). Don't summarize or drop fields. On CHANGES_REQUESTED, fix (analysis first if a behavior is missing) and rerun the gate until exit 0.
4. Check the gate's exit code before anything else. Never chain `git commit` after the gate with `&&` or `;` without checking it; the commit guard blocks unapproved states anyway. Commit one scenario per commit only if the user wants commits.
5. One progress line: scenario done, `Done: N of M`, next. Use `progress.sh <filter>` (capability or ID prefix) for the focused view; the full listing only at capability close and in the final report.

When a scenario finishes the last open one of its capability, run the capability close before starting the next capability.

### Delegation brief for the implementer

```
Implement scenario <IDs and title> with the atdd:implement-scenario skill.
Project: <root>. Analysis: <file> (approved). Test layer: <acceptance dir>, channel: <driver>.
Tools you have: <exact tool names, e.g. Read, Edit, Write, Bash, Grep, Glob>. Use only these.
Follow the implementer duties in <plugin>/CONTRACT.md §10 (focused tests only, no gate, no commit, one final report).
```

### Parallel scenarios (optional)

Default is sequential. Parallelize only when checks are isolated (separate database and ports per run, no shared files): one git worktree per scenario, one implementer each, the gate run per worktree, merged one at a time with the gate rerun on the merged state. If unsure, stay sequential.

## 5. Final report

- `progress.sh` listing and the channels with real drivers,
- gate status, capability closes done,
- open items: WIP and why, open assumptions, auto-approved analyses, follow-ups triaged or pending, checks suggested but not added,
- the suggested next step.
