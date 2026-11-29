# Checks catalog

## Contents
- Ecosystem checks: JavaScript/TypeScript, Python, JVM (Java/Kotlin), .NET, Go, Rust, Common Lisp
- Cross-cutting: SonarQube, security, containers and IaC
- WIP skip snippets per test framework

Prefer the project's own scripts (`npm run lint`, `make check`) over raw tool calls when they exist and are read-only. Each line below is a candidate `.atdd/checks` command. Include a check only if the project configures the tool, or the user agrees to add it.

## JavaScript / TypeScript

| Check | Command (read-only) | Evidence it's configured |
|---|---|---|
| format | `npx prettier --check .` / `npx biome format .` | `.prettierrc*`, `biome.json` |
| lint | `npx eslint .` / `npx biome lint .` | `eslint.config.*`, `.eslintrc*` |
| types | `npx tsc --noEmit` (per project: `-p tsconfig.x.json`) | `tsconfig.json` |
| unit | `npm test` (must not be watch mode: `vitest run`, `jest --ci`) | `test` script |
| acceptance | `ACCEPTANCE_SKIP_WIP=1 npm run test:acceptance` | `acceptance/` |
| deps audit | `npm audit --audit-level=high` (`pnpm audit`, `yarn npm audit`) | suggest |

## Python

| Check | Command | Evidence |
|---|---|---|
| format | `ruff format --check .` / `black --check .` | `[tool.ruff]`, `[tool.black]` |
| lint | `ruff check .` / `flake8` | `[tool.ruff]`, `.flake8` |
| types | `mypy .` / `pyright` | `[tool.mypy]`, `pyrightconfig.json` |
| unit | `pytest -q` (with `-p no:cacheprovider`, or ignore `.pytest_cache/`) | `[tool.pytest.ini_options]` |
| acceptance | `ACCEPTANCE_SKIP_WIP=1 pytest acceptance -q` | `acceptance/` |
| security | `bandit -q -r src`, `pip-audit` | suggest |

Run the tools the way the project does: `uv run ...`, `poetry run ...`, `hatch run ...`, or inside its venv.

## JVM (Java / Kotlin)

| Check | Gradle | Maven |
|---|---|---|
| format | `./gradlew spotlessCheck` / `ktlintCheck` | `mvn -q spotless:check` |
| static analysis | `./gradlew detekt`, `checkstyleMain`, `spotbugsMain`, `pmdMain` | `mvn -q checkstyle:check spotbugs:check pmd:check` |
| unit | `./gradlew test` | `mvn -q test` |
| acceptance | `ACCEPTANCE_SKIP_WIP=1 ./gradlew acceptanceTest` | `ACCEPTANCE_SKIP_WIP=1 mvn -q test -Pacceptance` |
| everything CI runs | `./gradlew check` (often the best single line) | `mvn -q verify` |

## .NET

| Check | Command |
|---|---|
| format | `dotnet format --verify-no-changes` |
| build with analyzers | `dotnet build -warnaserror` (if the team treats warnings as errors) |
| unit | `dotnet test tests/Unit` |
| acceptance | `ACCEPTANCE_SKIP_WIP=1 dotnet test tests/Acceptance` |
| deps | `dotnet list package --vulnerable` (wrap: fail if any found) |

## Go

| Check | Command |
|---|---|
| format | `test -z "$(gofmt -l .)"` |
| vet | `go vet ./...` |
| lint | `golangci-lint run` (if `.golangci.yml`) |
| unit | `go test ./...` |
| acceptance | `ACCEPTANCE_SKIP_WIP=1 go test -tags acceptance ./acceptance/...` |
| vulns | `govulncheck ./...` (suggest) |

## Rust

`cargo fmt --check`, `cargo clippy --all-targets -- -D warnings`, `cargo test`, `cargo audit` (suggest).

## Common Lisp

| Check | Command |
|---|---|
| compile warnings as failures | `sbcl --non-interactive --eval '(ql:quickload "app" :silent t)'`, plus a handler that exits non-zero on `warning` if the team wants that |
| unit | `sbcl --non-interactive --eval '(ql:quickload "app/tests")' --eval '(unless (asdf:test-system "app/tests") (uiop:quit 1))'` (make sure the test-op returns failure, e.g. by using `fiveam:run!` and checking its result) |
| acceptance | `ACCEPTANCE_SKIP_WIP=1 sbcl --non-interactive ...` with the `"app/acceptance"` system |

## Cross-cutting

