# Checks catalog

## Contents
- Ecosystem checks: JavaScript/TypeScript, Python, JVM (Java/Kotlin), .NET, Go, Rust, Common Lisp
- Cross-cutting: SonarQube, security, containers and IaC
- Expected-failure (WIP) snippets per test framework

Tables list checks by stage: static (parallel), unit, one stage per acceptance suite/channel, slowest last (see `skills/setup/SKILL.md` step 2 and CONTRACT §5).

Prefer the project's own scripts (`npm run lint`, `make check`) over raw tool calls when they exist and are read-only. Each line below is a candidate `.atdd/checks` command. Include a check only if the project configures the tool, or the user agrees to add it.

## JavaScript / TypeScript

| Check | Command (read-only) | Evidence it's configured | Stage |
|---|---|---|---|
| format | `npx prettier --check .` / `npx biome format .` | `.prettierrc*`, `biome.json` | static |
| lint | `npx eslint .` / `npx biome lint .` | `eslint.config.*`, `.eslintrc*` | static |
| types | `npx tsc --noEmit` (per project: `-p tsconfig.x.json`) | `tsconfig.json` | static |
| unit | `npm test` (must not be watch mode: `vitest run`, `jest --ci`) | `test` script | unit |
| acceptance | `ACCEPTANCE_WIP=xfail npm run test:acceptance` | `acceptance/` | acceptance |
| deps audit | `npm audit --audit-level=high` (`pnpm audit`, `yarn npm audit`) | suggest | static |

## Python

| Check | Command | Evidence | Stage |
|---|---|---|---|
| format | `ruff format --check .` / `black --check .` | `[tool.ruff]`, `[tool.black]` | static |
| lint | `ruff check .` / `flake8` | `[tool.ruff]`, `.flake8` | static |
| types | `mypy .` / `pyright` | `[tool.mypy]`, `pyrightconfig.json` | static |
| unit | `pytest -q` (with `-p no:cacheprovider`, or ignore `.pytest_cache/`) | `[tool.pytest.ini_options]` | unit |
| acceptance | `ACCEPTANCE_WIP=xfail pytest acceptance -q` | `acceptance/` | acceptance |
| security | `bandit -q -r src`, `pip-audit` | suggest | static |

Run the tools the way the project does: `uv run ...`, `poetry run ...`, `hatch run ...`, or inside its venv.

## JVM (Java / Kotlin)

| Check | Gradle | Maven | Stage |
|---|---|---|---|
| format | `./gradlew spotlessCheck` / `ktlintCheck` | `mvn -q spotless:check` | static |
| static analysis | `./gradlew detekt`, `checkstyleMain`, `spotbugsMain`, `pmdMain` | `mvn -q checkstyle:check spotbugs:check pmd:check` | static |
| unit | `./gradlew test` | `mvn -q test` | unit |
| acceptance | `ACCEPTANCE_WIP=xfail ./gradlew acceptanceTest` | `ACCEPTANCE_WIP=xfail mvn -q test -Pacceptance` | acceptance |
| everything CI runs | `./gradlew check` (often the best single line) | `mvn -q verify` | by case |

## .NET

| Check | Command | Stage |
|---|---|---|
| format | `dotnet format --verify-no-changes` | static |
| build with analyzers | `dotnet build -warnaserror` (if the team treats warnings as errors) | static |
| unit | `dotnet test tests/Unit` | unit |
| acceptance | `ACCEPTANCE_WIP=xfail dotnet test tests/Acceptance` | acceptance |
| deps | `dotnet list package --vulnerable` (wrap: fail if any found) | static |

## Go

| Check | Command | Stage |
|---|---|---|
| format | `test -z "$(gofmt -l .)"` | static |
| vet | `go vet ./...` | static |
| lint | `golangci-lint run` (if `.golangci.yml`) | static |
| unit | `go test ./...` | unit |
| acceptance | `ACCEPTANCE_WIP=xfail go test -tags acceptance ./acceptance/...` | acceptance |
| vulns | `govulncheck ./...` (suggest) | static |

