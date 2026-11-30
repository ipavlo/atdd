---
name: orchestrate
description: Runs the whole ATDD workflow end to end, and resumes it where it stopped. It inspects the project, runs `setup` if the quality gate isn't configured, and for a greenfield project analyzes the requirements first, then decides the language, stack and checks and scaffolds the project. After that it writes the acceptance DSL and tests and implements the scenarios one by one, each closed through the scenario gate (all checks plus an independent reviewer), with a per-scenario progress report. Use it whenever the user wants to build a feature, product or project "ATDD-style", from requirements to working code, says "start ATDD here", "continue", "what's next" or "drive this to done" in a project using this plugin, or gives requirements for a new system without saying which step to run.
---

# Orchestrate ATDD

You're the conductor. The specialist skills do the work:

| Step | Skill | Produces |
|---|---|---|
| gate | `atdd:setup` | `.atdd/checks`, WIP skip |
| 1 | `atdd:analyze-requirements` | `docs/acceptance/<feature>.md` |
| 2 | `atdd:create-dsl` | DSL, pending driver, red acceptance tests, `acceptance/wip.txt` |
| 3 | `atdd:implement-scenario` | one scenario green, outside-in |

Your job is to work out **where the project is**, run the right next step, keep the progress report truthful, and stop at the points where the user's judgement matters. Every run starts from the project state on disk, never from memory, so the user can stop at any time and say "continue" later.

## 1. Read the state

Check, in this order:

| Question | Evidence |
|---|---|
| Greenfield? | No production code and no build manifest (`package.json`, `pyproject.toml`, `pom.xml`, `build.gradle*`, `*.csproj`, `go.mod`, `Cargo.toml`, `*.asd`). Docs, a README or a git repo alone don't count as code. |
| Gate configured? | `.atdd/checks` exists, and its commands still match the toolchain |
| Requirements analyzed? | `docs/acceptance/*.md` covering what the user asked for |
| Specs written? | `acceptance/` tests for those analyses, with IDs that match the examples |
| Progress? | `acceptance/wip.txt` (scenarios still open); `bash <plugin>/scripts/progress.sh` lists every example as done or open |
| New input? | requirements, changes or answers to open questions in the user's message |

Summarize the state for the user in two or three lines ("Existing TypeScript project, gate configured, expense analysis with 8 scenarios, 3 green, 5 in WIP"), then plan.

## 2. Plan

The scenario is the unit of progress. `acceptance/wip.txt` is the backlog: every scenario still in it is open, and every example in the analysis that isn't is done, because the gate keeps everything outside WIP green. `<plugin>/scripts/progress.sh` (where `<plugin>` is two levels above this skill's base directory) prints that per capability; show it when you summarize the state and in the final report.

A scenario is done only when the **gate** passes: `bash <plugin>/scripts/gate.sh "<scenario IDs and title>"` from the project root, where `<plugin>` is two levels above this skill's base directory. It runs every check in `.atdd/checks`, then requires the `atdd:reviewer` agent's approval of the exact code state. That's intended, so don't try to get around it. If the session has task tools, you may mirror the backlog as tasks (one per scenario), but nothing depends on them.

## 3. Choose the path

### Existing project (it has code or a manifest)

1. **Gate not configured:** run `atdd:setup` first. Scenarios can't be closed meaningfully without checks, and the gate refuses a project that has `.atdd/` but no checks.
2. **New or changed requirements without an analysis:** `atdd:analyze-requirements`, then the analysis checkpoint (below).
3. **Analysis without acceptance tests:** `atdd:create-dsl`. It adds new scenario IDs to `acceptance/wip.txt`.
4. **Scenarios still in WIP:** the implementation loop (section 4).
5. **Nothing left:** report that everything is green, and offer next steps (more requirements, a UI or API driver for another channel).

### Greenfield (no code yet)

The language and checks follow from what the system has to do, so the order changes:

