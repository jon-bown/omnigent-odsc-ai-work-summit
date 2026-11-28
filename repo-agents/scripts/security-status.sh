#!/usr/bin/env bash
# security-status.sh — show security-scanner results.
#
# Usage:
#   security-status.sh [N]          verdicts for the last N commits on HEAD (default 10)
#   security-status.sh <commit>     the full report for one commit

set -euo pipefail

STORE="$(git rev-parse --path-format=absolute --git-common-dir)/omnigent-security"
ARG="${1:-10}"

if [[ ! "$ARG" =~ ^[0-9]+$ ]]; then
  SHA="$(git rev-parse --verify --quiet "${ARG}^{commit}")" || { echo "error: not a commit: $ARG" >&2; exit 2; }
  if [[ -f "$STORE/$SHA.md" ]]; then cat "$STORE/$SHA.md"
  else echo "No scan for ${SHA:0:7} yet. Run: $(dirname "$0")/scan-commit.sh $SHA"; fi
  exit 0
fi

icon() {
  case "$1" in
    none) echo "✅" ;; low) echo "🟢" ;; medium) echo "🟡" ;;
    high) echo "🔴" ;; critical) echo "⛔" ;; running) echo "⏳" ;; *) echo "❔" ;;
  esac
}

printf '%-3s %-8s %-9s %s\n' "" "COMMIT" "VERDICT" "SUBJECT"
git log -n "$ARG" --format='%H %s' | while read -r sha subject; do
  if   [[ -f "$STORE/$sha.verdict" ]]; then v="$(cat "$STORE/$sha.verdict")"
  elif [[ -d "$STORE/$sha.lock" ]];    then v="running"
  else v="-"; fi
  printf '%-3s %-8s %-9s %s\n' "$(icon "$v")" "${sha:0:7}" "$v" "${subject:0:70}"
done
