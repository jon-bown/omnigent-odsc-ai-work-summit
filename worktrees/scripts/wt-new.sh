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
# base-ref defaults to HEAD: the commit checked out where you run it. Run it
# from the main checkout, or pass a base, so a new agent doesn't start from
# another agent's branch. The base it used is printed either way.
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
  sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'
  exit 1
fi

BRANCH="$1"
BASE="${2:-HEAD}"
COPY_FILES="${WT_COPY_FILES:-.env .env.local}"

# Check everything before creating anything, so a failed run leaves no folders behind.
if ! git rev-parse --git-dir >/dev/null 2>&1; then
  echo "error: run this from inside a git repository" >&2
  exit 1
fi
if ! git check-ref-format --branch "$BRANCH" >/dev/null 2>&1; then
  echo "error: '$BRANCH' is not a valid branch name (see: git help check-ref-format)" >&2
  exit 1
fi
BRANCH_EXISTS=0
if git show-ref --verify --quiet "refs/heads/$BRANCH"; then
  BRANCH_EXISTS=1
elif ! git rev-parse --verify --quiet "$BASE^{commit}" >/dev/null; then
  echo "error: base '$BASE' is not a commit, branch, or tag in this repo" >&2
  exit 1
fi

# Always resolve paths from the MAIN worktree, even if invoked inside another one.
COMMON_DIR="$(git rev-parse --path-format=absolute --git-common-dir)"
MAIN_ROOT="$(dirname "$COMMON_DIR")"
REPO_NAME="$(basename "$MAIN_ROOT")"
WT_ROOT="${WT_ROOT:-$(dirname "$MAIN_ROOT")/${REPO_NAME}-worktrees}"
WT_PATH="$WT_ROOT/${BRANCH//\//-}"

if [[ -e "$WT_PATH" ]]; then
  echo "error: $WT_PATH already exists" >&2
  # Branch names map to folders with / turned into -, so two names can share a folder.
  OTHER=""
  if [[ "$(git -C "$WT_PATH" rev-parse --show-toplevel 2>/dev/null || true)" == "$(cd "$WT_PATH" && pwd -P)" ]]; then
    OTHER="$(git -C "$WT_PATH" branch --show-current 2>/dev/null || true)"
  fi
  if [[ -n "$OTHER" && "$OTHER" != "$BRANCH" ]]; then
    echo "       it's the worktree for branch '$OTHER'; pick a branch name that maps to a different folder" >&2
  fi
  exit 1
fi

mkdir -p "$WT_ROOT"

if [[ $BRANCH_EXISTS -eq 1 ]]; then
  echo "Branch $BRANCH exists; checking it out in a new worktree"
  git worktree add "$WT_PATH" "$BRANCH"
  BASE_DESC="existing branch, at $(git rev-parse --short "refs/heads/$BRANCH")"
  if [[ $# -ge 2 ]]; then
    echo "note: $BRANCH already exists, so base '$BASE' was not used" >&2
  fi
else
  BASE_DESC="$BASE"
  if [[ "$BASE" == "HEAD" ]]; then
    BASE_DESC="HEAD ($(git branch --show-current 2>/dev/null || true))"
    [[ "$BASE_DESC" == "HEAD ()" ]] && BASE_DESC="HEAD (detached)"
  fi
  BASE_DESC="$BASE_DESC at $(git rev-parse --short "$BASE^{commit}")"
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
echo "   base:   $BASE_DESC"
echo "   path:   $WT_PATH"
echo
echo "   cd \"$WT_PATH\"   # then start your agent here"
