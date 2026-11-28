#!/usr/bin/env bash
# copy-bundled-agent.sh — copy one of Omnigent's bundled agents so you can edit it.
#
# `omni polly` and `omni debby` run agents that ship inside the Omnigent
# package. To change one (its guardrails, its worker roster, its models),
# copy it out and run your copy instead. The copy comes from YOUR installed
# Omnigent, so it matches the CLI you have, not whatever upstream main has.
#
# Usage:
#   copy-bundled-agent.sh polly ~/odsc-agents/polly-gated
#   copy-bundled-agent.sh debby ~/odsc-agents/my-debby
#   copy-bundled-agent.sh --list
#
# Then: omnigent run ~/odsc-agents/polly-gated

set -euo pipefail

OMNI_BIN="$(command -v omnigent || true)"
if [[ -z "$OMNI_BIN" ]]; then
  echo "error: omnigent is not on PATH. See omnigent/labs/01-install-and-setup.md" >&2
  exit 2
fi
OMNI_PY="$(head -1 "$(realpath "$OMNI_BIN")" | sed 's/^#!//')"
EXAMPLES="$("$OMNI_PY" -I -c 'import importlib.resources as r; print(r.files("omnigent") / "resources" / "examples")')"

if [[ "${1:-}" == "--list" || $# -eq 0 ]]; then
  echo "Bundled agents in $EXAMPLES:"
  for d in "$EXAMPLES"/*/; do [[ -f "$d/config.yaml" ]] && echo "  $(basename "$d")"; done
  [[ $# -eq 0 ]] && echo && echo "usage: $(basename "$0") <agent> <destination-dir>"
  exit 0
fi

NAME="$1"
DEST="${2:?usage: $(basename "$0") <agent> <destination-dir>}"
SRC="$EXAMPLES/$NAME"

if [[ ! -f "$SRC/config.yaml" ]]; then
  echo "error: no bundled agent named '$NAME'. Try: $(basename "$0") --list" >&2
  exit 1
fi
if [[ -e "$DEST" ]]; then
  echo "error: $DEST already exists; pick a new destination or remove it first" >&2
  exit 1
fi

mkdir -p "$(dirname "$DEST")"
cp -R "$SRC" "$DEST"
find "$DEST" -name '__pycache__' -type d -prune -exec rm -r {} +

echo "✅ Copied $NAME → $DEST"
echo "   Edit $DEST/config.yaml, then run:  omnigent run $DEST"
