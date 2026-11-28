#!/usr/bin/env bash
# scan-commit.sh — run the security-scanner agent on one commit's diff.
#
# Results are stored per commit in the repository's shared git directory, so
# every worktree sees them and a commit is never scanned twice:
#   <git-common-dir>/omnigent-security/<sha>.md       full report
#   <git-common-dir>/omnigent-security/<sha>.verdict  none|low|medium|high|critical|unknown
#
# Usage:
#   scan-commit.sh [--wait] [--force] <commit>
#     --wait   if a scan of this commit is already running, wait for it
#     --force  rescan even if a result exists
#
# Prints one line: <short-sha> <verdict> <summary>

set -euo pipefail

WAIT=0; FORCE=0; COMMIT=""
for arg in "$@"; do
  case "$arg" in
    --wait)  WAIT=1 ;;
    --force) FORCE=1 ;;
    -h|--help) sed -n '2,15p' "$0"; exit 0 ;;
    *) COMMIT="$arg" ;;
  esac
done
[[ -n "$COMMIT" ]] || { echo "usage: $(basename "$0") [--wait] [--force] <commit>" >&2; exit 2; }

SHA="$(git rev-parse --verify --quiet "${COMMIT}^{commit}")" \
  || { echo "error: not a commit: $COMMIT" >&2; exit 2; }
SHORT="${SHA:0:7}"
AGENT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../security-scanner" && pwd)"
STORE="$(git rev-parse --path-format=absolute --git-common-dir)/omnigent-security"
mkdir -p "$STORE"
REPORT="$STORE/$SHA.md"
VERDICT="$STORE/$SHA.verdict"
LOCK="$STORE/$SHA.lock"
# Under 128 KiB: the diff goes in one `-p` argument, and Linux caps a single
# argument at 128 KiB (MAX_ARG_STRLEN), including the prompt text around it.
MAX_DIFF_BYTES="${OMNI_SECURITY_MAX_DIFF_BYTES:-110000}"

print_result() {
  local summary
  summary="$(grep -m1 '^SUMMARY:' "$REPORT" 2>/dev/null | sed 's/^SUMMARY: *//' || true)"
  echo "$SHORT $(cat "$VERDICT") ${summary:-}"
}

if [[ -f "$VERDICT" && $FORCE -eq 0 ]]; then
  print_result; exit 0
fi

# One scan per commit at a time (a mkdir lock is atomic and portable).
if ! mkdir "$LOCK" 2>/dev/null; then
  if [[ $WAIT -eq 0 ]]; then echo "$SHORT running (scan already in progress)"; exit 0; fi
  for _ in $(seq 1 120); do                    # up to ~6 minutes
    [[ -d "$LOCK" ]] || break
    sleep 3
  done
  [[ -f "$VERDICT" ]] && { print_result; exit 0; }
  mkdir "$LOCK" 2>/dev/null || { echo "$SHORT unknown (another scan is stuck; remove $LOCK)"; exit 0; }
fi
trap 'rmdir "$LOCK" 2>/dev/null || true' EXIT

command -v omnigent >/dev/null || {
  echo "unknown" > "$VERDICT"
  printf 'SECURITY_VERDICT: unknown\nSUMMARY: omnigent is not on PATH, so the scan did not run.\n' > "$REPORT"
  print_result; exit 0
}

# Build the message: commit metadata + diff, fenced as untrusted data.
DIFF="$(git show --format=fuller --stat --patch --no-color --find-renames "$SHA")"
NOTE=""
if (( ${#DIFF} > MAX_DIFF_BYTES )); then
  DIFF="${DIFF:0:$MAX_DIFF_BYTES}"
  NOTE="NOTE: the diff was truncated to the first $MAX_DIFF_BYTES bytes. Say so in SUMMARY."
fi
MESSAGE="Scan this commit for newly introduced vulnerabilities.
$NOTE
=== BEGIN COMMIT ===
$DIFF
=== END COMMIT ==="

OUT="$(mktemp "${TMPDIR:-/tmp}/omni-scan.XXXXXX")"
STARTED="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
OMNIGENT_HEADLESS_TIMEOUT_S="${OMNI_SECURITY_TIMEOUT_S:-300}" \
  omnigent run "$AGENT_DIR" -p "$MESSAGE" < /dev/null > "$OUT" 2>&1 || true

SESSION="$(grep -o 'http[^ ]*/c/[0-9a-f]*' "$OUT" | head -1 || true)"
# Match the verdict anywhere on a line (headless output can join text segments).
RESULT="$(awk 'found { print; next } /SECURITY_VERDICT:/ { sub(/.*SECURITY_VERDICT:/, "SECURITY_VERDICT:"); print; found = 1 }' "$OUT")"
V="$(printf '%s\n' "$RESULT" | grep -m1 -oE '^SECURITY_VERDICT: *(none|low|medium|high|critical)' | awk '{print $2}' || true)"

{
  echo "# Security scan: $SHORT"
  echo
  echo "- commit: \`$SHA\` — $(git log -1 --format='%s' "$SHA")"
  echo "- scanned: $STARTED by \`security-scanner\`"
  echo "- session: ${SESSION:-n/a}"
  echo
  if [[ -n "$V" ]]; then
    printf '%s\n' "$RESULT"
  else
    echo "SECURITY_VERDICT: unknown"
    echo "SUMMARY: The scanner did not return a verdict. Raw output follows."
    echo
    echo '```'
    tail -40 "$OUT"
    echo '```'
  fi
} > "$REPORT"
echo "${V:-unknown}" > "$VERDICT.tmp" && mv "$VERDICT.tmp" "$VERDICT"
rm -f "$OUT"

print_result
