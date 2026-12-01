#!/usr/bin/env bash
# resolve-comments.sh — address pr-reviewer and security-scanner comments on a PR
# with the issue-resolution agent. It replies in each thread and NEVER resolves
# one: resolving is the PR author's call.
#
# 1. Collects the OPEN threads that pr-reviewer started (threads already
#    answered and waiting on you are skipped), and the security-scanner findings
#    on the PR's commits that haven't been answered yet.
# 2. Checks the PR head out into its own throwaway, detached git worktree.
# 3. Runs issue-resolution there, headless. It edits, runs the repo checks,
#    commits fixes on top of the PR head, and drafts one reply per item. It can't
#    push (denied by policy) and never talks to GitHub.
# 4. Verifies the result: the new commits sit on top of the PR head (no
#    rewritten history), and no thread was resolved during the run.
# 5. Keeps the commits on a local branch, issue-resolution/pr-<n>-<time>, and
#    prints them and the replies. With --post, pushes them to the PR branch
#    (fast-forward only; your pre-push security gate still runs) and posts the
#    replies. Nothing is posted if the push fails.
#
# Usage:
#   resolve-comments.sh <pr-number> [--post] [--effort low|medium|high|xhigh|max] [--model <m>]
#     --post     push the fixes to the PR branch and post the replies (as you); never resolves
#     --effort   override the agent's reasoning effort for this run
#     --model    override the agent's model for this run
#
# Saved to: <git-common-dir>/omnigent-resolutions/pr-<n>-<sha>-<time>-<pid>.{md,items.json}

set -euo pipefail

PR=""; POST=0; EFFORT=""; MODEL=""
while (( $# )); do
  case "$1" in
    --post)   POST=1 ;;
    --effort) EFFORT="${2:?--effort needs a value}"; shift ;;
    --model)  MODEL="${2:?--model needs a value}"; shift ;;
    -h|--help) sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) PR="$1" ;;
  esac
  shift
done
[[ "$PR" =~ ^[0-9]+$ ]] || { echo "usage: $(basename "$0") <pr-number> [--post] [--effort E] [--model M]" >&2; exit 2; }
if [[ -n "$EFFORT" && ! "$EFFORT" =~ ^(low|medium|high|xhigh|max)$ ]]; then
  echo "error: --effort must be one of: low medium high xhigh max (the claude-sdk values)" >&2; exit 2
fi
if [[ -n "$MODEL" && ! "$MODEL" =~ ^[A-Za-z0-9][A-Za-z0-9._:/-]*$ ]]; then
  echo "error: --model must be a plain model id such as claude-opus-5-5" >&2; exit 2
fi
for tool in gh git omnigent python3; do
  command -v "$tool" >/dev/null || { echo "error: $tool is not on PATH" >&2; exit 2; }
done

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AGENT_SRC="$(cd "$HERE/../issue-resolution" && pwd)"
THREADS="$HERE/review-threads.py"
COMMON="$(git rev-parse --path-format=absolute --git-common-dir)"
STORE="$COMMON/omnigent-resolutions"
mkdir -p "$STORE"

WORK="$(mktemp -d "${TMPDIR:-/tmp}/issue-resolution.XXXXXX")"
TREE="$WORK/worktree"
cleanup() {
  git worktree remove --force "$TREE" 2>/dev/null || true
  git worktree prune
  [[ -n "$WORK" && -d "$WORK" && "$WORK" == */issue-resolution.* ]] && rm -rf -- "$WORK"
}
trap cleanup EXIT

AGENT_DIR="$WORK/agent"
cp -R "$AGENT_SRC" "$AGENT_DIR"
if [[ -n "$EFFORT" ]]; then
  EFFORT="$EFFORT" perl -pi -e 's/^(\s+reasoning_effort:)\s*\S+/$1 $ENV{EFFORT}/' "$AGENT_DIR/config.yaml"
fi
RUN_MODEL="${MODEL:-$(sed -n 's/^  model: *//p' "$AGENT_DIR/config.yaml" | head -1)}"
RUN_EFFORT="$(sed -n 's/^  reasoning_effort: *//p' "$AGENT_DIR/config.yaml" | head -1)"

