#!/usr/bin/env bash
# wt-new.sh — create an agent-ready worktree for one issue.
#
# Creates a new branch and a worktree in a sibling directory
# (<repo>-worktrees/<branch-with-slashes-as-dashes>), then copies local-only
# files (like .env) that git does not carry over.
#
# Usage (run from anywhere inside the repo):
#   wt-new.sh <branch> [base-ref]
#
# Examples:
#   wt-new.sh agent/issue-1-negative-qty
#   wt-new.sh agent/issue-2-discounts origin/main
#
# Environment:
#   WT_COPY_FILES  space-separated list of untracked files to copy
#                  (default: ".env .env.local")
#   WT_ROOT        override the parent directory for worktrees

set -euo pipefail

if [[ $# -lt 1 ]]; then
  sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'
  exit 1
fi

BRANCH="$1"
BASE="${2:-HEAD}"
COPY_FILES="${WT_COPY_FILES:-.env .env.local}"

# Always resolve paths from the MAIN worktree, even if invoked inside another one.
COMMON_DIR="$(git rev-parse --path-format=absolute --git-common-dir)"
MAIN_ROOT="$(dirname "$COMMON_DIR")"
REPO_NAME="$(basename "$MAIN_ROOT")"
WT_ROOT="${WT_ROOT:-$(dirname "$MAIN_ROOT")/${REPO_NAME}-worktrees}"
WT_PATH="$WT_ROOT/${BRANCH//\//-}"

if [[ -e "$WT_PATH" ]]; then
  echo "error: $WT_PATH already exists" >&2
  exit 1
fi

mkdir -p "$WT_ROOT"

if git show-ref --verify --quiet "refs/heads/$BRANCH"; then
  echo "Branch $BRANCH exists; checking it out in a new worktree"
  git worktree add "$WT_PATH" "$BRANCH"
else
  git worktree add -b "$BRANCH" "$WT_PATH" "$BASE"
fi

for f in $COPY_FILES; do
  if [[ -f "$MAIN_ROOT/$f" ]]; then
    cp "$MAIN_ROOT/$f" "$WT_PATH/$f"
    echo "copied $f"
  fi
done

echo
echo "✅ Worktree ready"
echo "   branch: $BRANCH"
echo "   path:   $WT_PATH"
echo
echo "   cd \"$WT_PATH\"   # then start your agent here"
