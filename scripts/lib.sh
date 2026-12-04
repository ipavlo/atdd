#!/usr/bin/env bash
# Shared helpers for the ATDD scripts (gate, trace, commit guard, progress). Source it; run from the project root.
# Spec: CONTRACT.md sections 3, 5, 7.

# Case-insensitive ERE for an example ID with any separator (AC1.E2, AC1_E2, TestAC1E2, R1.E1).
ATDD_ID_RE='(^|[^a-z0-9])(test)?(ac|r)[0-9]+[._-]?e[0-9]+'

# atdd_config <key> <default>: value from .atdd/config (key=value, # comments, CRLF ok); default if unset/empty.
atdd_config() {
  local v=""
  if [ -f .atdd/config ]; then
    v="$(tr -d '\r' < .atdd/config | sed -n "s/^[[:space:]]*$1[[:space:]]*=//p" | tail -n 1 |
         sed 's/[[:space:]][[:space:]]*#.*$//; s/^[[:space:]]*//; s/[[:space:]]*$//')"
  fi
  printf '%s' "${v:-$2}"
}

# atdd_norm <text>: lowercase, letters and digits only, leading "test" stripped.
atdd_norm() { printf '%s' "$1" | tr 'A-Z' 'a-z' | tr -cd 'a-z0-9' | sed 's/^test//'; }

# atdd_subject_ids <text>: example IDs found in a text, as written (one per line, unique).
atdd_subject_ids() {
  printf '%s\n' "$1" | grep -oiE "$ATDD_ID_RE" | sed 's/^[^A-Za-z]*//; s/^[Tt][Ee][Ss][Tt]//' | awk '!s[tolower($0)]++'
}

# atdd_wip_ids: normalized IDs listed in wip.txt (acceptance/wip.txt and wip.txt in acceptance_dirs).
atdd_wip_ids() {
  local d f
  for f in acceptance/wip.txt $(for d in $(atdd_config acceptance_dirs acceptance); do echo "$d/wip.txt"; done) $(find $(atdd_config acceptance_dirs acceptance) -name wip.txt 2>/dev/null); do
    [ -f "$f" ] && printf '%s\n' "$f"
  done | sort -u | while IFS= read -r f; do
    tr -d '\r' < "$f" | sed 's/#.*//' | tr 'A-Z' 'a-z' | tr -cd 'a-z0-9\n' | sed 's/^test//'
  done | grep -v '^$' | sort -u
}

# State file (.atdd/state, key=value).
atdd_state_get() { [ -f .atdd/state ] && tr -d '\r' < .atdd/state | sed -n "s/^$1=//p" | tail -n 1; return 0; }
atdd_state_clear() {
  [ -f .atdd/state ] || return 0
  grep -v "^$1=" .atdd/state > ".atdd/state.tmp.$$"; mv ".atdd/state.tmp.$$" .atdd/state
}
atdd_state_set() {
  mkdir -p .atdd
  { [ -f .atdd/state ] && grep -v "^$1=" .atdd/state; printf '%s=%s\n' "$1" "$2"; } > ".atdd/state.tmp.$$"
  mv ".atdd/state.tmp.$$" .atdd/state
}

# atdd_analysis_files: analysis documents (analysis_dir/*.md).
atdd_analysis_files() {
  local f
  for f in "$(atdd_config analysis_dir docs/acceptance)"/*.md; do [ -f "$f" ] && printf '%s\n' "$f"; done
  return 0
}

# atdd_examples: one line per analysis example: <norm>\t<ID>\t<not_automated 0/1>\t<file>\t<status>
# status: draft | approved | auto-approved | unset (from the "Status:" line in the header, before the first ## heading).
# Lines inside fenced code blocks are ignored.
atdd_examples() {
  local f
  atdd_analysis_files | while IFS= read -r f; do
    tr -d '\r' < "$f" | awk -v file="$f" '
      BEGIN { status = "unset"; n = 0; header = 1; fence = 0 }
      /^[ \t]*(```|~~~)/ { fence = !fence; next }
      fence { next }
      /^##/ { header = 0 }
      header && /^[Ss]tatus:/ {
        s = tolower($0); sub(/^status:[ \t]*/, "", s)
        if (s ~ /^auto-approved/) status = "auto-approved"; else if (s ~ /^approved/) status = "approved"; else status = "draft"
      }
      /^[ \t]*- \*\*(AC|R)[0-9]+\.E[0-9]+/ {
        match($0, /(AC|R)[0-9]+\.E[0-9]+/); id = substr($0, RSTART, RLENGTH)
        n++; ids[n] = id; na[n] = (tolower($0) ~ /\(not automated:/) ? 1 : 0
      }
      END { for (i = 1; i <= n; i++) { k = tolower(ids[i]); gsub(/[^a-z0-9]/, "", k); printf "%s\t%s\t%s\t%s\t%s\n", k, ids[i], na[i], file, status } }'
  done
}

