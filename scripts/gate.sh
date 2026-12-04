#!/usr/bin/env bash
# ATDD gate (CONTRACT.md section 6). Run from the project root.
#   gate.sh "<example IDs and title>"   close a scenario
#   gate.sh --chore "<reason>"          close non-scenario work
#   gate.sh --fresh ...                 ignore the check receipt, run every check
#   gate.sh --checks-only               run the staged checks only (setup, diagnostics); closes nothing
# Exit 0 = done. Exit 2 = blocked, reason on stderr. Projects without .atdd/ are not ATDD projects: exit 0.
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$here/lib.sh"
cd "${CLAUDE_PROJECT_DIR:-$PWD}" || { echo "ATDD gate: cannot enter the project directory ${CLAUDE_PROJECT_DIR:-$PWD}." >&2; exit 2; }
[ -d .atdd ] || exit 0

mode=scenario; fresh=0; subject=""
while [ $# -gt 0 ]; do
  case "$1" in
    --fresh) fresh=1 ;;
    --chore) mode=chore ;;
    --checks-only) mode=checks; fresh=1 ;;
    *) subject="${subject:+$subject }$1" ;;
  esac
  shift
done

run_dir=""
trap '[ -n "$run_dir" ] && rm -rf "$run_dir"' EXIT
block() { printf '%s\n' "$@" >&2; exit 2; }

[ -f .atdd/checks ] || block "ATDD gate: '$subject' can't be completed yet: this project has no .atdd/checks." \
  "Run the atdd:setup skill to decide which automated checks this project needs, then run the gate again."
git rev-parse --is-inside-work-tree >/dev/null 2>&1 ||
  block "ATDD gate: this project is not a git repository; the gate needs git to identify the reviewed state (git init)."
[ "$mode" = chore ] && [ -z "$subject" ] && block "ATDD gate: --chore needs a reason: gate.sh --chore \"<reason>\"."

# --- 1. Scenario identity
ids=""
check_scenario() {
  local id n line status file na problems="" ex wip tests req
  ids="$(atdd_subject_ids "$subject")"
  [ -n "$ids" ] || block "ATDD gate: '$subject' names no example ID (like AC1.E2 or R1.E1)." \
    "A scenario is closed by its example IDs from the approved analysis. For work that is not a scenario use: gate.sh --chore \"<reason>\"."
  ex="$(atdd_examples)"; wip="$(atdd_wip_ids)"; tests="$(atdd_test_ids)"
  req="$(atdd_config require_approved_analysis 1)"
  while IFS= read -r id; do
    n="$(atdd_norm "$id")"
    line="$(printf '%s\n' "$ex" | awk -F'\t' -v n="$n" '$1 == n { print; exit }')"
    if [ -z "$line" ]; then problems="$problems  $id: not in any analysis ($(atdd_config analysis_dir docs/acceptance)); analysis first.
"; continue; fi
    na="$(printf '%s' "$line" | cut -f3)"; file="$(printf '%s' "$line" | cut -f4)"; status="$(printf '%s' "$line" | cut -f5)"
    [ "$req" = 1 ] && [ "$status" = draft ] && problems="$problems  $id: analysis $file is not approved (Status: draft).
"
    printf '%s\n' "$wip" | grep -qxF "$n" && problems="$problems  $id: still listed in wip.txt; remove it once its test passes.
"
    [ "$na" = 0 ] && ! printf '%s\n' "$tests" | grep -qxF "$n" && problems="$problems  $id: has no acceptance test (a test name starting with the ID).
"
  done <<< "$ids"
  [ -z "$problems" ] || block "ATDD gate: '$subject' can't be completed:" "${problems%$'\n'}"
  local joined; joined="$(printf '%s' "$ids" | tr '\n' ' ' | sed 's/ $//')"
  [ "$(atdd_state_get active)" = "$joined" ] || atdd_state_set active_since "$(date +%Y-%m-%dT%H:%M:%S)"
  atdd_state_set active "$joined"
}
[ "$mode" = scenario ] && check_scenario