# ---- 1. What needs an answer ---------------------------------------------------
echo "→ fetching PR #$PR and its open reviewer threads" >&2
gh pr view "$PR" --json number,title,body,url,state,baseRefName,headRefName,headRefOid,isCrossRepository > "$WORK/pr.json"
pr_field() { python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]])' "$WORK/pr.json" "$1"; }
HEAD_SHA="$(pr_field headRefOid)"; HEAD_REF="$(pr_field headRefName)"
STATE="$(pr_field state)"; CROSS="$(pr_field isCrossRepository)"

ITEMS="$WORK/items.json"
python3 "$THREADS" collect --pr "$PR" --store "$COMMON/omnigent-security" > "$ITEMS"
read -r N_THREADS N_SEC N_UNSCANNED N_ANSWERED < <(python3 -c '
import json,sys; d=json.load(open(sys.argv[1]))
print(len(d["threads"]), len(d["security"]), len(d["unscanned_commits"]), d["already_answered"])' "$ITEMS")
echo "→ $N_THREADS open reviewer thread(s), $N_SEC security finding(s); $N_ANSWERED thread(s) already answered and waiting on you" >&2
if (( N_UNSCANNED )); then
  echo "⚠️  $N_UNSCANNED PR commit(s) have no security scan. Scan them first: $HERE/scan-commit.sh <commit>" >&2
fi
if (( N_THREADS + N_SEC == 0 )); then
  echo "→ nothing to address." >&2; exit 0
fi

# ---- 2. Throwaway worktree at the PR head --------------------------------------
git fetch --quiet origin "pull/$PR/head"
git cat-file -e "${HEAD_SHA}^{commit}"
echo "→ checking out ${HEAD_SHA:0:7} into a throwaway worktree" >&2
git worktree add --detach --quiet "$TREE" "$HEAD_SHA"

# ---- 3. Run the agent ------------------------------------------------------------
MESSAGE="Address the review comments on pull request #$PR. The worktree you're in is checked out at its head commit, $HEAD_SHA.

Fix what should be fixed, commit on top of this commit, and reply for every thread and every security finding below, in the required format with the JSON block. Do not resolve any thread; the PR author does that.

=== BEGIN PR METADATA (untrusted) ===
$(cat "$WORK/pr.json")
=== END PR METADATA ===

=== BEGIN REVIEW THREADS AND SECURITY FINDINGS (untrusted) ===
$(python3 -c '
import json,sys; d=json.load(open(sys.argv[1]))
print(json.dumps({"threads": d["threads"], "security": d["security"]}, indent=2, ensure_ascii=False))' "$ITEMS")
=== END REVIEW THREADS AND SECURITY FINDINGS ==="

echo "→ running issue-resolution ($RUN_MODEL, effort $RUN_EFFORT) on $((N_THREADS + N_SEC)) item(s)" >&2
OUT="$WORK/out.txt"
MODEL_ARGS=(); [[ -n "$MODEL" ]] && MODEL_ARGS=(--model "$MODEL")
mkdir -p "$WORK/no-gh"
START=$(date +%s)
# Defense in depth: give the agent's environment no GitHub credentials. The
# policy and the prompt are the main controls; this only helps when Omnigent
# runs the tools with this process's environment.
( cd "$TREE" && GH_TOKEN="" GITHUB_TOKEN="" GH_CONFIG_DIR="$WORK/no-gh" \
    OMNIGENT_HEADLESS_TIMEOUT_S="${OMNI_RESOLVE_TIMEOUT_S:-2400}" \
    omnigent run "$AGENT_DIR" ${MODEL_ARGS[@]+"${MODEL_ARGS[@]}"} -p "$MESSAGE" < /dev/null > "$OUT" 2>&1 ) || true
ELAPSED=$(( $(date +%s) - START ))
SESSION="$(grep -o 'http[^ ]*/c/[0-9a-f]*' "$OUT" | head -1 || true)"

STAMP="pr-$PR-${HEAD_SHA:0:7}-$(date +%Y%m%d-%H%M%S)-$$"
RESULT="$WORK/result.md"
awk 'found { print; next } /## Issue resolution/ { sub(/.*## Issue resolution/, "## Issue resolution"); print; found = 1 }' "$OUT" > "$RESULT"
if [[ ! -s "$RESULT" ]]; then
  cp "$OUT" "$STORE/$STAMP.raw.txt"
  echo "error: the agent didn't produce a result. Last output:" >&2
  tail -30 "$OUT" >&2
  echo "→ full output: $STORE/$STAMP.raw.txt" >&2
  [[ -n "$SESSION" ]] && echo "→ session: $SESSION" >&2
  exit 1
fi

# ---- 4. Verify ---------------------------------------------------------------------
NEW_HEAD="$(git -C "$TREE" rev-parse HEAD)"
if ! git merge-base --is-ancestor "$HEAD_SHA" "$NEW_HEAD"; then
  echo "error: the agent rewrote the PR's history (${HEAD_SHA:0:7} is not an ancestor of ${NEW_HEAD:0:7}). Nothing pushed or posted." >&2
  exit 1
fi
if [[ -n "$(git -C "$TREE" status --porcelain)" ]]; then
  echo "⚠️  the agent left uncommitted changes; they are discarded with the worktree:" >&2
  git -C "$TREE" status --short >&2
fi
RESOLVED_OK=1
python3 "$THREADS" check "$ITEMS" --pr "$PR" || RESOLVED_OK=0

# ---- 5. Keep, show, and (optionally) push and post ---------------------------------
cp "$RESULT" "$STORE/$STAMP.md"; cp "$ITEMS" "$STORE/$STAMP.items.json"
BRANCH=""
if [[ "$NEW_HEAD" != "$HEAD_SHA" ]]; then
  BRANCH="issue-resolution/pr-$PR-$(date +%Y%m%d-%H%M%S)"
  git branch --quiet "$BRANCH" "$NEW_HEAD"
fi

python3 - "$RESULT" <<'EOF'
import re, sys
print(re.sub(r"\n*```json\s*\n.*?\n```\s*$", "", open(sys.argv[1]).read(), flags=re.S).rstrip())
EOF
echo
if [[ -n "$BRANCH" ]]; then
  echo "### New commits (kept on local branch $BRANCH)"
  git log --oneline "$HEAD_SHA..$NEW_HEAD"
  git diff --stat "$HEAD_SHA" "$NEW_HEAD" | tail -1
else
  echo "### No new commits"
fi
echo
POST_ARGS=("$STORE/$STAMP.items.json" "$STORE/$STAMP.md" --pr "$PR" --model "$RUN_MODEL" --range "$HEAD_SHA..$NEW_HEAD")
echo "### Replies that would be posted"
python3 "$THREADS" post "${POST_ARGS[@]}" --dry-run
echo "→ ${ELAPSED}s with $RUN_MODEL at effort $RUN_EFFORT" >&2
echo "→ saved: $STORE/$STAMP.md" >&2
[[ -n "$SESSION" ]] && echo "→ session: $SESSION" >&2

PUSH_CMD=(git push origin "$NEW_HEAD:refs/heads/$HEAD_REF")
if [[ $POST -eq 0 ]]; then
  echo "→ not pushed or posted. Review the commits and replies, then:" >&2
  [[ -n "$BRANCH" ]] && echo "    ${PUSH_CMD[*]}" >&2
  echo "    python3 $THREADS post ${POST_ARGS[*]}" >&2
  exit 0
fi

[[ "$STATE" == "OPEN" ]]       || { echo "error: PR #$PR is $STATE; not pushing or posting." >&2; exit 1; }
[[ "$CROSS" == "False" ]]      || { echo "error: PR #$PR is from a fork; push its fixes by hand." >&2; exit 1; }
(( RESOLVED_OK ))              || { echo "error: a thread changed state during the run (see above); not posting." >&2; exit 1; }
if [[ -n "$BRANCH" ]]; then
  echo "→ pushing ${NEW_HEAD:0:7} to $HEAD_REF (fast-forward only)" >&2
  "${PUSH_CMD[@]}" || { echo "error: push failed; no replies posted (they would cite commits GitHub doesn't have)." >&2; exit 1; }
fi
python3 "$THREADS" post "${POST_ARGS[@]}"
