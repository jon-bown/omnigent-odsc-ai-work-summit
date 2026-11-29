#!/usr/bin/env bash
# review-pr.sh — review a GitHub pull request with the pr-reviewer agent.
#
# 1. Fetches the PR's metadata and diff with `gh`.
# 2. Checks the PR head out into its own throwaway, detached git worktree, so
#    the review never touches your checkout or any other worktree.
# 3. Runs the repo's deterministic checks itself (links, bash -n, file modes,
#    agent configs) with TRUSTED copies of the checkers from this checkout,
#    never the PR's. The agent gets the results instead of spending model
#    round-trips running them.
# 4. Runs the pr-reviewer agent headless with the PR, the check results, the
#    diff, and the full text of each modified file all in one message. The
#    agent has NO tools (no shell, no files), so content in a PR can't get it
#    to run anything.
# 5. Prints the review, saves it, removes the worktree, and with --post
#    publishes it as a GitHub review with inline comments on the diff.
#
# Usage:
#   review-pr.sh <pr-number> [--post] [--effort low|medium|high|xhigh|max] [--model <m>]
#     --post     post a GitHub review (as you) with inline comments; never approves
#     --effort   override the agent's reasoning effort for this run (default: from config.yaml)
#     --model    override the agent's model for this run
#
# Saved to: <git-common-dir>/omnigent-reviews/pr-<n>-<sha>-<time>-<effort>-<pid>.md (+ .diff)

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
# Validate before use: --effort is written into a copy of config.yaml and --model
# is passed to omnigent, so neither may carry anything but a plain value.
if [[ -n "$EFFORT" && ! "$EFFORT" =~ ^(low|medium|high|xhigh|max)$ ]]; then
  echo "error: --effort must be one of: low medium high xhigh max (the claude-sdk values)" >&2; exit 2
fi
if [[ -n "$MODEL" && ! "$MODEL" =~ ^[A-Za-z0-9][A-Za-z0-9._:/-]*$ ]]; then
  echo "error: --model must be a plain model id such as claude-sonnet-5-5" >&2; exit 2
fi
for tool in gh git omnigent python3; do
  command -v "$tool" >/dev/null || { echo "error: $tool is not on PATH" >&2; exit 2; }
done

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AGENT_SRC="$(cd "$HERE/../pr-reviewer" && pwd)"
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

# A per-run copy of the agent, so --effort can change it without editing the repo.
AGENT_DIR="$WORK/agent"
cp -R "$AGENT_SRC" "$AGENT_DIR"
if [[ -n "$EFFORT" ]]; then
  EFFORT="$EFFORT" perl -pi -e 's/^(\s+reasoning_effort:)\s*\S+/$1 $ENV{EFFORT}/' "$AGENT_DIR/config.yaml"
fi
RUN_MODEL="${MODEL:-$(sed -n 's/^  model: *//p' "$AGENT_DIR/config.yaml" | head -1)}"
RUN_EFFORT="$(sed -n 's/^  reasoning_effort: *//p' "$AGENT_DIR/config.yaml" | head -1)"

echo "→ fetching PR #$PR" >&2
gh pr view "$PR" --json number,title,body,author,url,baseRefName,headRefName,headRefOid,files > "$WORK/pr.json"
HEAD_SHA="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["headRefOid"])' "$WORK/pr.json")"
gh pr diff "$PR" > "$WORK/pr.diff"
git fetch --quiet origin "pull/$PR/head"
git cat-file -e "${HEAD_SHA}^{commit}"

echo "→ checking out ${HEAD_SHA:0:7} into a throwaway worktree" >&2
git worktree add --detach --quiet "$TREE" "$HEAD_SHA"