## Rust

`cargo fmt --check`, `cargo clippy --all-targets -- -D warnings`, `cargo test`, `cargo audit` (suggest).

## Common Lisp

| Check | Command | Stage |
|---|---|---|
| compile warnings as failures | `sbcl --non-interactive --eval '(ql:quickload "app" :silent t)'`, plus a handler that exits non-zero on `warning` if the team wants that | static |
| unit | `sbcl --non-interactive --eval '(ql:quickload "app/tests")' --eval '(unless (asdf:test-system "app/tests") (uiop:quit 1))'` (make sure the test-op returns failure, e.g. by using `fiveam:run!` and checking its result) | unit |
| acceptance | `ACCEPTANCE_WIP=xfail sbcl --non-interactive ...` with the `"app/acceptance"` system | acceptance |

## Cross-cutting

- **SonarQube / SonarCloud:** `sonar-scanner -Dsonar.qualitygate.wait=true` (or the Gradle/Maven goal with the same property). Only when `sonar-project.properties` or the build plugin exists **and** `SONAR_TOKEN`/`SONAR_HOST_URL` are available. Reference the variables and never inline tokens. It needs the network and is slow, so it goes last.
- **Secrets:** `gitleaks detect --no-banner --redact` (if configured or agreed).
- **SAST:** `semgrep scan --error --config auto` (or the project's config), `codeql` is usually CI-only.
- **Containers / IaC:** `hadolint Dockerfile`, `trivy fs --exit-code 1 --severity HIGH,CRITICAL .`, `tflint`, `terraform fmt -check`.
- **Pre-commit:** if the project uses pre-commit, `pre-commit run --all-files` covers many checks in one line. Make sure its hooks don't auto-fix, or the gate will see modified files.

## Expected-failure (WIP) snippets

All variants implement CONTRACT §4. Read `acceptance/wip.txt` and `acceptance/wip-<channel>.txt` (one ID per line, `#` comments; channel from `ACCEPTANCE_DRIVER` or whatever env var selects the driver). For a test whose normalized name starts with a listed ID (lowercase letters and digits, leading `test` stripped, next char not a digit):

- in `wip-<channel>.txt`: skip with the reason from its comment;
- in `wip.txt` and `ACCEPTANCE_WIP=xfail`: run it and invert **only an expected failure**: an assertion failure, or the pending driver's not-implemented error (the type `create-dsl`'s PendingDriver throws). Any other error (setup, driver bug, timeout), abort, skip or panic keeps its normal meaning and fails the test. Expected failure is reported as pass; a pass fails with `<ID> passes but is listed in wip.txt: remove it`;
- in `wip.txt` and `ACCEPTANCE_SKIP_WIP=1` (legacy): skip.

Expected-failure types per language (DSL checks and strict actions must raise the assertion type, not a bare `Error`):

| Language | Assertion failure | Pending driver |
|---|---|---|
| TypeScript | `AssertionError` (`node:assert`, vitest `expect`) | `NotImplemented` |
| Python | `AssertionError` | `NotImplementedError` (`NotImplementedDriverError`) |
| Java | `AssertionError` (AssertJ, JUnit) | `UnsupportedOperationException` |
| Kotlin | `AssertionError` | `NotImplementedError` |
| C# | xUnit `XunitException` / NUnit `AssertionException` | `NotImplementedException` |
| Go | `Errorf`/`Fatalf` without an error argument | `drivers.ErrNotImplemented` |
| Common Lisp | FiveAM check failure | `driver-not-implemented` |

```
"R2.E1 Uneven cents"           -> "r2e1unevencents"   starts with "r2e1", next char "u"  -> WIP
"test_r1_e12_..." vs ID R1.E1  -> "r1e12..."          next char after "r1e1" is "2"      -> not WIP
```

### TypeScript (shared helper)

