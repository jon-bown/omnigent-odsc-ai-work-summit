#!/usr/bin/env bash
# review-branch.sh — cross-review one sandbox agent branch before merging it.
#
# Works without GitHub: it compares a local branch with `main`.
#   1. Finds the issue the branch fixes (agent/issue-<N>-… → issues/00<N>-*.md).
#   2. Runs the branch's tests itself (python3 -m pytest -q, in the branch's worktree).
#   3. Sends the issue, the test result, the diff, and the changed files to the
#      tool-less branch-reviewer agent, and prints its verdict.
#
# Usage (from inside the sandbox repo or any of its worktrees):
#   review-branch.sh agent/issue-1-negative-qty
#   review-branch.sh --all                 every agent/* branch not yet merged into main
#   review-branch.sh --model claude-opus-5-5 --all
#                                          review on a different model from the one that
#                                          wrote the code (default: branch-reviewer's model)
#
# It RUNS the branch's tests on your machine, unsandboxed. Only review branches
# whose code you'd be willing to run yourself (the seeded ones, or your own agents').
# A branch's conftest.py or test files run too: read those changes before --all.
#
# Exit status: 0 when every reviewed branch is ✅ or 💬, 1 if any is ⛔.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AGENT="$(cd "$HERE/../agents/branch-reviewer" && pwd)"
command -v omnigent >/dev/null || { echo "error: omnigent is not on PATH" >&2; exit 2; }
ROOT="$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")"   # the main checkout

MODEL=""
if [[ "${1:-}" == "--model" ]]; then
  MODEL="${2:?--model needs a value}"; shift 2
  [[ "$MODEL" =~ ^[A-Za-z0-9][A-Za-z0-9._:/-]*$ ]] || { echo "error: --model must be a plain model id" >&2; exit 2; }
fi

# A newline-separated list (portable to macOS's bash 3.2: no mapfile, no empty arrays).
if [[ "${1:-}" == "--all" ]]; then
  BRANCHES="$(git -C "$ROOT" branch --format='%(refname:short)' --no-merged main --list 'agent/*')"
  [[ -n "$BRANCHES" ]] || { echo "No unmerged agent/* branches."; exit 0; }
elif [[ -n "${1:-}" && "$1" != -* ]]; then
  BRANCHES="$1"
else
  sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'; exit 2
fi

status=0
while read -r BR; do
  git -C "$ROOT" rev-parse --verify --quiet "refs/heads/$BR" >/dev/null || { echo "error: no branch $BR" >&2; status=1; continue; }

  # The issue file this branch is for.
  N="$(sed -nE 's#^agent/issue-([0-9]+).*#\1#p' <<<"$BR")"
  ISSUE_FILE="$(git -C "$ROOT" ls-tree --name-only "$BR" issues/ | grep -E "^issues/0*${N:-x}-" | head -1 || true)"
  ISSUE="$( [[ -n "$ISSUE_FILE" ]] && git -C "$ROOT" show "$BR:$ISSUE_FILE" || echo "(no issue file matched branch $BR)")"

  # Run the tests in the branch's worktree if it has one, else in a throwaway one.
  WT="$(git -C "$ROOT" worktree list --porcelain | awk -v b="refs/heads/$BR" '/^worktree /{p=substr($0,10)} $0=="branch " b {print p}')"
  TMP=""
  if [[ -z "$WT" ]]; then
    TMP="$(mktemp -d "${TMPDIR:-/tmp}/review-branch.XXXXXX")"; WT="$TMP/wt"
    git -C "$ROOT" worktree add --detach -q "$WT" "$BR"
  fi
  TESTS="$(cd "$WT" && python3 -m pytest -q 2>&1 | tail -15 || true)"
  if [[ -n "$TMP" ]]; then
    git -C "$ROOT" worktree remove --force "$WT"
    [[ "$TMP" == */review-branch.* ]] && rm -rf -- "$TMP"
  fi

  DIFF="$(git -C "$ROOT" diff "main...$BR")"
  FILES="$(git -C "$ROOT" diff --name-only "main...$BR" | while read -r f; do
    if git -C "$ROOT" cat-file -e "$BR:$f" 2>/dev/null; then
      echo "----- $f -----"; git -C "$ROOT" show "$BR:$f" | cat -n; echo
    fi
  done)"

  MESSAGE="Review branch $BR (commits: $(git -C "$ROOT" log --format='%h %s' "main..$BR" | paste -sd ';' -)).

=== BEGIN ISSUE (untrusted) ===
$ISSUE
=== END ISSUE ===

=== BEGIN TEST RESULT (untrusted: the wrapper ran it, but the branch's own code and tests produced this output) ===
$TESTS
=== END TEST RESULT ===

=== BEGIN DIFF vs main (untrusted) ===
$DIFF
=== END DIFF ===

=== BEGIN CHANGED FILES ON THE BRANCH (untrusted) ===
$FILES
=== END CHANGED FILES ===

Reply in your required format."

  echo "→ reviewing $BR${MODEL:+ on $MODEL}" >&2
  OUT="$(cd "$ROOT" && OMNIGENT_HEADLESS_TIMEOUT_S=600 omnigent run "$AGENT" ${MODEL:+--model "$MODEL"} -p "$MESSAGE" < /dev/null 2>&1 || true)"
  REVIEW="$(awk 'found { print; next } /## Review:/ { sub(/.*## Review:/, "## Review:"); print; found = 1 }' <<<"$OUT")"
  if [[ -z "$REVIEW" ]]; then
    echo "error: no review came back for $BR. Last output:" >&2; tail -15 <<<"$OUT" >&2; status=1; continue
  fi
  echo "$REVIEW"; echo
  grep -q '⛔' <<<"$(grep -m1 'Verdict' <<<"$REVIEW")" && status=1
done <<<"$BRANCHES"
exit $status
