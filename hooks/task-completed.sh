#!/usr/bin/env bash
# ATDD task-close gate (TaskCompleted hook).
#
# Blocks a task from being marked completed (exit 2, reason on stderr) until:
#   1. every check listed in .atdd/checks passes, and
#   2. the atdd:reviewer agent has approved the current state of the working tree.
#
# Projects without an .atdd/ directory are not ATDD projects: the gate does nothing.
# Requires git and bash (on Windows: Git for Windows, whose Git Bash Claude Code uses for hooks).

set -u

project="${CLAUDE_PROJECT_DIR:-$PWD}"
cd "$project" || exit 0
[ -d .atdd ] || exit 0

input="$(cat 2>/dev/null || true)"
subject="$(printf '%s' "$input" | sed -n 's/.*"task_subject"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
subject="${subject:-this task}"

block() {
  printf '%s\n' "$@" >&2
  exit 2
}

if [ ! -f .atdd/checks ]; then
  block "ATDD gate: '$subject' can't be completed yet: this project has no .atdd/checks." \
        "Run the atdd:setup skill to decide which automated checks this project needs, then complete the task again."
fi

# --- Hash of the working tree (tracked + untracked, honoring .gitignore), taken before checks run,
# --- so build/test artifacts the checks produce can't invalidate a review.
is_git=false
git rev-parse --is-inside-work-tree >/dev/null 2>&1 && is_git=true

# Hash of the working tree: tracked + untracked files, honoring .gitignore, excluding the gate's own files.
tree_hash() {
  local tmp hash
  tmp="$(mktemp 2>/dev/null || echo ".atdd/.tmp-index.$$")"
  cp "$(git rev-parse --git-path index)" "$tmp" 2>/dev/null || rm -f "$tmp"
  if GIT_INDEX_FILE="$tmp" git add -A >/dev/null 2>&1 &&
     GIT_INDEX_FILE="$tmp" git rm -r -q --cached --ignore-unmatch -- .atdd/reviews .atdd/logs >/dev/null 2>&1; then
    hash="$(GIT_INDEX_FILE="$tmp" git write-tree 2>/dev/null)"
  fi
  rm -f "$tmp"
  printf '%s' "${hash:-}"
}

worktree_state() {
  git status --porcelain --untracked-files=all 2>/dev/null | grep -vE '^.. "?\.atdd/(reviews|logs)/' || true
}

tree_hash_before=""
state_before=""
if $is_git; then
  tree_hash_before="$(tree_hash)"
  state_before="$(worktree_state)"
fi

# --- 1. Automated checks. Format: one check per line, "name | command"; blank lines and # comments ignored.
mkdir -p .atdd/logs
failed=()
summary=()
while IFS= read -r line || [ -n "$line" ]; do
  line="${line%$'\r'}"
  case "$line" in ''|'#'*) continue ;; esac
  case "$line" in *' | '*) ;; *) failed+=("(malformed line in .atdd/checks: $line)"); continue ;; esac
  name="${line%% | *}"
  cmd="${line#* | }"
  log=".atdd/logs/$(printf '%s' "$name" | tr -c 'A-Za-z0-9._-' '_').log"
  start=$(date +%s)
  if bash -c "$cmd" >"$log" 2>&1 </dev/null; then
    summary+=("  PASS  $name ($(( $(date +%s) - start ))s)")
  else
    code=$?
    summary+=("  FAIL  $name (exit $code) -> $log")
    failed+=("$name")
    {
      printf '\n----- %s: %s (exit %s), last 40 lines of %s -----\n' "$name" "$cmd" "$code" "$log"
      tail -n 40 "$log"
    } >>.atdd/logs/_failures.txt
  fi
done < .atdd/checks

if [ "${#failed[@]}" -gt 0 ]; then
  details="$(cat .atdd/logs/_failures.txt 2>/dev/null)"
  rm -f .atdd/logs/_failures.txt
  block "ATDD gate: '$subject' can't be completed: ${#failed[@]} check(s) failed." \
        "${summary[@]}" \
        "$details" \
        "" \
        "Fix the failures (don't weaken or remove checks), then mark the task completed again."
fi
rm -f .atdd/logs/_failures.txt

# --- Checks must not change the working tree, or no review could ever match the code state.
if $is_git; then
  state_after="$(worktree_state)"
  if [ "$state_after" != "$state_before" ]; then
    changed="$(diff <(printf '%s\n' "$state_before") <(printf '%s\n' "$state_after") | sed -n 's/^> /  /p')"
    block "ATDD gate: all checks passed, but running them changed the working tree:" \
          "$changed" \
          "" \
          "These are build/test artifacts (caches, reports, coverage) or files a check rewrote (e.g. a formatter not in check mode)." \
          "Add artifacts to .gitignore, and make checks read-only (e.g. 'prettier --check', 'ruff format --check'). Then complete the task again."
  fi
fi
tree_hash="$tree_hash_before"

# --- 2. Independent review of exactly this tree state.
if [ -z "$tree_hash" ]; then
  block "ATDD gate: checks passed, but the review step needs a git repository to identify the reviewed state." \
        "Initialise git (git init), then complete the task again."
fi

record=".atdd/reviews/$tree_hash"
if [ -f "$record" ]; then
  verdict="$(head -n 1 "$record" | tr -d '\r')"
  if [ "$verdict" = "APPROVED" ]; then
    exit 0
  fi
  block "ATDD gate: checks passed, but the reviewer requested changes for this exact state of the code:" \
        "$(cat "$record")" \
        "" \
        "Address the findings, then complete the task again. The code will have changed, so a fresh review will be requested."
fi

block "ATDD gate: all checks passed:" \
      "${summary[@]}" \
      "" \
      "Before '$subject' can be completed, it needs an independent review of the current code state." \
      "Spawn the atdd:reviewer agent with: the task subject and description, the scenario IDs it covers, and this review key: $tree_hash" \
      "The reviewer writes its verdict to $record. Don't write or edit that file yourself, and don't change any files between the review and completing the task." \
      "If the reviewer approves, mark the task completed again. If it requests changes, fix them first."
