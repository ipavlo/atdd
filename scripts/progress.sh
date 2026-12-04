#!/usr/bin/env bash
# ATDD progress: every example in the analyses, with its real state.
#   [x] done    has a test, not in wip.txt, not exempt
#   [~] active  the scenario in progress (.atdd/state active=)
#   [ ] open    listed in acceptance/wip.txt
#   [!] no test not in WIP, no test found (not "not automated")
#   [-] exempt  listed in acceptance/wip-<channel>.txt (channel shown)
#   [n] not automated  the analysis says so
# Usage: bash scripts/progress.sh [--all] [filter]   (run from the project root)
#   filter: analysis file name, capability title or example-ID prefix (case-insensitive)
#   Finished analyses collapse to one line unless --all or a filter is given.

set -u
shopt -s nullglob
show_all=0; filter=""
for arg in "$@"; do
  case "$arg" in --all) show_all=1 ;; *) filter="$arg" ;; esac
done
lc() { tr 'A-Z' 'a-z'; }
norm() { tr 'A-Z' 'a-z' | tr -cd 'a-z0-9\n'; }
flt="$(printf '%s' "$filter" | lc)"

# Shared inputs (config, WIP lists) come from lib.sh, the same ones the gate uses.
lib="$(dirname "$0")/lib.sh"
if [ -f "$lib" ]; then
  # shellcheck source=lib.sh
  . "$lib"
  dir="$(atdd_config analysis_dir docs/acceptance)"
else
  dir="docs/acceptance"
fi
docs=("$dir"/*.md)
[ ${#docs[@]} -gt 0 ] || { echo "No analyses in $dir/ yet."; exit 0; }

wip=""
if declare -f atdd_wip_ids >/dev/null; then wip="$(atdd_wip_ids)"
elif [ -f acceptance/wip.txt ]; then wip="$(tr -d '\r' < acceptance/wip.txt | sed 's/#.*//' | norm | grep -v '^$')"; fi

exempt=""   # lines: <normalized id>\t<channel>
for f in acceptance/wip-*.txt; do
  ch="${f#acceptance/wip-}"; ch="${ch%.txt}"
  while IFS= read -r id; do
    [ -n "$id" ] && exempt="$exempt$id	$ch
"
  done < <(tr -d '\r' < "$f" | sed 's/#.*//' | norm | grep -v '^$')
done

active=""
if [ -f .atdd/state ]; then
  active="$(tr -d '\r' < .atdd/state | sed -n 's/^active=//p' | tail -1 | tr ', ' '\n\n' | norm | grep -v '^$')"
fi
active_raw=""; [ -f .atdd/state ] && active_raw="$(tr -d '\r' < .atdd/state | sed -n 's/^active=//p' | tail -1)"

# trace.sh may be missing in old installs: then every example counts as having a test.
notest=""; notauto=""
trace="$(dirname "$0")/trace.sh"
if [ -f "$trace" ]; then
  ids="$(bash "$trace" --ids 2>/dev/null | tr -d '\r')" || ids=""
  notest="$(printf '%s\n' "$ids" | awk -F'\t' 'NF>=3 && $2=="0" {print $1}' | norm)"
  notauto="$(printf '%s\n' "$ids" | awk -F'\t' 'NF>=3 && $3=="1" {print $1}' | norm)"
fi

has() { printf '%s\n' "$1" | grep -qx "$2"; }

total=0; done_count=0; open_n=0; notest_n=0; open_assump=0; unapproved=0

for doc in "${docs[@]}"; do
  base="$(basename "$doc")"
  status="$(tr -d '\r' < "$doc" | sed -n 's/^Status:[[:space:]]*//p' | head -1)"
  [ -n "$status" ] || status="no Status line"
  case "$status" in approved*) ;; *) unapproved=$((unapproved + 1)) ;; esac
  open_a="$(tr -d '\r' < "$doc" | sed -n 's/^- \*\*\(A[0-9][0-9]*\)\*\* \[open\].*/\1/p')"
  open_assump=$((open_assump + $(printf '%s' "$open_a" | grep -c .)))

  file_match=0
  if [ -n "$flt" ]; then
    case "$(printf '%s' "$base" | lc)" in *"$flt"*) file_match=1 ;; esac
  fi

  out=(); cap=""; cap_printed=0; cap_match=0
  d_total=0; d_done=0; d_clear=1; shown=0
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    case "$line" in
      '### '*)
        cap="${line#\#\#\# }"; cap_printed=0; cap_match=0
        if [ -n "$flt" ]; then
          case "$(printf '%s' "$cap" | lc)" in *"$flt"*) cap_match=1 ;; esac
        fi ;;
      '- **'[A-Z]*)
        item="${line#- \*\*}"; item="${item%%\*\**}"
        id="${item%% *}"
        case "$id" in AC[0-9]*.E[0-9]*|R[0-9]*.E[0-9]*) ;; *) continue ;; esac
        nid="$(printf '%s' "$id" | norm)"
        d_total=$((d_total + 1))
        extra=""
        ch="$(printf '%s' "$exempt" | awk -F'\t' -v k="$nid" '$1==k {print $2; exit}')"
        if [ -n "$ch" ]; then mark='-'; extra=" (exempt: $ch)"
        elif has "$notauto" "$nid" || printf '%s' "$line" | grep -qi '(not automated'; then mark='n'
        elif [ -n "$active" ] && has "$active" "$nid"; then mark='~'; d_clear=0
        elif has "$wip" "$nid"; then mark=' '; d_clear=0
        elif has "$notest" "$nid"; then mark='!'; d_clear=0
        else mark='x'; fi
        case "$mark" in
          x) d_done=$((d_done + 1)) ;;
          ' ') open_n=$((open_n + 1)) ;;
          '!') notest_n=$((notest_n + 1)) ;;
        esac
        a="$(printf '%s' "$line" | sed -n 's/.*(assumes \(A[0-9][0-9]*\)).*/\1/p')"
        if [ -n "$a" ] && has "$open_a" "$a"; then extra="$extra (assumes open $a)"; fi
        # filter: file match shows all; capability match shows its examples; else ID prefix
        if [ -n "$flt" ] && [ $file_match -eq 0 ] && [ $cap_match -eq 0 ]; then
          case "$(printf '%s' "$id" | lc)" in "$flt"*) ;; *) continue ;; esac
        fi
        if [ $cap_printed -eq 0 ]; then
          out+=("" "$cap"); cap_printed=1
        fi
        out+=("$(printf '  [%s] %s%s' "$mark" "$item" "$extra")")
        shown=$((shown + 1)) ;;
    esac
  done < "$doc"
  total=$((total + d_total)); done_count=$((done_count + d_done))

  [ -n "$flt" ] && [ $shown -eq 0 ] && continue
  printf '== %s  %s  %s/%s\n' "$doc" "$status" "$d_done" "$d_total"
  # Collapse a finished analysis, unless it still rests on open assumptions.
  if [ $show_all -eq 0 ] && [ -z "$flt" ] && [ $d_clear -eq 1 ] && [ -z "$open_a" ]; then continue; fi
  printf '%s\n' "${out[@]}"
  echo
done

printf 'Done: %s of %s · active: %s · open: %s · no test: %s · open assumptions: %s · unapproved analyses: %s\n' \
  "$done_count" "$total" "$(printf '%s' "${active_raw:-}" | grep . || echo none)" \
  "$open_n" "$notest_n" "$open_assump" "$unapproved"