```ts
// acceptance/dsl/wip.ts
import { existsSync, readFileSync } from 'node:fs';

const norm = (s: string) => s.toLowerCase().replace(/[^a-z0-9]/g, '').replace(/^test/, '');
const read = (f: string) => existsSync(f)
  ? readFileSync(f, 'utf8').split(/\r?\n/).filter((l) => l.replace(/#.*/, '').trim())
      .map((l) => ({ id: norm(l.replace(/#.*/, '').trim()), why: l.split('#')[1]?.trim() ?? '' }))
  : [];
const channel = process.env.ACCEPTANCE_DRIVER ?? '';
const wip = read('acceptance/wip.txt');
const exempt = channel ? read(`acceptance/wip-${channel}.txt`) : [];
const hit = (l: { id: string }[], n: string) => l.find((e) => n.startsWith(e.id) && !/[0-9]/.test(n.charAt(e.id.length)));

export function wipState(testName: string): { kind: 'exempt' | 'wip'; why: string } | undefined {
  const n = norm(testName);
  const e = hit(exempt, n) as { why: string } | undefined;
  if (e) return { kind: 'exempt', why: e.why };
  if (hit(wip, n)) return { kind: 'wip', why: 'not implemented yet (wip.txt)' };
}
export const xfail = process.env.ACCEPTANCE_WIP === 'xfail';
export const skipWip = process.env.ACCEPTANCE_SKIP_WIP === '1'; // legacy
```

### Vitest

Vitest decides at definition time, so wrap `test` once in the DSL module and use it in every spec:

```ts
import { AssertionError } from 'node:assert';
import { test as base } from 'vitest';
import { NotImplemented } from '../drivers/pending-driver';
import { skipWip, wipState, xfail } from './wip';

export const scenario: typeof base = ((name: string, fn: any) => {
  const s = wipState(name);
  if (s?.kind === 'exempt' || (s?.kind === 'wip' && skipWip)) return base.skip(name, fn);
  if (s?.kind === 'wip' && xfail) return base(name, async (ctx: any) => {
    try { await fn(ctx); }
    catch (e) { if (e instanceof AssertionError || e instanceof NotImplemented) return; throw e; } // only an expected failure passes
    throw new Error(`${name.split(' ')[0]} passes but is listed in wip.txt: remove it`);
  });
  return base(name, fn);
}) as any;
```

### Playwright

```ts
// automatic fixture in the DSL's test.extend
wip: [async ({}, use, testInfo) => {
  const s = wipState(testInfo.title);
  if (s?.kind === 'exempt' || (s?.kind === 'wip' && skipWip)) testInfo.skip(true, s.why);
  if (s?.kind === 'wip' && xfail) testInfo.fail(true, `${testInfo.title.split(' ')[0]} is in wip.txt`);
  await use();
}, { auto: true }],
```

Playwright inverts the result itself: an unexpected pass is reported as "Expected to fail, but passed" on that test (its title starts with the ID). `testInfo.fail` inverts **any** failure, so it cannot tell a pending-driver error from a broken setup. Keep the pending-driver `NotImplemented` error the only expected cause: the wip gate stays honest because the first real driver operation for a scenario turns the test green and the pass is reported. For stricter handling, wrap the test body like the Vitest helper instead of using `testInfo.fail`.

### Python (pytest, strict xfail)