# --- 2. Traceability
if [ "$mode" != checks ] && ! drift="$(bash "$here/trace.sh")"; then
  block "ATDD gate: analysis and acceptance tests have drifted apart:" "$drift"
fi

# --- 3. Checks
hash="$(atdd_hash)"
[ -n "$hash" ] || block "ATDD gate: could not compute the content hash (is git working?)."
mkdir -p .atdd/logs .atdd/receipts .atdd/passed .atdd/reviews
summary=""
say() { summary="$summary$1
"; }

tmo="$(atdd_timeout_cmd)"
check_timeout="$(atdd_config check_timeout 1800)"
ck_name=(); ck_cmd=(); ck_log=(); ck_stage=(); stg_name=(); stg_par=()
bad_lines=""

parse_checks() {
  local line head stage=-1 name cmd w par label
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    case "$line" in ''|'#'*|[[:space:]]*'#'*) continue ;; esac
    [ -z "$(printf '%s' "$line" | tr -d '[:space:]')" ] && continue
    case "$line" in
      '['*']')
        head="${line#\[}"; head="${head%\]}"; par=0; label=""
        for w in $head; do if [ "$w" = parallel ]; then par=1; else label="${label:+$label }$w"; fi; done
        stage=$((stage + 1)); stg_name[$stage]="${label:-stage$stage}"; stg_par[$stage]=$par; continue ;;
    esac
    case "$line" in *'|'*) ;; *) bad_lines="$bad_lines  $line
"; continue ;; esac
    name="${line%%|*}"; cmd="${line#*|}"
    name="$(printf '%s' "$name" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')"
    cmd="$(printf '%s' "$cmd" | sed 's/^[[:space:]]*//')"
    if [ -z "$name" ] || [ -z "$(printf '%s' "$cmd" | tr -d '[:space:]')" ]; then bad_lines="$bad_lines  $line (empty name or command)
"; continue; fi
    for w in "${ck_name[@]+"${ck_name[@]}"}"; do
      [ "$(printf '%s' "$w" | tr -c 'A-Za-z0-9._-' '_')" = "$(printf '%s' "$name" | tr -c 'A-Za-z0-9._-' '_')" ] &&
        bad_lines="$bad_lines  $line (duplicate check name '$name')
"
    done
    if [ "$stage" -lt 0 ]; then stage=0; stg_name[0]="checks"; stg_par[0]=0; fi
    ck_name+=("$name"); ck_cmd+=("$cmd"); ck_stage+=("$stage")
    ck_log+=(".atdd/logs/$(printf '%s' "$name" | tr -c 'A-Za-z0-9._-' '_').log")
  done < .atdd/checks
}

run_one() {
  local i=$1 s code
  s=$(date +%s)
  if [ -n "$tmo" ]; then "$tmo" "$check_timeout" bash -c "${ck_cmd[$i]}" >"${ck_log[$i]}" 2>&1 </dev/null
  else bash -c "${ck_cmd[$i]}" >"${ck_log[$i]}" 2>&1 </dev/null; fi
  code=$?
  printf '%s %s\n' "$code" "$(( $(date +%s) - s ))" > "$run_dir/$i"
}

