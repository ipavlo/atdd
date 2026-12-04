#!/usr/bin/env bash
# Tests for gate.sh, trace.sh, commit-guard.sh, lib.sh. Plain bash: bash scripts/tests/run.sh
set -u
S="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
pass=0; fail=0; T=""
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
unset CLAUDE_PROJECT_DIR
TMPS=()
trap 'cd /; rm -rf "${TMPS[@]}"' EXIT

ok()   { pass=$((pass + 1)); }
bad()  { fail=$((fail + 1)); echo "FAIL: $CASE: $1"; [ -n "${OUT:-}" ] && printf '%s\n' "$OUT" | sed 's/^/    | /'; }
expect_exit() { [ "$RC" = "$1" ] && ok || bad "exit $RC, wanted $1"; }
expect_out()  { printf '%s' "$OUT" | grep -qE -- "$1" && ok || bad "output lacks /$1/"; }
expect_no_out() { printf '%s' "$OUT" | grep -qE -- "$1" && bad "output has /$1/" || ok; }

# new_repo [analysis-status]: temp git repo with 2 examples (AC1.E1, AC1.E2) and tests for both, one passing check.
new_repo() {
  T="$(mktemp -d)"; TMPS+=("$T"); cd "$T" || exit 1
  git init -q . && mkdir -p .atdd docs/acceptance acceptance
  printf '.atdd/state\n.atdd/logs/\n.atdd/receipts/\n.atdd/passed/\n.atdd/reviews/\n' > .gitignore
  printf '# Feat\nStatus: %s\n\n### C1. Cap\n**AC1. Rule**\n- **AC1.E1 first**: Given When Then\n- **AC1.E2 second**: Given When Then\n' \
    "${1:-approved 2026-12-04 by me}" > docs/acceptance/feat.md
  printf 'test AC1.E1 first\ntest AC1_E2_second\n' > acceptance/feat.test
  printf '[unit]\nunit | true\n' > .atdd/checks
  git add -A && git commit -qm init
}
gate()  { OUT="$(bash "$S/gate.sh" "$@" 2>&1)"; RC=$?; }
trace() { OUT="$(bash "$S/trace.sh" "$@" 2>&1)"; RC=$?; }
hash_now() { ( . "$S/lib.sh"; atdd_hash ); }
approve() { printf 'APPROVED\nok\n' > ".atdd/reviews/$(hash_now)"; }

CASE=stages-failfast; new_repo
printf '[static]\nlint | exit 3\n[unit]\nunit | touch ran-unit\n' > .atdd/checks
gate "AC1.E1 first"; expect_exit 2; expect_out '\[static\]'; expect_out 'FAIL  lint \(exit 3\)'
[ -f ran-unit ] && bad "later stage ran" || ok
[ -f .atdd/logs/lint.log ] && ok || bad "no log without padding"
grep -q 'lint' .atdd/logs/runs.tsv && ok || bad "runs.tsv missing"

CASE=stage-runs-all-checks; new_repo
printf '[static]\na | exit 1\nb   | exit 4\n' > .atdd/checks
gate "AC1.E1"; expect_out 'FAIL  a'; expect_out 'FAIL  b'; [ -f .atdd/logs/b.log ] && ok || bad "padded name log"

CASE=parallel; new_repo
# Barrier: each check waits up to 20s for the other to start, so it passes only when both run at once.
echo 'barrier/' >> .gitignore; mkdir -p barrier
printf '[static parallel]\na | touch barrier/a; for i in $(seq 200); do [ -f barrier/b ] && exit 0; sleep 0.1; done; exit 1\nb | touch barrier/b; for i in $(seq 200); do [ -f barrier/a ] && exit 0; sleep 0.1; done; exit 1\n' > .atdd/checks
gate "AC1.E1"; expect_out '\[static parallel\]'; expect_no_out 'FAIL'

CASE=receipt-and-fresh; new_repo
printf '[unit]\nunit | echo x >> count.log\n' > .atdd/checks; echo count.log >> .gitignore; git add -A; git commit -qm x
gate "AC1.E1"; gate "AC1.E1"; expect_out 'receipt'; [ "$(wc -l < count.log)" = 1 ] && ok || bad "check ran twice"
gate --fresh "AC1.E1"; [ "$(wc -l < count.log)" = 2 ] && ok || bad "--fresh did not rerun"