```python
# acceptance/conftest.py
import os, re
from pathlib import Path
import pytest

def _norm(s):
    s = re.sub(r"[^a-z0-9]", "", s.lower())
    return s[4:] if s.startswith("test") else s

def _read(name):
    p = Path(__file__).parent / name
    rows = [l for l in p.read_text().splitlines() if l.split("#")[0].strip()] if p.exists() else []
    return [(_norm(l.split("#")[0]), l.partition("#")[2].strip()) for l in rows]

def _hit(rows, n):
    return next((w for i, w in rows if n.startswith(i) and not n[len(i):len(i) + 1].isdigit()), None)

_WIP = _read("wip.txt")
_CH = os.environ.get("ACCEPTANCE_DRIVER", "")
_EXEMPT = _read(f"wip-{_CH}.txt") if _CH else []

@pytest.fixture(autouse=True)
def _wip(request):
    n = _norm(request.node.name)
    why = _hit(_EXEMPT, n)
    if why is not None:
        pytest.skip(f"exempt on {_CH}: {why}")
    is_wip = any(n.startswith(i) and not n[len(i):len(i) + 1].isdigit() for i, _ in _WIP)
    if is_wip and os.environ.get("ACCEPTANCE_SKIP_WIP") == "1":  # legacy
        pytest.skip("wip (legacy skip mode)")
    if is_wip and os.environ.get("ACCEPTANCE_WIP") == "xfail":
        request.node.add_marker(pytest.mark.xfail(
            strict=True, raises=(AssertionError, NotImplementedError),
            reason=f"{request.node.name.split()[0]} passes but is listed in wip.txt: remove it"))
```

A strict xfail that passes is reported as `[XPASS(strict)]` with that reason and fails the run. Any exception outside `raises` is an ordinary failure.

### Java / Kotlin (JUnit 5)

One extension on the acceptance base class (`@ExtendWith(Wip.class)`) implementing `ExecutionCondition` and `InvocationInterceptor`. Use `getDisplayName()` so `@DisplayName("AC3.E1 ...")` and Kotlin backtick names both work.

```java
public class Wip implements ExecutionCondition, InvocationInterceptor {
  public ConditionEvaluationResult evaluateExecutionCondition(ExtensionContext c) {
    var why = WipLists.exempt(c.getDisplayName());           // wip-<channel>.txt, channel from ACCEPTANCE_DRIVER
    if (why == null && "1".equals(System.getenv("ACCEPTANCE_SKIP_WIP")) && WipLists.isWip(c.getDisplayName()))
      why = "wip (legacy skip mode)";
    return why == null ? ConditionEvaluationResult.enabled("run")
                       : ConditionEvaluationResult.disabled("exempt: " + why);
  }
  public void interceptTestMethod(Invocation<Void> inv, ReflectiveInvocationContext<Method> m, ExtensionContext c) throws Throwable {
    if (!"xfail".equals(System.getenv("ACCEPTANCE_WIP")) || !WipLists.isWip(c.getDisplayName())) { inv.proceed(); return; }
    try { inv.proceed(); }
    catch (AssertionError | UnsupportedOperationException | NotImplementedError e) { return; } // expected failure: reported as passed
    // other Throwables (TestAbortedException, OutOfMemoryError, setup errors) propagate unchanged
    throw new AssertionFailedError(WipLists.id(c.getDisplayName()) + " passes but is listed in wip.txt: remove it");
  }
}
```