# atdd_test_refs: IDs of acceptance tests: <norm>\t<source>.
# With test_list set (a command printing registered test names, one per line): names that start with an ID.
# Otherwise: ID mentions in acceptance_dirs files (wip*.txt excluded); point acceptance_dirs at spec files only.
atdd_test_refs() {
  local dirs d list
  list="$(atdd_config test_list '')"
  if [ -n "$list" ]; then
    bash -c "$list" 2>/dev/null | tr -d '\r' | while IFS= read -r name; do
      n="$(atdd_norm "$name")"
      printf '%s\n' "$n" | grep -oE '^(ac|r)[0-9]+e[0-9]+' | while IFS= read -r id; do printf '%s\ttest_list\n' "$id"; done
    done | sort -u
    return 0
  fi
  dirs=""
  for d in $(atdd_config acceptance_dirs acceptance); do [ -d "$d" ] && dirs="$dirs $d"; done
  [ -n "$dirs" ] || return 0
  # shellcheck disable=SC2086
  grep -rIoiE -H --exclude='wip*.txt' --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=bin --exclude-dir=obj \
    --exclude-dir=__pycache__ --exclude-dir=target "$ATDD_ID_RE" $dirs 2>/dev/null |
  awk '{ i = index($0, ":"); f = substr($0, 1, i - 1); m = tolower(substr($0, i + 1)); gsub(/[^a-z0-9]/, "", m); sub(/^test/, "", m); print m "\t" f }' |
  sort -u
}

# atdd_test_ids: normalized IDs that have an acceptance test (unique).
atdd_test_ids() { atdd_test_refs | cut -f1 | sort -u; }

# atdd_hash: content hash (CONTRACT section 7): tree of tracked + untracked non-ignored files minus gate-owned paths.
# Limits: files flagged assume-unchanged/skip-worktree keep their indexed content, and a submodule counts by its
# recorded commit, not its dirty files. Don't use those flags on files the checks read.
atdd_hash() { _atdd_tree "$(git rev-parse --git-path index)" add; }

# atdd_hash_index: the same hash for the index a commit is about to record (GIT_INDEX_FILE during a hook).
atdd_hash_index() { _atdd_tree "${GIT_INDEX_FILE:-$(git rev-parse --git-path index)}" ""; }

_atdd_tree() {
  local tmp hash="" ign=()
  tmp="$(mktemp 2>/dev/null)" || tmp=".atdd/.tmp-index.$$"
  cp "$1" "$tmp" 2>/dev/null || rm -f "$tmp"
  read -ra ign <<< ".atdd/reviews .atdd/logs .atdd/receipts .atdd/passed .atdd/state .atdd/followups.md .atdd/review-checklist.md $(atdd_config hash_ignore '')"
  if { [ -z "$2" ] || GIT_INDEX_FILE="$tmp" git add -A >/dev/null 2>&1; } &&
     GIT_INDEX_FILE="$tmp" git rm -r -q --cached --ignore-unmatch -- "${ign[@]}" >/dev/null 2>&1; then
    hash="$(GIT_INDEX_FILE="$tmp" git write-tree 2>/dev/null)"
  fi
  rm -f "$tmp"
  printf '%s' "$hash"
}

# atdd_tree <rev-or-tree>: a tree id for a commit/tree, or the empty tree when it can't be resolved (unborn HEAD).
atdd_tree() {
  git rev-parse -q --verify "$1^{tree}" 2>/dev/null || git hash-object -t tree /dev/null
}

# atdd_timeout_cmd: a timeout program (GNU timeout, or gtimeout on macOS), empty if none.
atdd_timeout_cmd() { command -v timeout 2>/dev/null || command -v gtimeout 2>/dev/null || true; }

# atdd_worktree_state: porcelain status without gate-owned paths (used to name files a check changed).
atdd_worktree_state() {
  git status --porcelain --untracked-files=all 2>/dev/null |
    grep -vE '^.. "?\.atdd/(reviews|logs|receipts|passed|state|followups\.md|review-checklist\.md)' || true
}