CASE=hash-change; new_repo
h1="$(hash_now)"; echo more >> acceptance/feat.test; h2="$(hash_now)"
[ "$h1" != "$h2" ] && ok || bad "hash unchanged after edit"
git checkout -q acceptance/feat.test; echo x > .atdd/state; mkdir -p .atdd/logs; echo y > .atdd/logs/a.log
[ "$(hash_now)" = "$h1" ] && ok || bad "excluded paths changed hash"
echo "hash_ignore=docs/STATE.md" > .atdd/config; git add -A; git commit -qm c; h1="$(hash_now)"; echo s > docs/STATE.md
[ "$(hash_now)" = "$h1" ] && ok || bad "hash_ignore not honored"

CASE=check-changes-tree; new_repo
printf '[unit]\nunit | echo junk > artifact.txt\n' > .atdd/checks
gate "AC1.E1"; expect_exit 2; expect_out 'working tree changed while they ran'; expect_out 'artifact.txt'

CASE=id-missing; new_repo
gate "do something"; expect_exit 2; expect_out 'names no example ID'
gate "AC9.E1 nope"; expect_exit 2; expect_out 'AC9.E1: not in any analysis'

CASE=id-in-wip; new_repo
echo "AC1.E1 # later" > acceptance/wip.txt
gate "AC1.E1"; expect_exit 2; expect_out 'wip.txt'

CASE=id-no-test; new_repo
rm acceptance/feat.test; echo 'x' > acceptance/other.txt
gate "AC1.E1"; expect_exit 2; expect_out 'no acceptance test|drifted'

CASE=draft-analysis; new_repo draft
gate "AC1.E1"; expect_exit 2; expect_out 'not approved'
printf '[unit]\nunit | true\n' > .atdd/checks; echo "require_approved_analysis=0" > .atdd/config
gate "AC1.E1"; expect_no_out 'not approved'

CASE=legacy-ids; new_repo
printf '# F\nStatus: auto-approved 2026-12-04 (unreviewed)\n- **R1.E1 old**: x\n' > docs/acceptance/feat.md
printf 'func TestR1E1_old\n' > acceptance/feat.test
gate "R1.E1 old"; expect_exit 2; expect_out 'needs an independent review'
trace; expect_exit 0

CASE=trace-drift; new_repo
echo 'test AC1.E3 orphan' >> acceptance/feat.test
trace; expect_exit 1; expect_out 'test without analysis example: ac1e3'
git checkout -q acceptance/feat.test; echo 'test AC1.E12 x' >> acceptance/feat.test
trace; expect_exit 1; expect_out 'ac1e12'
git checkout -q acceptance/feat.test; printf 'test AC1.E1 first\n' > acceptance/feat.test
trace; expect_exit 1; expect_out 'example without acceptance test: AC1.E2'
sed -i 's/^- \*\*AC1.E2 second\*\*:/- **AC1.E2 second** (not automated: manual):/' docs/acceptance/feat.md
trace; expect_exit 0

CASE=trace-ids; new_repo
printf 'test AC1.E1 first\n' > acceptance/feat.test
sed -i 's/^- \*\*AC1.E2 second\*\*:/- **AC1.E2 second** (not automated: manual):/' docs/acceptance/feat.md
trace --ids; expect_exit 0
printf '%s' "$OUT" | grep -qP '^AC1\.E1\t1\t0\tdocs/acceptance/feat\.md\tapproved$' && ok || bad "ids line E1"
printf '%s' "$OUT" | grep -qP '^AC1\.E2\t0\t1\tdocs/acceptance/feat\.md\tapproved$' && ok || bad "ids line E2"

CASE=review-flow; new_repo
gate "AC1.E1 first"; expect_exit 2; expect_out 'review key:'; expect_out "git diff $(git rev-parse HEAD^{tree}) "; expect_out 'reviewer model: opus'; expect_out 'followups.md'
grep -q 'active=ac1.e1\|active=AC1.E1' .atdd/state && ok || bad "active not recorded"
h="$(hash_now)"; printf 'CHANGES_REQUESTED\n- fix x\n' > ".atdd/reviews/$h"
gate "AC1.E1 first"; expect_exit 2; expect_out 'requested changes'; expect_out 'fix x'
echo '# touch' >> docs/acceptance/feat.md
gate "AC1.E1 first"; expect_exit 2; expect_out "previous verdict: .atdd/reviews/$h"
approve; gate "AC1.E1 first"; expect_exit 0; expect_out 'APPROVED'
h2="$(hash_now)"
[ -f ".atdd/passed/$h2" ] && ok || bad "no passed marker"
grep -q "last_approved=$h2" .atdd/state && ok || bad "last_approved not set"
grep -q '^active=' .atdd/state && bad "active not cleared" || ok