- **SonarQube / SonarCloud:** `sonar-scanner -Dsonar.qualitygate.wait=true` (or the Gradle/Maven goal with the same property). Only when `sonar-project.properties` or the build plugin exists **and** `SONAR_TOKEN`/`SONAR_HOST_URL` are available. Reference the variables and never inline tokens. It needs the network and is slow, so it goes last.
- **Secrets:** `gitleaks detect --no-banner --redact` (if configured or agreed).
- **SAST:** `semgrep scan --error --config auto` (or the project's config), `codeql` is usually CI-only.
- **Containers / IaC:** `hadolint Dockerfile`, `trivy fs --exit-code 1 --severity HIGH,CRITICAL .`, `tflint`, `terraform fmt -check`.
- **Pre-commit:** if the project uses pre-commit, `pre-commit run --all-files` covers many checks in one line. Make sure its hooks don't auto-fix, or the gate will see modified files.

## WIP skip snippets

All variants: read `acceptance/wip.txt` (one scenario ID per line; `#` comments allowed), and skip only when `ACCEPTANCE_SKIP_WIP=1`. Matching normalizes both sides to lowercase letters and digits, strips a leading `test`, and requires the ID to be followed by a non-digit:

```
"R2.E1 Uneven cents"           -> "r2e1unevencents"   starts with "r2e1", next char "u"  -> WIP
"test_r1_e12_..." vs ID R1.E1  -> "r1e12..."          next char after "r1e1" is "2"      -> not WIP
```

### TypeScript (Vitest)

```ts
// acceptance/dsl/wip.ts
import { existsSync, readFileSync } from 'node:fs';

const norm = (s: string) => s.toLowerCase().replace(/[^a-z0-9]/g, '').replace(/^test/, '');
const ids = existsSync('acceptance/wip.txt')
  ? readFileSync('acceptance/wip.txt', 'utf8').split(/\r?\n/).map((l) => l.replace(/#.*/, '').trim()).filter(Boolean).map(norm)
  : [];

export function isWip(testName: string): boolean {
  const name = norm(testName);
  return ids.some((id) => name.startsWith(id) && !/[0-9]/.test(name.charAt(id.length)));
}
```

```ts
// in acceptance/dsl/index.ts: an automatic fixture, so every test is covered
export const test = base.extend<{ wip: void; dsl: Dsl /* ... */ }>({
  wip: [async ({ task, skip }, use) => {
    if (process.env.ACCEPTANCE_SKIP_WIP === '1' && isWip(task.name)) skip('WIP: not implemented yet (acceptance/wip.txt)');
    await use();
  }, { auto: true }],
  // dsl, shop, catalog ... as before
});
```

### Python (pytest)

```python
# acceptance/conftest.py
import os
import re
from pathlib import Path

import pytest


def _norm(s: str) -> str:
    s = re.sub(r"[^a-z0-9]", "", s.lower())
    return s[4:] if s.startswith("test") else s


def _wip_ids() -> list[str]:
    path = Path(__file__).parent / "wip.txt"
    if not path.exists():
        return []
    return [_norm(l.split("#")[0]) for l in path.read_text().splitlines() if l.split("#")[0].strip()]


def is_wip(test_name: str) -> bool:
    name = _norm(test_name)
    return any(name.startswith(i) and not name[len(i):len(i) + 1].isdigit() for i in _wip_ids())


@pytest.fixture(autouse=True)
def _skip_wip(request):
    if os.environ.get("ACCEPTANCE_SKIP_WIP") == "1" and is_wip(request.node.name):
        pytest.skip("WIP: not implemented yet (acceptance/wip.txt)")
```

### Java / Kotlin (JUnit 5)

An `ExecutionCondition` on the acceptance base class (`@ExtendWith(WipCondition.class)`). In `evaluateExecutionCondition(ExtensionContext ctx)`, return `ConditionEvaluationResult.disabled("WIP ...")` when the env var is set and `isWip(ctx.getDisplayName())`. Otherwise return `enabled(...)`. Use `getDisplayName()` so `@DisplayName("R3.E1 ...")` and Kotlin backtick names both work.

### C# (xUnit)

xUnit v3: in the `AcceptanceTest` constructor, `Assert.SkipWhen(skipWip && IsWip(TestContext.Current.Test!.TestDisplayName), "WIP ...")`. xUnit v2 can't skip at runtime without the `Xunit.SkippableFact` package (`[SkippableFact]` + `Skip.If(...)`), so suggest it. NUnit: `Assume.That(...)` or `Assert.Ignore(...)` in `[SetUp]` using `TestContext.CurrentContext.Test.Name`.

### Go

In `dsl.New(t)`: `if os.Getenv("ACCEPTANCE_SKIP_WIP") == "1" && isWip(t.Name()) { t.Skip("WIP ...") }`. `t.Name()` is `TestR3E1_...`, and normalization strips the leading `test`.

### Common Lisp (FiveAM)

In `define-acceptance-test`, the name is known at macroexpansion. Wrap the body in `(if (and (equal (uiop:getenv "ACCEPTANCE_SKIP_WIP") "1") (wip-p ',name)) (fiveam:skip "WIP ...") (progn ...))`, where `wip-p` normalizes `(symbol-name name)` the same way.