run_stage() {
  local s=$1 i failed=0 code secs tails=""
  local idx=()
  for i in "${!ck_name[@]}"; do [ "${ck_stage[$i]}" = "$s" ] && idx+=("$i"); done
  [ "${#idx[@]}" -gt 0 ] || return 0
  if [ "${stg_par[$s]}" = 1 ]; then
    say "[${stg_name[$s]} parallel]"
    for i in "${idx[@]}"; do run_one "$i" & done; wait
  else
    say "[${stg_name[$s]}]"
    for i in "${idx[@]}"; do run_one "$i"; done
  fi
  for i in "${idx[@]}"; do
    code=1; secs=0; [ -f "$run_dir/$i" ] && read -r code secs < "$run_dir/$i"
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$(date +%Y-%m-%dT%H:%M:%S)" "$run_id" "$hash" "${ck_name[$i]}" "$code" "$secs" >> .atdd/logs/runs.tsv
    if [ "$code" = 0 ]; then say "  PASS  ${ck_name[$i]} (${secs}s)"
    else
      failed=1
      if [ "$code" = 124 ] && [ -n "$tmo" ]; then say "  FAIL  ${ck_name[$i]} (timeout after ${check_timeout}s) -> ${ck_log[$i]}"
      else say "  FAIL  ${ck_name[$i]} (exit $code) -> ${ck_log[$i]}"; fi
      tails="$tails
----- ${ck_name[$i]}: ${ck_cmd[$i]} (last 30 lines) -----
$(tail -n 30 "${ck_log[$i]}")"
    fi
  done
  if [ "$failed" = 1 ]; then
    block "ATDD gate: '$subject' can't be completed: a check failed in stage [${stg_name[$s]}]." "${summary%$'\n'}" "$tails" "" \
      "Fix the failures (never weaken or remove checks), then run the gate again."
  fi
}

run_checks() {
  local before after changed s run_id
  run_id="$(date +%s)-$$"; run_dir=".atdd/logs/.run-$run_id"; mkdir -p "$run_dir"
  parse_checks
  [ -z "$bad_lines" ] || block "ATDD gate: malformed lines in .atdd/checks (expected 'name | command'):" "${bad_lines%$'\n'}"
  [ "${#ck_name[@]}" -gt 0 ] || block "ATDD gate: .atdd/checks lists no checks. Run the atdd:setup skill."
  before="$(atdd_worktree_state)"
  [ -n "$tmo" ] || say "  (no timeout program: install coreutils for per-check timeouts)"
  clear_results
  for s in "${!stg_name[@]}"; do run_stage "$s"; done
  if [ "$(atdd_hash)" != "$hash" ]; then
    after="$(atdd_worktree_state)"
    changed="$(diff <(printf '%s\n' "$before") <(printf '%s\n' "$after") | sed -n 's/^> /  /p')"
    block "ATDD gate: all checks passed, but the working tree changed while they ran:" "${changed:-  (file contents changed)}" "" \
      "Build/test artifacts belong in .gitignore; checks must be read-only (prettier --check, ruff format --check);" \
      "don't edit files while the gate runs. Then run the gate again."
  fi
  local res; res="$(collect_results)" || exit 2
  printf '%s\n' "$res" > "$receipt"
}

# --- Results (JUnit XML, optional): per test case "<norm ID>\tpass|bad", written into the receipt.
results_files() { local g; g="$(atdd_config results '')"; [ -n "$g" ] && compgen -G "$g"; return 0; }
clear_results() { local f; results_files | while IFS= read -r f; do [ -f "$f" ] && rm -f "$f"; done; return 0; }
collect_results() {
  local files f
  [ -n "$(atdd_config results '')" ] || return 0
  files="$(results_files)"
  [ -n "$files" ] || block "ATDD gate: results='$(atdd_config results '')' matches no files after the checks ran; the acceptance check must write JUnit XML there."
  while IFS= read -r f; do
    tr '\r\n' '  ' < "$f" | awk '{
      n = split($0, part, /<testcase[ \t\/>]/)
      for (i = 2; i <= n; i++) {
        head = " " substr(part[i], 1, index(part[i], ">"))
        if (!match(head, /[ \t]name="[^"]*"/) && !match(head, /[ \t]name='"'"'[^'"'"']*'"'"'/)) continue
        nm = tolower(substr(head, RSTART + 7, RLENGTH - 8)); gsub(/[^a-z0-9]/, "", nm); sub(/^test/, "", nm)
        if (!match(nm, /^(ac|r)[0-9]+e[0-9]+/)) continue
        id = substr(nm, 1, RLENGTH)
        if (head ~ /\/>$/) { print id "\tpass"; continue }
        body = part[i]; e = index(body, "</testcase>"); if (e) body = substr(body, 1, e)
        print id "\t" ((body ~ /<(failure|error|skipped)/) ? "bad" : "pass")
      }
    }'
  done <<< "$files" | sort -u
}
verify_results() {
  local id n problems=""
  [ -n "$(atdd_config results '')" ] && [ "$mode" = scenario ] || return 0
  while IFS= read -r id; do
    n="$(atdd_norm "$id")"
    if grep -qx "$n	bad" "$receipt"; then problems="$problems  $id: test case failed or was skipped in the results.
"
    elif ! grep -qx "$n	pass" "$receipt"; then problems="$problems  $id: no passed test case in the results.
"; fi
  done <<< "$ids"
  [ -z "$problems" ] || block "ATDD gate: checks passed, but the results do not show every scenario passing:" "${problems%$'\n'}"
}

