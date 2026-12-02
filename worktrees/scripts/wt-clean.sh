#!/usr/bin/env bash
# wt-clean.sh — remove worktrees whose branches are already merged.
#
# Safe by default: lists what it WOULD remove. Pass --yes to actually remove.
# Never removes the main worktree, dirty or locked worktrees, or worktrees
# whose branch has no commits yet (an agent that just started).
#
# Usage:
#   wt-clean.sh [--yes] [base-branch]     (default base: main)

set -euo pipefail

if ! git rev-parse --git-dir >/dev/null 2>&1; then
  echo "error: run this from inside a git repository" >&2
  exit 1
fi

APPLY=0
if [[ "${1:-}" == "--yes" ]]; then APPLY=1; shift; fi
BASE="${1:-main}"

MAIN_ROOT="$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")"
PARENT="$(dirname "$MAIN_ROOT")"
MERGED="$(git branch --format='%(refname:short)' --merged "$BASE")"

found=0
while IFS=$'\t' read -r path branch locked; do
  [[ "$path" == "$MAIN_ROOT" ]] && continue
  [[ -z "$branch" || "$branch" == "$BASE" ]] && continue
  grep -qxF "$branch" <<<"$MERGED" || continue

  if [[ "$locked" == "1" ]]; then
    echo "skip (locked):  ${path#"$PARENT"/} [$branch]"; continue
  fi
  # A branch nobody has committed to yet also counts as "merged" (its tip is
  # already in $BASE). That's usually an agent that just started, so keep it.
  # The reflog for a never-committed branch has exactly one entry: its creation.
  if [[ "$(git reflog show --format=%H "refs/heads/$branch" 2>/dev/null | wc -l)" -le 1 ]]; then
    echo "skip (no commits yet): ${path#"$PARENT"/} [$branch]"; continue
  fi

  if [[ -d "$path" && -n "$(git -C "$path" status --porcelain)" ]]; then
    echo "skip (dirty):   ${path#"$PARENT"/} [$branch]"; continue
  fi

  found=1
  if [[ $APPLY -eq 1 ]]; then
    git worktree remove "$path"
    git branch -d "$branch" >/dev/null
    echo "removed:        ${path#"$PARENT"/} [$branch]"
  else
    echo "would remove:   ${path#"$PARENT"/} [$branch]"
  fi
done < <(git worktree list --porcelain | awk '
  /^worktree / { path=substr($0, 10); branch=""; locked=0 }
  /^branch /   { branch=substr($0, 8); sub("refs/heads/", "", branch) }
  /^locked/    { locked=1 }
  /^$/         { print path "\t" branch "\t" locked }
')

git worktree prune

if [[ $found -eq 0 ]]; then
  echo "Nothing to clean: no merged, clean worktrees."
elif [[ $APPLY -eq 0 ]]; then
  echo
  echo "Dry run. Re-run with --yes to remove them."
fi
