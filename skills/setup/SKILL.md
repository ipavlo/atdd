---
name: setup
description: Sets a project up for the ATDD plugin's task-close gate. It analyzes the project (languages, build tools, test suites, linters, formatters, type checkers, static analysis such as SonarQube, security scanners, CI configuration) and decides which automated checks must pass before any task is completed. It writes them to `.atdd/checks`, proves each one runs, and prepares the work-in-progress list for acceptance tests. Use it when the ATDD gate says `.atdd/checks` is missing, when starting ATDD in a repository, when the user asks which checks, linters or quality gates a project should have, or when the toolchain changed (a new language, linter or Sonar project) and the checks need updating.
---

# Set up the ATDD quality gate

The plugin's `TaskCompleted` hook runs every check in `.atdd/checks` whenever a task is marked completed, then requires an independent review (`atdd:reviewer`). A failing check blocks the completion. This skill decides **what** those checks are. Two things make that decision matter:

- **Too few checks:** broken code gets marked done.
- **Checks that are slow, flaky, interactive, or already failing on the current code:** every task close gets blocked, and people learn to work around the gate.

So aim for the checks the project's own CI would run (or should run), made fast, deterministic and read-only.

**Task tracking:** track this setup as tasks, one per check category (tests, static analysis, security, the WIP list). See the plugin's `hooks/task-rules.md`.

## Workflow

### 1. Inventory the project

Look, don't guess. Collect evidence for each item:

- **Languages and build tools:** manifests and lockfiles (`package.json`, `pyproject.toml`, `pom.xml`, `build.gradle(.kts)`, `*.csproj`, `go.mod`, `Cargo.toml`, `*.asd`, ...), and monorepo layout (workspaces, multiple modules).
- **What CI already runs:** `.github/workflows/*`, `.gitlab-ci.yml`, `Jenkinsfile`, `azure-pipelines.yml`, `bitbucket-pipelines.yml`, `.circleci/`. These are the strongest signal of what the team considers required. Mirror them.
- **Configured tools:** linter, formatter and type-checker configs (`eslint.config.*`, `.prettierrc`, `ruff.toml`/`[tool.ruff]`, `mypy.ini`, `.golangci.yml`, `detekt.yml`, `checkstyle.xml`, `.editorconfig`, ...), test configs, pre-commit hooks (`.pre-commit-config.yaml`, husky, lefthook), and `Makefile`/`justfile`/`package.json` scripts that already bundle checks.
- **Static analysis and security:** SonarQube/SonarCloud (`sonar-project.properties`, the Sonar plugin in Gradle/Maven, `SONAR_HOST_URL`/`SONAR_TOKEN` in CI), dependency audit, SAST (Semgrep, CodeQL, gosec, Bandit), secret scanning (gitleaks), container or IaC scanning (Trivy, hadolint, tflint).
- **Tests:** unit and integration suites and how to run each, and the ATDD acceptance suite (`acceptance/`) with its normal command.

`references/checks-catalog.md` lists the usual checks per ecosystem and their non-interactive, read-only invocations. Read the sections for the ecosystems you found.

### 2. Decide the checks

For every candidate, decide **include**, **suggest** or **skip**, with a reason:

- **Include** checks that the project already configures, or that CI runs, and that can run locally: tests, type checks, lint, format check, configured static analysis.
- **Suggest, don't add on your own,** tools the project doesn't have yet, even when they'd clearly help (a missing linter, no dependency audit). Adding a tool means new dependencies and config the team has to own. Propose them with the exact install and config change, and add them only if the user agrees.
- **Skip,** with the reason stated:
  - checks that need resources the local machine doesn't have (a Sonar server without credentials, a cloud account),
  - deploy steps,
  - anything mutating: publishing, auto-fixing formatters, `npm audit fix`.

Rules for every included command:

- **Non-interactive and terminating:** no watch mode (`vitest run`, not `vitest`), no prompts, `CI=1` where tools need it.
- **Read-only:** check modes only (`prettier --check`, `ruff format --check`, `gofmt -l` with a failing exit, `spotless:check`). The gate blocks a task whose checks modify the working tree.
- **Exit code tells the truth:** non-zero on failure. Wrap tools that only print (`test -z "$(gofmt -l .)"`).
- **Fast first:** order checks cheap-to-expensive (format → lint → types → unit → integration → acceptance → Sonar or security). Every check still runs, but the cheap failures show up at the top.
- **Acceptance tests run in gate mode:** the gate requires a green acceptance suite. Scenarios not implemented yet are listed in the work-in-progress file and skipped in gate mode (step 4). Use the command that does that, e.g. `ACCEPTANCE_SKIP_WIP=1 npm run test:acceptance`.

#### SonarQube / SonarCloud

Include Sonar only if the project is already wired to a Sonar server and the credentials are available locally (`SONAR_TOKEN`, `SONAR_HOST_URL`). Make the check fail on the quality gate, not just upload: `sonar-scanner -Dsonar.qualitygate.wait=true` (Gradle: `./gradlew sonar -Dsonar.qualitygate.wait=true`, Maven: `mvn sonar:sonar -Dsonar.qualitygate.wait=true`). It's slow and needs the network, so it goes last. If credentials are missing, skip it and tell the user what to set. Don't paste tokens into `.atdd/checks`. Reference environment variables instead.

### 3. Write the gate files

- `.atdd/checks`: one check per line, `name | command`, run from the project root through `bash -c`. Use `#` for comments.

  ```
  # ATDD task-close gate. Each check must exit 0. Generated by atdd:setup; edit freely.
  format       | npx prettier --check .
  lint         | npx eslint .
  types        | npx tsc --noEmit
  unit         | npm test
  acceptance   | ACCEPTANCE_SKIP_WIP=1 npm run test:acceptance
  sonar        | npx sonar-scanner -Dsonar.qualitygate.wait=true
  ```

- `.gitignore`: add `.atdd/logs/` and `.atdd/reviews/`, plus any artifacts the checks produce that aren't ignored yet (caches, coverage, reports). The gate hashes the working tree to tie a review to an exact code state, so a check that leaves new untracked files makes every review stale.
- Commit `.atdd/checks`, so the team shares the gate. Commit only if the user wants commits. Otherwise leave it staged or untracked, and say so.

### 4. Work-in-progress list for acceptance tests

ATDD acceptance suites are partly red by design until every scenario is implemented. The gate needs a green suite, so unimplemented scenarios must be skipped **in gate mode only**:

- `acceptance/wip.txt` lists the IDs of scenarios not implemented yet, one per line (`R2.E1`).
- The acceptance fixture skips a test whose name starts with a listed ID **when `ACCEPTANCE_SKIP_WIP=1`**. Without the variable, all tests run as before, so the red state stays visible. Compare IDs normalized: lowercase, letters and digits only (`R2.E1` → `r2e1`), and require the ID to end at a non-digit, so `r1e1` doesn't match `r1e12`.
- `implement-scenario` removes a scenario's ID when its test goes green. `create-dsl` adds the IDs for every new test.

If acceptance tests exist but no WIP mechanism does yet, add it now. Put the skip in the DSL fixture so spec files stay untouched, and fill `wip.txt` with every scenario that doesn't pass. `references/checks-catalog.md` has the fixture snippet per test framework.

### 5. Prove the gate

Run every check once, exactly as written in `.atdd/checks`:

- **All pass:** done.
- **A check fails on the current code, before any new task:** the gate would block every task. Either fix the cause if it's small and clearly in scope (a few lint errors, an unformatted file), or tell the user and agree on a decision: fix it now, narrow the check to a baseline (e.g. Sonar "new code" only), or leave it out for now with a TODO. Don't silently drop it.
- **A check changes files:** switch it to check mode, or ignore the artifacts it produces.
- Note each check's duration. If the gate takes more than a few minutes, tell the user. Consider moving slow checks (a full end-to-end suite, Sonar) to a lighter local variant and leaving the full version to CI.

### 6. Report

Tell the user:
- the checks included, in order, with each one's duration and status,
- the checks suggested but not added, with the exact change needed for each,
- the checks skipped and why (missing credentials, mutating, CI-only),
- what's still red and the decision taken,
- how the gate works: on every task completion, all checks run, then `atdd:reviewer` must approve the exact code state.