CASE=base-after-approval; new_repo
gate "AC1.E1"; approve; gate "AC1.E1"
echo '# more' >> docs/acceptance/feat.md
gate "AC1.E2"; expect_out "git diff $(grep last_approved .atdd/state | cut -d= -f2) "

CASE=commit-guard; new_repo
echo '# more' >> docs/acceptance/feat.md; git add -A
OUT="$(bash "$S/commit-guard.sh" 2>&1)"; RC=$?; expect_exit 1; expect_out 'not passed the gate'
OUT="$(ATDD_ALLOW_COMMIT=1 bash "$S/commit-guard.sh" 2>&1)"; RC=$?; expect_exit 0; expect_out 'bypassed'
gate "AC1.E1"; approve; gate "AC1.E1"; expect_exit 0
OUT="$(bash "$S/commit-guard.sh" 2>&1)"; RC=$?; expect_exit 0
echo '# changed' >> docs/acceptance/feat.md
OUT="$(bash "$S/commit-guard.sh" 2>&1)"; RC=$?; expect_exit 0   # unstaged edit: the commit still records approved content
git add -A; OUT="$(bash "$S/commit-guard.sh" 2>&1)"; RC=$?; expect_exit 1; expect_out 'staged content'
git checkout -q HEAD -- docs/acceptance/feat.md; echo '# more' >> docs/acceptance/feat.md; git add -A
OUT="$(bash "$S/commit-guard.sh" 2>&1)"; RC=$?; expect_exit 0
git reset -q -- docs/acceptance/feat.md   # partial staging: approved change left out of the commit
OUT="$(bash "$S/commit-guard.sh" 2>&1)"; RC=$?; expect_exit 1
git add -A; git commit -q --no-verify -m approved
OUT="$(git commit --allow-empty -q -m x 2>&1)"; true
rm -rf .atdd; OUT="$(bash "$S/commit-guard.sh" 2>&1)"; RC=$?; expect_exit 1; expect_out 'not passed'   # .atdd/checks still in the index
git rm -r -q --cached .atdd; OUT="$(bash "$S/commit-guard.sh" 2>&1)"; RC=$?; expect_exit 0

CASE=chore; new_repo
gate --chore "bump deps"; expect_exit 2; expect_out 'mode:           chore'
gate --chore; expect_exit 2; expect_out 'needs a reason'
approve; gate --chore "bump deps"; expect_exit 0
[ -f ".atdd/passed/$(hash_now)" ] && ok || bad "chore passed marker"

CASE=old-format-checks; new_repo
printf '# old style\nformat | true\nunit   | echo hi\n' > .atdd/checks
gate "AC1.E1"; expect_exit 2; expect_out 'PASS  format'; expect_out 'PASS  unit'; expect_out 'needs an independent review'

CASE=crlf-checks-config; new_repo
printf '[unit]\r\nunit | true\r\n' > .atdd/checks; printf 'reviewer_model=sonnet   # x\r\n' > .atdd/config
gate "AC1.E1"; expect_out 'reviewer model: sonnet'; expect_out 'PASS  unit'

CASE=no-atdd-dir; T="$(mktemp -d)"; TMPS+=("$T"); cd "$T"; git init -q .; gate "x"; expect_exit 0

CASE=results-junit; new_repo
echo "results=out/*.xml" > .atdd/config; mkdir out fx
cat > fx/r.xml <<'X'
<testsuite>
<testcase classname="suite.name" name='AC1_E1_first'/>
<testcase name="ac1.e2 second" time="1"><failure>boom</failure></testcase>
<testcase name="helper mentions AC1.E1"><failure>x</failure></testcase>
</testsuite>
X
echo stale > out/stale.xml
printf '[acceptance]\nacc | cp fx/r.xml out/r.xml\n' > .atdd/checks
echo out >> .gitignore; git add -A; git commit -qm o
gate "AC1.E1 AC1.E2"; expect_exit 2; expect_out 'AC1.E2: test case failed'; expect_no_out 'AC1.E1: '
[ -f out/stale.xml ] && bad "stale results not cleared" || ok
gate "AC1.E1"; expect_exit 2; expect_out 'needs an independent review'; expect_out 'receipt'
echo '<testsuite><testcase name="x"/></testsuite>' > fx/r.xml
gate "AC1.E1"; expect_exit 2; expect_out 'no passed test case'
printf '[acceptance]\nacc | true\n' > .atdd/checks
gate "AC1.E1"; expect_exit 2; expect_out 'matches no files'
ls .atdd/receipts | grep -q tmp && bad "partial receipt left" || ok

