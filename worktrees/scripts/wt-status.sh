#!/usr/bin/env bash
# wt-status.sh — one-line status for every worktree in the repo.
#
# Shows branch, commits ahead/behind the base branch, and whether the
# working tree is dirty. Handy for checking on several agents at once.
#
# Usage:
#   wt-status.sh [base-branch]     (default: main)

set -euo pipefail

if ! git rev-parse --git-dir >/dev/null 2>&1; then
  echo "error: run this from inside a git repository" >&2
  exit 1
fi

BASE="${1:-main}"

# Paths are printed relative to the directory that holds the main checkout.
PARENT="$(dirname "$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")")"

printf "%-45s %-38s %12s %7s\n" "PATH" "BRANCH" "AHEAD/BEHIND" "STATE"

git worktree list --porcelain | awk '
  /^worktree /  { path=substr($0, 10) }
  /^branch /    { branch=substr($0, 8); sub("refs/heads/", "", branch) }
  /^detached/   { branch="(detached)" }
  /^$/          { print path "\t" branch; path=""; branch="" }
  END           { if (path != "") print path "\t" branch }
' | while IFS=$'\t' read -r path branch; do
  if [[ "$branch" == "(detached)" || "$branch" == "$BASE" ]]; then
    ab="-"
  else
    ab="$(git rev-list --left-right --count "$branch...$BASE" 2>/dev/null | awk '{print "+"$1"/-"$2}')"
  fi
  if [[ ! -d "$path" ]]; then
    state="MISSING"
  elif [[ -n "$(git -C "$path" status --porcelain 2>/dev/null)" ]]; then
    state="dirty"
  else
    state="clean"
  fi
  short="${path#"$PARENT"/}"
  printf "%-45s %-38s %12s %7s\n" "$short" "$branch" "${ab:--}" "$state"
done
