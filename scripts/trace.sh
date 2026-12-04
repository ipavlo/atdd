#!/usr/bin/env bash
# Two-way traceability between analysis examples and acceptance tests (CONTRACT section 6.2).
#   trace.sh          prints drift, exit 1 if any
#   trace.sh --ids    per example: <ID>\t<has_test 0/1>\t<not_automated 0/1>\t<analysis file>\t<status>
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$here/lib.sh"
cd "${CLAUDE_PROJECT_DIR:-$PWD}" || { echo "trace: cannot enter the project directory" >&2; exit 2; }

examples="$(atdd_examples)"
refs="$(atdd_test_refs)"
tests="$(printf '%s\n' "$refs" | cut -f1 | sort -u)"

if [ "${1:-}" = "--ids" ]; then
  printf '%s\n' "$examples" | while IFS=$'\t' read -r norm id na file status; do
    [ -n "$norm" ] || continue
    has=0; printf '%s\n' "$tests" | grep -qxF "$norm" && has=1
    printf '%s\t%s\t%s\t%s\t%s\n' "$id" "$has" "$na" "$file" "$status"
  done
  exit 0
fi

drift=0
# Duplicate example IDs.
dups="$(printf '%s\n' "$examples" | cut -f2 | grep -v '^$' | sort | uniq -d)"
for d in $dups; do echo "duplicate example ID in the analyses: $d: give each example its own ID"; drift=1; done
# Tests without an example.
while IFS=$'\t' read -r norm file; do
  [ -n "$norm" ] || continue
  if ! printf '%s\n' "$examples" | cut -f1 | grep -qxF "$norm"; then
    echo "test without analysis example: $norm (in $file): add the example to the analysis first"; drift=1
  fi
done <<< "$refs"
# Examples without a test.
while IFS=$'\t' read -r norm id na file status; do
  [ -n "$norm" ] || continue
  if [ "$na" = 0 ] && ! printf '%s\n' "$tests" | grep -qxF "$norm"; then
    echo "example without acceptance test: $id (in $file): write the test, or mark it '(not automated: <reason>)'"; drift=1
  fi
done <<< "$examples"
exit $drift
