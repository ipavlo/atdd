#!/usr/bin/env bash
# Tests for scripts/progress.sh. Run: bash scripts/tests/progress_test.sh
set -u
here="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/scripts" "$tmp/proj/docs/acceptance" "$tmp/proj/acceptance" "$tmp/proj/.atdd"
cp "$here/progress.sh" "$tmp/scripts/"
cat > "$tmp/scripts/trace.sh" <<'STUB'
#!/usr/bin/env bash
printf 'AC1.E1\t1\t0\tdocs/acceptance/shop.md\tapproved 2026-12-04 by po\n'
printf 'AC1.E2\t1\t0\tdocs/acceptance/shop.md\tapproved 2026-12-04 by po\n'
printf 'AC1.E3\t0\t0\tdocs/acceptance/shop.md\tapproved 2026-12-04 by po\n'
printf 'AC2.E1\t1\t0\tdocs/acceptance/shop.md\tapproved 2026-12-04 by po\n'
printf 'AC2.E2\t1\t0\tdocs/acceptance/shop.md\tapproved 2026-12-04 by po\n'
printf 'AC2.E3\t0\t1\tdocs/acceptance/shop.md\tapproved 2026-12-04 by po\n'
printf 'R1.E1\t1\t0\tdocs/acceptance/old.md\tdraft\n'
STUB
cd "$tmp/proj" || exit 1
printf 'Status: approved 2026-12-04 by po\r\n# Shop\r\n### C1. Sign in\r\n- **AC1.E1 Signed in**: Given\r\n- **AC1.E2 Active one** x\r\n- **AC1.E3 No test yet**\r\n### C2. Buy\r\n- **AC2.E1 Cart** (assumes A1)\r\n- **AC2.E2 Web only**\r\n- **AC2.E3 Manual**\r\n## Open questions and assumptions\r\n- **A1** [open] guess\r\n' > docs/acceptance/shop.md
printf 'Status: draft\n# Old\n### C1. Legacy\n- **R1.E1 Legacy done**\n' > docs/acceptance/old.md
printf 'AC2.E1\n' > acceptance/wip.txt
printf 'AC2.E2 # web cannot\n' > acceptance/wip-cli.txt
printf 'active=AC1.E2\n' > .atdd/state

fail=0
check() { # name, haystack, needle
  if printf '%s' "$2" | grep -qF -- "$3"; then echo "ok   $1"; else echo "FAIL $1: missing '$3'"; fail=1; fi
}
out="$(bash "$tmp/scripts/progress.sh")"; [ -n "${DEBUG:-}" ] && echo "$out"
check header "$out" "== docs/acceptance/shop.md  approved 2026-12-04 by po  1/6"
check done "$out" "[x] AC1.E1 Signed in"
check active "$out" "[~] AC1.E2 Active one"
check notest "$out" "[!] AC1.E3 No test yet"
check open_assumes "$out" "[ ] AC2.E1 Cart (assumes open A1)"
check exempt "$out" "[-] AC2.E2 Web only (exempt: cli)"
check notauto "$out" "[n] AC2.E3 Manual"
check collapsed "$out" "== docs/acceptance/old.md  draft  1/1"
check no_expand_old "$(printf '%s' "$out" | grep -c 'Legacy done')" "0"
check footer "$out" "Done: 2 of 7 · active: AC1.E2 · open: 1 · no test: 1 · open assumptions: 1 · unapproved analyses: 1"
check all "$(bash "$tmp/scripts/progress.sh" --all)" "[x] R1.E1 Legacy done"
check filter_id "$(bash "$tmp/scripts/progress.sh" ac2)" "[n] AC2.E3 Manual"
check filter_cap "$(bash "$tmp/scripts/progress.sh" LEGACY)" "[x] R1.E1 Legacy done"
check filter_file "$(bash "$tmp/scripts/progress.sh" old)" "[x] R1.E1 Legacy done"
f="$(bash "$tmp/scripts/progress.sh" ac2)"
check filter_excludes "$(printf '%s' "$f" | grep -c 'AC1.E1')" "0"
# fallback: no trace.sh -> everything has a test
rm "$tmp/scripts/trace.sh"
out="$(bash "$tmp/scripts/progress.sh")"; [ -n "${DEBUG:-}" ] && echo "$out"
check fallback "$out" "[x] AC1.E3 No test yet"
# collapse when everything is finished
: > acceptance/wip.txt; : > .atdd/state
out="$(bash "$tmp/scripts/progress.sh")"; [ -n "${DEBUG:-}" ] && echo "$out"
check open_assumption_keeps_expanded "$out" "(assumes open A1)"
sed -i 's/\[open\] guess/[confirmed] guess/' docs/acceptance/shop.md
out="$(bash "$tmp/scripts/progress.sh")"; [ -n "${DEBUG:-}" ] && echo "$out"
check collapse_all "$(printf '%s' "$out" | grep -c '^  \[')" "0"
check footer2 "$out" "active: none · open: 0"
exit $fail
