#!/usr/bin/env bash
# seed-web-tour.sh — start four live sessions, one per worktree, for the web UI tour.
#
# Creates four worktrees in the sandbox's usual worktree folder
# (shop-api-worktrees/tour-<tag>-<lane>), on branches tour/<tag>/<lane>, and starts one
# Omnigent session in each with `omnigent session create`. The sessions then
# show up in the web UI, ready to drag into a session grid, clone, and cost.
#
#   lane     first message
#   issue-1  plan a fix for issues/001-negative-quantity.md
#   issue-2  plan a fix for issues/002-discount-codes.md
#   issue-3  plan a fix for issues/003-money-formatting.md
#   review   read all three issues and predict which fixes would conflict
#
# By default every prompt is read-only: the agents look and report, and edit
# nothing. --fix asks the three issue lanes to fix and commit instead (not push).
#
# Usage:
#   seed-web-tour.sh [--agent NAME | --agent-id ID] [--model M] [--fix] [--tag TAG]
#   seed-web-tour.sh --clean TAG
#
#   --agent NAME   native agent to run, as `omnigent <agent>` names it
#                  (default: claude; e.g. codex, opencode, pi)
#   --agent-id ID  run an installed agent instead (ids: `omnigent agent list`)
#   --model M      model for all four sessions (default: the agent's own;
#                  a cheaper model keeps the run to a few cents)
#   --fix          issue lanes fix and commit instead of only planning
#   --tag TAG      names this run's branches and titles (default: a timestamp)
#   --clean TAG    remove every tour/TAG/* branch and its worktree, wherever it
#                  is (including a clone's); the sessions stay
#
# Environment:
#   SANDBOX        the sandbox repo (default: ~/odsc-worktrees-sandbox/shop-api)

set -euo pipefail

usage() { sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-1}"; }

AGENT="claude"
AGENT_ID=""
FIX=0
MODEL=""
TAG=""
CLEAN=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --agent)    AGENT="${2:?--agent needs a name}"; shift 2 ;;
    --agent-id) AGENT_ID="${2:?--agent-id needs an id}"; shift 2 ;;
    --model)    MODEL="${2:?--model needs a model name}"; shift 2 ;;
    --fix)      FIX=1; shift ;;
    --tag)      TAG="${2:?--tag needs a value}"; shift 2 ;;
    --clean)    CLEAN="${2:?--clean needs the run tag}"; shift 2 ;;
    -h|--help)  usage 0 ;;
    *)          echo "error: unknown argument: $1" >&2; usage ;;
  esac
done

SANDBOX="${SANDBOX:-$HOME/odsc-worktrees-sandbox/shop-api}"
if [[ ! -d "$SANDBOX/issues" ]] || ! git -C "$SANDBOX" rev-parse --git-dir >/dev/null 2>&1; then
  echo "error: no sandbox at $SANDBOX. Build one first: setup-sandbox.sh --force" >&2
  exit 1
fi
SANDBOX="$(cd "$SANDBOX" && pwd -P)"
# The usual <repo>-worktrees/ folder. The web UI's clone dialog assumes this layout
# when it works out which repository a worktree belongs to.
WT_ROOT="$(dirname "$SANDBOX")/$(basename "$SANDBOX")-worktrees"
LANES=(issue-1 issue-2 issue-3 review)

check_tag() {
  if [[ ! "$1" =~ ^[A-Za-z0-9][A-Za-z0-9-]*$ ]]; then
    echo "error: tag '$1' may only contain letters, digits, and '-'" >&2
    exit 1
  fi
}

if [[ -n "$CLEAN" ]]; then
  check_tag "$CLEAN"
  # Every branch under tour/<tag>/, including ones the web UI's clone dialog made.
  # Worktree paths come from git itself, matched by branch, never built from input.
  found=0
  while IFS= read -r branch; do
    found=1
    path="$(git -C "$SANDBOX" worktree list --porcelain | awk -v ref="refs/heads/$branch" '
      /^worktree / { p = substr($0, 10) }
      $0 == "branch " ref { print p }')"
    if [[ -n "$path" && "$path" != "$SANDBOX" ]]; then
      git -C "$SANDBOX" worktree remove --force "$path"
      echo "removed $path"
    fi
    git -C "$SANDBOX" branch -D "$branch" >/dev/null
    echo "deleted branch $branch"
  done < <(git -C "$SANDBOX" for-each-ref --format='%(refname:short)' "refs/heads/tour/$CLEAN/")
  [[ $found -eq 1 ]] || echo "No tour/$CLEAN/* branches found."
  echo "The sessions stay in the web UI; archive them there if you like."
  exit 0
fi

TAG="${TAG:-$(date +%H%M%S)}"
check_tag "$TAG"
command -v omnigent >/dev/null || { echo "error: omnigent is not on your PATH" >&2; exit 1; }
WT_NEW="$(cd "$(dirname "$0")/../../worktrees/scripts" && pwd)/wt-new.sh"

if [[ -n "$AGENT_ID" ]]; then
  AGENT_ARGS=(--agent-id "$AGENT_ID"); AGENT_LABEL="agent $AGENT_ID"
else
  AGENT_ARGS=(--agent "$AGENT"); AGENT_LABEL="$AGENT"
fi
if [[ -n "$MODEL" ]]; then
  AGENT_ARGS+=(--model "$MODEL"); AGENT_LABEL="$AGENT_LABEL, model $MODEL"
fi

prompt_for() {
  local lane="$1" first="First run \`git branch --show-current\` and say which branch you're on."
  case "$lane" in
    review)
      echo "$first Then read the three files in issues/ and say which two fixes are most likely to conflict if three agents work on them in parallel, and in which file. Five lines at most. Don't edit any files." ;;
    issue-*)
      local n="${lane#issue-}" file
      file="$(cd "$SANDBOX" && ls issues/00"$n"-*.md)"
      if [[ $FIX -eq 1 ]]; then
        echo "$first Then fix the issue in $file, run the tests, and commit. Don't push."
      else
        echo "$first Then read $file and say in three lines how you'd fix it and which files you'd change. Don't edit any files."
      fi ;;
  esac
}

export WT_ROOT
printf '\n%-8s %-24s %s\n' "LANE" "BRANCH" "SESSION"
for lane in "${LANES[@]}"; do
  branch="tour/$TAG/$lane"
  wt="$WT_ROOT/tour-$TAG-$lane"
  if ! out="$(cd "$SANDBOX" && "$WT_NEW" "$branch" main 2>&1)"; then
    echo "$out" >&2
    echo "error: couldn't create worktree $wt. Undo this run: seed-web-tour.sh --clean $TAG" >&2
    exit 1
  fi
  if ! id="$(omnigent session create "${AGENT_ARGS[@]}" --workspace "$wt" \
               --title "tour $TAG · $lane" -m "$(prompt_for "$lane")")"; then
    echo "error: omnigent session create failed for $lane. Undo this run: seed-web-tour.sh --clean $TAG" >&2
    exit 1
  fi
  printf '%-8s %-24s %s\n' "$lane" "$branch" "$id"
done

cat <<MSG

Started 4 sessions ($AGENT_LABEL), one per worktree under:
  $WT_ROOT
Open the web UI (http://127.0.0.1:6767): they're titled "tour $TAG · …".
If one stops to ask before running a command, answer it in that session.
Clean up later: seed-web-tour.sh --clean $TAG
MSG
