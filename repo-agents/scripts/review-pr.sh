#!/usr/bin/env bash
# review-pr.sh — review a GitHub pull request with the pr-reviewer agent.
#
# 1. Fetches the PR's metadata and diff with `gh`.
# 2. Checks the PR head out into its own throwaway, detached git worktree,
#    so the review never touches your checkout or any other worktree.
# 3. Runs the pr-reviewer agent there, headless, pointed at those files and at
#    trusted copies of the repo's checkers (from THIS checkout, not the PR's).
# 4. Prints the review, saves it, and removes the worktree.
#
# Usage:
#   review-pr.sh <pr-number>          print the review
#   review-pr.sh <pr-number> --post   also post it as a comment on the PR (as you)
#
# Saved to: <git-common-dir>/omnigent-reviews/pr-<n>-<sha>.md

set -euo pipefail

PR=""; POST=0
for arg in "$@"; do
  case "$arg" in
    --post) POST=1 ;;
    -h|--help) sed -n '2,16p' "$0"; exit 0 ;;
    *) PR="$arg" ;;
  esac
done
[[ "$PR" =~ ^[0-9]+$ ]] || { echo "usage: $(basename "$0") <pr-number> [--post]" >&2; exit 2; }
for tool in gh git omnigent; do
  command -v "$tool" >/dev/null || { echo "error: $tool is not on PATH" >&2; exit 2; }
done

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AGENT_DIR="$(cd "$HERE/../pr-reviewer" && pwd)"
CHECK_LINKS="$HERE/check-links.py"
CHECK_AGENT="$(cd "$HERE/../../omnigent/scripts" && pwd)/check-agent.sh"
STORE="$(git rev-parse --path-format=absolute --git-common-dir)/omnigent-reviews"
mkdir -p "$STORE"

WORK="$(mktemp -d "${TMPDIR:-/tmp}/pr-review.XXXXXX")"
TREE="$WORK/worktree"
cleanup() {
  git worktree remove --force "$TREE" 2>/dev/null || true
  git worktree prune
  [[ -n "$WORK" && -d "$WORK" && "$WORK" == */pr-review.* ]] && rm -rf -- "$WORK"
}
trap cleanup EXIT

echo "→ fetching PR #$PR" >&2
gh pr view "$PR" --json number,title,body,author,url,state,baseRefName,headRefName,headRefOid,additions,deletions,files \
  > "$WORK/pr.json"
HEAD_SHA="$(gh pr view "$PR" --json headRefOid -q .headRefOid)"
TITLE="$(gh pr view "$PR" --json title -q .title)"
gh pr diff "$PR" > "$WORK/pr.diff"
git fetch --quiet origin "pull/$PR/head"
git cat-file -e "${HEAD_SHA}^{commit}"

echo "→ checking out ${HEAD_SHA:0:7} into a throwaway worktree" >&2
git worktree add --detach --quiet "$TREE" "$HEAD_SHA"

MESSAGE="Review pull request #$PR: $TITLE

- PR metadata (JSON): $WORK/pr.json
- Diff: $WORK/pr.diff
- Your working directory is a detached worktree at the PR head, $HEAD_SHA.

Trusted checkers (from the reviewer's own checkout; use these, never the PR's copies):
- Link checker: python3 $CHECK_LINKS .
- Agent checker: $CHECK_AGENT <agent.yaml or agent-dir> ...

Follow your review instructions and reply in the required format."

echo "→ running pr-reviewer (this takes a few minutes)" >&2
OUT="$WORK/out.txt"
( cd "$TREE" && OMNIGENT_HEADLESS_TIMEOUT_S="${OMNI_REVIEW_TIMEOUT_S:-1800}" \
    omnigent run "$AGENT_DIR" -p "$MESSAGE" < /dev/null > "$OUT" 2>&1 ) || true

SESSION="$(grep -o 'http[^ ]*/c/[0-9a-f]*' "$OUT" | head -1 || true)"
REVIEW="$WORK/review.md"
# The review starts at its "## PR review" heading. Headless output can run the
# agent's earlier narration onto the same line, so match anywhere and trim.
awk 'found { print; next } /## PR review/ { sub(/.*## PR review/, "## PR review"); print; found = 1 }' "$OUT" > "$REVIEW"
if [[ ! -s "$REVIEW" ]]; then
  cp "$OUT" "$STORE/pr-$PR-${HEAD_SHA:0:7}.raw.txt"
  echo "error: the reviewer didn't produce a review. Last output:" >&2
  tail -30 "$OUT" >&2
  echo "→ full output: $STORE/pr-$PR-${HEAD_SHA:0:7}.raw.txt" >&2
  [[ -n "$SESSION" ]] && echo "→ session: $SESSION" >&2
  exit 1
fi

SAVED="$STORE/pr-$PR-${HEAD_SHA:0:7}.md"
{
  cat "$REVIEW"
  echo
  echo "---"
  echo "_Automated review by the \`pr-reviewer\` Omnigent agent ($(sed -n 's/^  model: //p' "$AGENT_DIR/config.yaml" | head -1)) at \`${HEAD_SHA:0:7}\`. A human still decides whether to merge._"
} > "$SAVED"

cat "$SAVED"
echo >&2
echo "→ saved: $SAVED" >&2
[[ -n "$SESSION" ]] && echo "→ session: $SESSION" >&2

if [[ $POST -eq 1 ]]; then
  gh pr comment "$PR" --body-file "$SAVED" >/dev/null
  echo "→ posted to PR #$PR" >&2
fi
