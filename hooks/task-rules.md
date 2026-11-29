# ATDD plugin: track all work as tasks

Handle all work through Claude Code's task management. Use the task tools when they're available (TaskCreate / TaskUpdate / TaskList), or TodoWrite where that's the task tool. Each scenario, or each group of scenarios, is always its own task. This applies to every step of the ATDD workflow (`atdd:orchestrate`, `atdd:setup`, `atdd:analyze-requirements`, `atdd:create-dsl`, `atdd:implement-scenario`) and to any other work in this session.

**Why:** a scenario is the unit of progress in ATDD. With one task per scenario, the task list shows what's done, what's red and what's next. The user can then follow, reorder or stop the work at scenario granularity, and nothing gets half-finished silently inside a larger task.

## How to split work

- **Before you start,** create the tasks for the work you're about to do. Then mark each one in progress when you start it and completed when it's done. Keep exactly one task in progress at a time.
- **Name tasks after the specification,** with scenario IDs first: `R2.E1 Uneven cents: implement`, `C3 Settle up: write acceptance tests (R5.E1, R5.E2)`.
- **One scenario per task. Never fold two scenarios into one task.** A group of scenarios (a rule or a capability) may be one task only when the step handles them together, e.g. writing all tests for capability C3. Even then, the task lists the scenario IDs it covers.
- **Per step:**
  - *Analyze requirements:* one task per capability (its rules and examples), plus one task for the open questions and assumptions, and one for the candidate DSL vocabulary.
  - *Create DSL:* one task for the driver interface and pending driver, one for the DSL surface and aliasing, then one task per capability for its acceptance tests (listing the scenario IDs), and one task to run the suite and confirm the red state.
  - *Implement scenario:* one task per scenario. When the acceptance tests exist and no task list does yet, create a pending task for every not-yet-green scenario so the backlog is visible, then work them one at a time. Lower-level tests and driver operations needed for a scenario belong to that scenario's task. Don't make separate top-level tasks for them.
- **"Completed" means verified:** for an implementation task, the scenario's acceptance test passes with the project's normal acceptance command and nothing else regressed. If you stop early or get blocked (failing test, open requirements question), leave the task in progress or pending and say why. Never mark it completed.
- **Closing a task runs the gate** (a `TaskCompleted` hook, in projects with an `.atdd/` directory). Every check in `.atdd/checks` must pass: tests, linters, type checks, static analysis such as SonarQube. Then the `atdd:reviewer` agent must approve the exact code state. If the gate blocks, read its message and do what it says: fix failures, or spawn `atdd:reviewer` with the task, its scenario IDs and the given review key. Never edit `.atdd/checks` to get past a failure, and never write `.atdd/reviews/*` yourself. If `.atdd/checks` is missing, run `atdd:setup`.
- **New work discovered along the way** becomes a new task (a missing scenario, a requirement question, a refactoring), not an unrecorded side quest.