# ---- Deterministic checks, run here with trusted tools ----------------------
echo "→ running the repo checks" >&2
CHANGED="$(python3 -c 'import json,sys; [print(f["path"]) for f in json.load(open(sys.argv[1]))["files"]]' "$WORK/pr.json")"
CHECKS="$WORK/checks.txt"
(
  cd "$TREE"
  echo "Changed files: $(wc -l <<<"$CHANGED" | tr -d ' ')"
  if grep -q '\.md$' <<<"$CHANGED"; then
    echo; echo "\$ python3 <trusted>/check-links.py ."
    python3 "$CHECK_LINKS" . 2>&1 || true
  fi
  SH="$(grep -E '\.sh$|^repo-agents/hooks/' <<<"$CHANGED" | while read -r f; do [[ -f "$f" ]] && echo "$f"; done || true)"
  if [[ -n "$SH" ]]; then
    echo; echo "\$ bash -n <each changed script>   and   git ls-files -s (mode)"
    while read -r f; do
      syn="ok"; bash -n "$f" 2>/dev/null || syn="SYNTAX ERROR: $(bash -n "$f" 2>&1 | head -1)"
      printf '%s  %s  %s\n' "$(git ls-files -s "$f" | cut -c1-6)" "$f" "$syn"
    done <<<"$SH"
  fi
  AGENTS="$(grep -E '\.ya?ml$' <<<"$CHANGED" | grep -E '(^|/)agents/|^repo-agents/' | while read -r f; do
    [[ -f "$f" ]] || continue
    if [[ "$(basename "$f")" == config.yaml ]]; then dirname "$f"; else echo "$f"; fi
  done | sort -u || true)"
  if [[ -n "$AGENTS" ]]; then
    echo; echo "\$ <trusted>/check-agent.sh <each changed agent>"
    # Skip the installed-harness check: a PR is not wrong because THIS machine lacks Codex.
    # shellcheck disable=SC2086
    OMNI_CHECK_READINESS=0 "$CHECK_AGENT" $AGENTS 2>&1 || true
  fi
  if grep -qE '(^|/)(check-agent\.sh|check-links\.py)$' <<<"$CHANGED"; then
    echo; echo "NOTE: this PR changes a checker. Its version was NOT used above; review the change by reading it."
  fi
) > "$CHECKS"

# ---- Full text of MODIFIED files (added files are already whole in the diff)
# The agent has no file tools, so it gets the surrounding context here instead.
FILES="$WORK/files.txt"
python3 - "$WORK/pr.diff" "$TREE" > "$FILES" <<'EOF'
import re, sys, pathlib
diff, tree = open(sys.argv[1], encoding="utf-8", errors="replace").read(), pathlib.Path(sys.argv[2])
PER_FILE, TOTAL = 60_000, 300_000          # bytes; keeps the message well inside the context window
modified, used, skipped = [], 0, []
for block in re.split(r"(?m)^diff --git ", diff)[1:]:
    m = re.match(r"a/(\S+) b/(\S+)", block)
    if not m or re.search(r"(?m)^(new|deleted) file mode", block.split("@@", 1)[0]):
        continue                            # added files: the diff has every line; deleted: nothing to show
    modified.append(m.group(2))
for path in modified:
    f = tree / path
    try:
        text = f.read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError):
        skipped.append(f"{path} (binary or unreadable)"); continue
    if len(text) > PER_FILE or used + len(text) > TOTAL:
        skipped.append(f"{path} ({len(text):,} bytes, over the size budget)"); continue
    used += len(text)
    numbered = "\n".join(f"{i:5}  {line}" for i, line in enumerate(text.splitlines(), 1))
    print(f"----- {path} (PR version, with line numbers) -----\n{numbered}\n")
if skipped:
    print("----- not included -----\n" + "\n".join(skipped))
if not modified:
    print("(no modified files: everything in this PR is new, so the diff shows it in full)")
EOF