CASE=receipt-env; new_repo
printf '[unit]\nunit | echo x >> count.log\n' > .atdd/checks; echo count.log >> .gitignore; git add -A; git commit -qm x
gate "AC1.E1"; ACCEPTANCE_DRIVER=web gate "AC1.E1"; [ "$(wc -l < count.log)" = 2 ] && ok || bad "receipt ignored the environment"
ACCEPTANCE_DRIVER=web gate "AC1.E1"; [ "$(wc -l < count.log)" = 2 ] && ok || bad "receipt for web not reused"

CASE=check-validation; new_repo
printf '[unit]\n   \na | true\na | true\n | true\nb |   \n' > .atdd/checks
gate "AC1.E1"; expect_exit 2; expect_out 'duplicate check name'; expect_out 'empty name or command'

CASE=status-header-and-fences; new_repo
printf '\n## Notes\nStatus: draft\n```\n- **AC7.E7 example in a code block**\n```\n' >> docs/acceptance/feat.md; git add -A; git commit -qm s
gate "AC1.E1"; expect_exit 2; expect_no_out 'not approved'; expect_no_out 'AC7'
trace; expect_exit 0

CASE=duplicate-ids; new_repo
echo "- **AC1.E1 again**: x" >> docs/acceptance/feat.md
trace; expect_exit 1; expect_out 'duplicate example ID'

CASE=test-list; new_repo
printf 'test_list=printf "AC1.E1 first\\nTestAC1E2Second\\nhelper\\n"\n' > .atdd/config
echo "noise mentioning AC5.E5" > acceptance/helper.txt
trace; expect_exit 0
printf 'test_list=printf "AC1.E1 first\\n"\n' > .atdd/config
trace; expect_exit 1; expect_out 'example without acceptance test: AC1.E2'

CASE=bad-project-dir; new_repo
OUT="$(CLAUDE_PROJECT_DIR=/nonexistent/x bash "$S/gate.sh" "AC1.E1" 2>&1)"; RC=$?; expect_exit 2

CASE=review-base-and-refs; new_repo
gate "AC1.E1"; expect_out "base tree:      $(git rev-parse HEAD^{tree})"
git rev-parse -q --verify refs/atdd/review >/dev/null && ok || bad "review ref missing"
approve; gate "AC1.E1"; expect_exit 0
[ "$(git rev-parse refs/atdd/last-approved)" = "$(hash_now)" ] && ok || bad "last-approved ref missing"
CASE=unborn-head; T="$(mktemp -d)"; TMPS+=("$T"); cd "$T"; git init -q .; mkdir -p .atdd docs/acceptance acceptance
printf 'Status: approved\n- **AC1.E1 a**: x\n' > docs/acceptance/f.md; echo "AC1.E1 a" > acceptance/t; printf 'u | true\n' > .atdd/checks
gate "AC1.E1"; expect_out "base tree:      $(git hash-object -t tree /dev/null)"

CASE=checks-only; new_repo
printf '[unit]\nunit | true\n' > .atdd/checks; echo "- **AC9.E9 orphan**: x" >> docs/acceptance/feat.md
gate --checks-only; expect_exit 0; expect_out 'checks only'; expect_no_out 'review'

CASE=legacy-no-status; new_repo
sed -i '/^Status:/d' docs/acceptance/feat.md; git add -A; git commit -qm legacy
gate "AC1.E1 first"; expect_exit 2; expect_out 'needs an independent review'; expect_no_out 'not approved'
CASE=draft-blocks; new_repo "draft"
gate "AC1.E1 first"; expect_exit 2; expect_out 'not approved'

CASE=prev-verdict-only-after-changes; new_repo
gate "AC1.E1 first"; approve; gate "AC1.E1 first"; expect_exit 0
echo change >> acceptance/feat.test; gate "AC1.E2 second"; expect_exit 2; expect_no_out 'previous verdict'
printf 'CHANGES_REQUESTED\nfix\n' > ".atdd/reviews/$(hash_now)"; gate "AC1.E2 second"
echo more >> acceptance/feat.test; gate "AC1.E2 second"; expect_out 'previous verdict'

echo "passed: $pass, failed: $fail"
[ "$fail" = 0 ]