`WipLists` normalizes and matches like the TypeScript helper. In Java drop `NotImplementedError` (Kotlin's `kotlin.NotImplementedError`); in Kotlin drop `UnsupportedOperationException`. `TestAbortedException` is not an `AssertionError`, so an abort stays an abort. For `@ParameterizedTest`/`@TestTemplate` also implement `interceptTestTemplateMethod`.

### C# (xUnit / NUnit)

Neither framework inverts a result natively. Run every scenario body through one DSL helper, so specs stay one line:

```csharp
public static async Task Scenario(string name, Func<Task> body) {
  var wip = Wip.State(name);                                  // reads wip.txt and wip-<ACCEPTANCE_DRIVER>.txt
  if (wip.Exempt || (wip.IsWip && Environment.GetEnvironmentVariable("ACCEPTANCE_SKIP_WIP") == "1")) {
    Skip(wip.Why); return;                                    // xUnit v3: Assert.Skip(...); NUnit: Assert.Ignore(...)
  }
  if (wip.IsWip && Environment.GetEnvironmentVariable("ACCEPTANCE_WIP") == "xfail") {
    try { await body(); }
    catch (Exception e) when (e is XunitException || e is NotImplementedException) { return; } // NUnit: AssertionException; expected failure: pass
    throw new Exception($"{wip.Id} passes but is listed in wip.txt: remove it");
  }
  await body();
}
```

Skip exceptions and every other exception propagate. xUnit v2 has no runtime skip without `Xunit.SkippableFact` (`Skip.If`); suggest it.

### Go

Tests take a small interface from the DSL (`T` with `Helper`, `Errorf`, `Fatalf`, `Name`), not `*testing.T` directly. In `dsl.Run(t, body)` (compiled and vetted):

```go
// recorder implements T: it keeps failures instead of reporting them.
type recorder struct {
	name   string
	failed bool  // an expected failure happened
	other  error // a failure that carries an error other than the pending driver's
}

func (r *recorder) Name() string { return r.name }
func (r *recorder) Helper()      {}
func (r *recorder) note(args []any) {
	r.failed = true
	for _, a := range args {
		if e, ok := a.(error); ok && !errors.Is(e, drivers.ErrNotImplemented) && r.other == nil {
			r.other = e
		}
	}
}
func (r *recorder) Errorf(_ string, a ...any) { r.note(a) }
func (r *recorder) Fatalf(_ string, a ...any) { r.note(a); runtime.Goexit() }

func Run(t *testing.T, body func(T)) {
	s := wipState(t.Name()) // wip.txt, wip-<ACCEPTANCE_DRIVER>.txt; names normalize with the leading "test" stripped
	if s.exempt { t.Skip("exempt: " + s.why) }
	if s.wip && os.Getenv("ACCEPTANCE_SKIP_WIP") == "1" { t.Skip("wip (legacy skip mode)") }
	if !s.wip || os.Getenv("ACCEPTANCE_WIP") != "xfail" { body(t); return }
	rec := &recorder{name: t.Name()}
	done := make(chan struct{})
	go func() {
		defer close(done)
		defer func() {
			if p := recover(); p != nil {
				if e, ok := p.(error); ok && errors.Is(e, drivers.ErrNotImplemented) { rec.failed = true; return }
				panic(p) // any other panic keeps its meaning
			}
		}()
		body(rec)
	}()
	<-done
	if rec.other != nil { t.Fatalf("%s fails for an unexpected reason: %v", s.id, rec.other) }
	if !rec.failed { t.Fatalf("%s passes but is listed in wip.txt: remove it", s.id) }
}
```

### Common Lisp (FiveAM)

In `define-acceptance-test` the name is known at macroexpansion. Define the body as its own test `%name` in a **separate suite that the normal run never selects** (e.g. `acceptance-bodies`, not a child of the suite the acceptance command runs), so it never runs on its own. The public test either runs `%name` normally or, for a WIP name under `ACCEPTANCE_WIP=xfail`, runs it quietly and inverts. Expected failure is a check failure (`fiveam::test-failure`) or an `unexpected-test-failure` whose condition is `driver-not-implemented`; a skip or any other condition fails the test (not verified against a live FiveAM here, so run it once with each case):

```lisp
(let* ((results (let ((fiveam:*test-dribble* (make-broadcast-stream)))
                  (fiveam:run '%name)))
       (other (find-if (lambda (r) (or (typep r 'fiveam::test-skipped)
                                       (and (typep r 'fiveam::unexpected-test-failure)
                                            (not (typep (fiveam::actual-condition r) 'driver-not-implemented)))))
                       results)))
  (fiveam:is (null other) "~a failed for an unexpected reason: ~a" 'name other)
  (fiveam:is (not (fiveam:results-status results))
             "~a passes but is listed in wip.txt: remove it" 'name))
```

`wip-p` and the exemption check (`wip-<channel>.txt`, skip with `fiveam:skip`) normalize `(symbol-name name)` the same way; `ACCEPTANCE_SKIP_WIP=1` skips a WIP name with `fiveam:skip`.