# ---- Build the message: PR + checks + diff + files, as untrusted data ------
DIFF_NOTE="The full diff is below."
DIFF_BODY="$(cat "$WORK/pr.diff")"
if (( ${#DIFF_BODY} > 400000 )); then
  DIFF_NOTE="The diff is over 400 KB, so it's omitted. Review from the file list, the check results, and the modified files below, and say under Not verified that you didn't see the diff."
  DIFF_BODY="(omitted)"
fi
MESSAGE="Review pull request #$PR at its head commit, $HEAD_SHA.

You have no tools: everything you need is in this message. The repo checks were ALREADY run with trusted tools, and their results are below. Judge the rest from the diff and the full text of the modified files.

=== BEGIN PR METADATA (untrusted) ===
$(cat "$WORK/pr.json")
=== END PR METADATA ===

=== BEGIN CHECK RESULTS (trusted) ===
$(cat "$CHECKS")
=== END CHECK RESULTS ===

$DIFF_NOTE
=== BEGIN DIFF (untrusted) ===
$DIFF_BODY
=== END DIFF ===

=== BEGIN MODIFIED FILES, FULL TEXT (untrusted) ===
$(cat "$FILES")
=== END MODIFIED FILES ===

Follow your review instructions and reply in the required format, including the JSON comments block."

echo "→ running pr-reviewer ($RUN_MODEL, effort $RUN_EFFORT)" >&2
OUT="$WORK/out.txt"
MODEL_ARGS=(); [[ -n "$MODEL" ]] && MODEL_ARGS=(--model "$MODEL")
START=$(date +%s)
( cd "$TREE" && OMNIGENT_HEADLESS_TIMEOUT_S="${OMNI_REVIEW_TIMEOUT_S:-1800}" \
    omnigent run "$AGENT_DIR" ${MODEL_ARGS[@]+"${MODEL_ARGS[@]}"} -p "$MESSAGE" < /dev/null > "$OUT" 2>&1 ) || true
ELAPSED=$(( $(date +%s) - START ))

SESSION="$(grep -o 'http[^ ]*/c/[0-9a-f]*' "$OUT" | head -1 || true)"
REVIEW="$WORK/review.md"
# The review starts at its "## PR review" heading. Headless output can run the
# agent's earlier narration onto the same line, so match anywhere and trim.
awk 'found { print; next } /## PR review/ { sub(/.*## PR review/, "## PR review"); print; found = 1 }' "$OUT" > "$REVIEW"
if [[ ! -s "$REVIEW" ]]; then
  RAW="$STORE/pr-$PR-${HEAD_SHA:0:7}-$(date +%Y%m%d-%H%M%S)-$$.raw.txt"
  cp "$OUT" "$RAW"
  echo "error: the reviewer didn't produce a review. Last output:" >&2
  tail -30 "$OUT" >&2
  echo "→ full output: $RAW" >&2
  [[ -n "$SESSION" ]] && echo "→ session: $SESSION" >&2
  exit 1
fi

# One file per run (several reviews can run at once, each in its own worktree).
STAMP="pr-$PR-${HEAD_SHA:0:7}-$(date +%Y%m%d-%H%M%S)-$RUN_EFFORT-$$"
SAVED="$STORE/$STAMP.md"
SAVED_DIFF="$STORE/$STAMP.diff"
cp "$REVIEW" "$SAVED"
cp "$WORK/pr.diff" "$SAVED_DIFF"
# Print the review without its machine-readable JSON block.
python3 - "$SAVED" <<'EOF'
import re, sys
print(re.sub(r"\n*```json\s*\n.*?\n```\s*$", "", open(sys.argv[1]).read(), flags=re.S).rstrip())
EOF
echo >&2
echo "→ ${ELAPSED}s with $RUN_MODEL at effort $RUN_EFFORT" >&2
echo "→ saved: $SAVED" >&2
[[ -n "$SESSION" ]] && echo "→ session: $SESSION" >&2

POST_ARGS=("$SAVED" "$SAVED_DIFF" --pr "$PR" --sha "$HEAD_SHA" --model "$RUN_MODEL")
if [[ $POST -eq 1 ]]; then
  python3 "$HERE/post-review.py" "${POST_ARGS[@]}"
else
  python3 "$HERE/post-review.py" "${POST_ARGS[@]}" --dry-run > /dev/null
  echo "→ not posted. To post this review without re-running the agent:" >&2
  echo "    python3 $HERE/post-review.py ${POST_ARGS[*]}" >&2
fi
