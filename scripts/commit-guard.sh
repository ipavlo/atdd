#!/usr/bin/env bash
# Git pre-commit hook body: blocks a commit unless the gate approved this exact content (.atdd/passed/<hash>).
# Bypass: ATDD_ALLOW_COMMIT=1 git commit ...
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$here/lib.sh"
root="$(git rev-parse --show-toplevel 2>/dev/null)" || exit 0
cd "$root" || exit 0
# An ATDD project: .atdd/ in the working tree or .atdd/checks in the index being committed.
[ -d .atdd ] || git cat-file -e ":.atdd/checks" 2>/dev/null || exit 0

if [ "${ATDD_ALLOW_COMMIT:-}" = 1 ]; then
  echo "ATDD commit guard: bypassed (ATDD_ALLOW_COMMIT=1); this state has not passed the gate." >&2
  exit 0
fi
hash="$(atdd_hash_index)"   # what this commit records, not the working tree
[ -n "$hash" ] && [ -f ".atdd/passed/$hash" ] && exit 0
{
  echo "ATDD commit guard: the staged content has not passed the gate (no .atdd/passed/${hash:-<hash>})."
  echo "Commit exactly the state the gate approved: stage all of it (git add -A), nothing more or less."
  echo "Run scripts/gate.sh \"<IDs and title>\" (or --chore \"<reason>\") until it exits 0, without changing files afterwards."
  echo "Emergency bypass: ATDD_ALLOW_COMMIT=1 git commit ..."
} >&2
exit 1