1. **Analyze first** with `atdd:analyze-requirements`. It makes no assumptions about the stack, and its *channels* (web UI, REST API, CLI, mobile, message consumers) and constraints drive the decisions that follow. Then hold the analysis checkpoint.
2. **Decide the language and stack.** If the user already named it, use it. Otherwise propose one with a short rationale, and let the user choose (AskUserQuestion with your recommendation first). Weigh:
   - the channels (a browser UI favors TypeScript; a CLI or service is open),
   - constraints stated in the requirements (deployment target, performance, integrations),
   - the team's ecosystem (other repos, what the user mentioned),
   - the plugin's references, which cover TypeScript, Python, Java, Kotlin, C#, Go and Common Lisp.

   This is expensive to reverse, so don't decide it silently.
3. **Scaffold the minimum:**
   - `git init` if needed, a build manifest, and a `.gitignore` covering build output, caches and `.atdd/logs/` and `.atdd/reviews/`,
   - the unit-test framework, plus a formatter, linter and type checker that are mainstream for the language (see below),
   - one trivial passing unit test, so each tool is proven to run.

   No application code yet: the first scenario's walking skeleton creates it. Install dependencies the usual way for the ecosystem. The user has asked for this project, so the scaffold is expected work.

   | Language | Scaffold default |
   |---|---|
   | TypeScript | npm, `typescript`, Vitest, ESLint (flat config) + Prettier, `tsc --noEmit` |
   | Python | uv (or the user's tool), pytest, Ruff (lint + format), mypy |
   | Java | Gradle (Kotlin DSL), JUnit 5 + AssertJ, Spotless |
   | Kotlin | Gradle (Kotlin DSL), JUnit 5, ktlint or detekt |
   | C# | `dotnet new` solution with an xUnit test project, `dotnet format` |
   | Go | `go mod init`, `testing`, `gofmt`, `go vet`, golangci-lint if available |
   | Common Lisp | ASDF system, FiveAM, compiler warnings as failures |

4. **Configure the gate** with `atdd:setup`. It now finds the scaffolded tools and writes `.atdd/checks`. Every check must pass on the scaffold.
5. Continue with `atdd:create-dsl` and the implementation loop.

The analysis happens before `.atdd/` exists, so it isn't gated. From the moment setup creates `.atdd/`, every scenario closes through the gate.

## Checkpoints with the user

Stop and ask only where the user's judgement changes the outcome:

- **After the analysis:** show the capabilities, the scenario count and the open questions or assumptions that most affect behavior. Ask them to confirm or answer before tests get written, because the analysis is the contract. If the user said to run without stopping, continue on the marked assumptions and list them in the final report.
- **Stack choice, for greenfield:** as above.
- **Blocked:** a gate failure you can't fix within scope, a reviewer finding that is really a requirements question, or a scenario that contradicts another. Present the problem and the options. Never weaken checks, specs or the review to get through.

Everything else (writing tests, implementing, fixing gate failures, acting on review findings) runs without asking.

## 4. The implementation loop

Repeat until `acceptance/wip.txt` is empty or the user stops you:

1. Pick the next scenario using `implement-scenario`'s ordering (walking skeleton first, then capabilities that are already partly green, happy paths before boundaries and rejections, scenarios that rest on open questions last). Say which one, in one line.
2. Run `atdd:implement-scenario` for it. For a long backlog, delegate each scenario to a fresh subagent running that skill, which keeps your own context small. You run the gate yourself.
3. Run the gate for it. It runs all checks. If they pass, it asks for a review: spawn `atdd:reviewer` with the scenario IDs and title and the review key the gate gave you. Act on CHANGES_REQUESTED (that changes the code, so the next run asks for a fresh review), and run the gate again until it exits 0.
4. Give a short progress update: the scenario green, the `Done: N of M` line from `progress.sh`, and what's next. Show the full `progress.sh` listing every few scenarios, or whenever the user asks what's done.

Commit only if the user asked for commits or the project clearly works that way. When committing, make one commit per scenario, after it passed the gate.

## 5. Final report

- What was built: the `progress.sh` listing (capabilities and scenarios done or open), and the channels with real drivers.
- The gate: checks configured and their latest status.
- Open items: scenarios still in WIP and why, unanswered questions, assumptions that were used, and checks suggested but not added.
- The suggested next step.