# The receipt binds a check pass to the content hash and to the environment listed in receipt_env.
fp="$(for v in $(atdd_config receipt_env 'ACCEPTANCE_DRIVER ACCEPTANCE_TARGET_URL'); do printf '%s=%s\n' "$v" "${!v:-}"; done | git hash-object --stdin | cut -c1-12)"
receipt=".atdd/receipts/$hash-$fp"
if [ "$fresh" = 0 ] && [ -f "$receipt" ]; then
  say "checks: receipt for this content and environment, skipped (--fresh to rerun)"
else
  run_checks
fi

if [ "$mode" = checks ]; then printf '%s' "$summary"; echo "ATDD gate: all checks passed (checks only; nothing was closed)."; exit 0; fi
verify_results

# --- 5. Review. Nothing may change between the hash and the verdict.
[ "$(atdd_hash)" = "$hash" ] || block "ATDD gate: files changed while the gate ran; run it again on a stable working tree."
record=".atdd/reviews/$hash"
if [ -f "$record" ]; then
  verdict="$(head -n 1 "$record" | tr -d '\r')"
  if [ "$verdict" = "APPROVED" ]; then
    printf '%s\t%s\n' "$(date +%Y-%m-%dT%H:%M:%S)" "$subject" > ".atdd/passed/$hash"
    git update-ref refs/atdd/last-approved "$hash" 2>/dev/null
    atdd_state_set last_approved "$hash"; atdd_state_set last_review "$hash"
    if [ "$mode" = scenario ]; then atdd_state_clear active; atdd_state_clear active_since; fi
    printf '%s' "$summary"
    echo "ATDD gate: APPROVED '$subject' ($hash). Stage everything and commit: the commit guard checks the staged content."
    exit 0
  fi
  atdd_state_set last_review "$hash"
  block "ATDD gate: checks passed, but the reviewer requested changes for this exact state of the code:" "$(tr -d '\r' < "$record")" "" \
    "Address the findings, then run the gate again; a fresh review will be requested."
fi

# Review base: the last approved tree if git still has it, else HEAD's tree (the empty tree before the first commit).
base="$(atdd_state_get last_approved)"
if [ -z "$base" ] || ! git cat-file -e "$base^{tree}" 2>/dev/null; then base="$(atdd_tree HEAD)"; fi
git update-ref refs/atdd/review "$hash" 2>/dev/null
prev="$(atdd_state_get last_review)"
msg=("ATDD gate: checks passed:" "${summary%$'\n'}" "" "'$subject' needs an independent review. Spawn atdd:reviewer with this whole request:"
     "  subject:        $subject" "  mode:           $mode" "  review key:     $hash" "  reviewer model: $(atdd_config reviewer_model opus)"
     "  base tree:      $base" "  diff command:   git diff $base $hash")
[ -n "$prev" ] && [ "$prev" != "$hash" ] && [ -f ".atdd/reviews/$prev" ] &&
  [ "$(head -n 1 ".atdd/reviews/$prev" | tr -d '\r')" = CHANGES_REQUESTED ] && msg+=("  previous verdict: .atdd/reviews/$prev (re-review: check its findings were fixed)")
msg+=("The reviewer writes its verdict to $record; non-blocking findings go to .atdd/followups.md."
      "Don't write that file yourself and don't change any files before running the gate again.")
block "${msg[@]}"
