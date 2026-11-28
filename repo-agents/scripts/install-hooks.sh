#!/usr/bin/env bash
# install-hooks.sh — install (or remove) the security-scanner git hooks.
#
#   post-commit  scans each new commit in the background
#   pre-push     scans anything not yet scanned and blocks high/critical findings
#
# Hooks live in the repository's shared git directory, so ONE install covers
# the main checkout and every worktree, including worktrees that agents
# (for example polly's workers) create later.
#
# Usage:
#   install-hooks.sh [repo-path]               install into repo-path (default: current repo)
#   install-hooks.sh --uninstall [repo-path]   remove them
#
# Existing hooks that this script didn't install are never overwritten.

set -euo pipefail

MARKER="omnigent-repo-agents hook"
UNINSTALL=0
[[ "${1:-}" == "--uninstall" ]] && { UNINSTALL=1; shift; }
[[ "${1:-}" == "-h" || "${1:-}" == "--help" ]] && { sed -n '2,17p' "$0"; exit 0; }
REPO="${1:-.}"

AGENTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOKS="$(git -C "$REPO" rev-parse --path-format=absolute --git-path hooks)"
mkdir -p "$HOOKS"

for name in post-commit pre-push; do
  dest="$HOOKS/$name"
  if [[ -e "$dest" ]] && ! grep -q "$MARKER" "$dest"; then
    echo "skip   $name: an existing hook that this script didn't install is at $dest" >&2
    echo "       merge it by hand (call $AGENTS_DIR/hooks/$name from it) or move it aside." >&2
    continue
  fi
  if [[ $UNINSTALL -eq 1 ]]; then
    [[ -e "$dest" ]] && rm -f "$dest" && echo "removed $dest"
    continue
  fi
  template="$(cat "$AGENTS_DIR/hooks/$name")"
  printf '%s\n' "${template//__REPO_AGENTS_DIR__/$AGENTS_DIR}" > "$dest"
  chmod +x "$dest"
  echo "installed $dest"
done

if [[ $UNINSTALL -eq 0 ]]; then
  echo
  echo "Every commit in this repo and its worktrees is now scanned in the background."
  echo "Check results with: $AGENTS_DIR/scripts/security-status.sh"
fi
