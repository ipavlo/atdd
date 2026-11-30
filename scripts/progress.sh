#!/usr/bin/env bash
# ATDD progress: every example in docs/acceptance/*.md, by capability, marked
#   [x] done  - not in acceptance/wip.txt (the gate keeps everything outside WIP green)
#   [ ] open  - still listed in acceptance/wip.txt
# Usage: bash scripts/progress.sh   (run from the project root)

set -u
shopt -s nullglob
docs=(docs/acceptance/*.md)
[ ${#docs[@]} -gt 0 ] || { echo "No analyses in docs/acceptance/ yet."; exit 0; }

norm() { tr 'A-Z' 'a-z' | tr -cd 'a-z0-9\n'; }
wip=""
[ -f acceptance/wip.txt ] && wip="$(sed 's/#.*//' acceptance/wip.txt | norm | grep -v '^$')"

total=0; done_count=0
for doc in "${docs[@]}"; do
  echo "== $doc"
  while IFS= read -r line; do
    case "$line" in
      '### '*) printf '\n%s\n' "${line#\#\#\# }" ;;
      '- **'[A-Z]*)
        item="${line#- \*\*}"; item="${item%%\*\*}"
        id="${item%% *}"
        total=$((total + 1))
        if printf '%s\n' "$wip" | grep -qx "$(printf '%s' "$id" | norm)"; then
          printf '  [ ] %s\n' "$item"
        else
          done_count=$((done_count + 1)); printf '  [x] %s\n' "$item"
        fi ;;
    esac
  done < "$doc"
  echo
done
echo "Done: $done_count of $total scenarios ($((total - done_count)) open in acceptance/wip.txt)"
