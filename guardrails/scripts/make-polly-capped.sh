#!/usr/bin/env bash
# make-polly-capped.sh — a copy of Omnigent's polly that starts at most N workers per wave.
#
# For Module 3's fan-out demo. It copies the polly bundled with your installed
# Omnigent and changes only:
#   - spawn_bounds.max_dispatches_per_turn: 6 -> N (default 2)
#   - name: polly -> polly-capped
#
# What it does NOT add, on purpose: a spend warning or a push gate. Those are
# "ask" policies, and in testing an ask never let polly's native Claude Code
# workers carry on (0.23.0: they stopped; 0.24.0: cancelled even after approval;
# see guardrails/README.md §6). The guarded single agent in Lab 3 shows both.
#
# Usage:
#   make-polly-capped.sh [DEST] [N]       default DEST: ~/odsc-agents/polly-capped, N: 2
# Then, from the sandbox repo:
#   omnigent run ~/odsc-agents/polly-capped

set -euo pipefail

DEST="${1:-$HOME/odsc-agents/polly-capped}"
N="${2:-2}"
[[ "$N" =~ ^[1-9][0-9]*$ ]] || { echo "error: N must be a positive whole number, got: $N" >&2; exit 2; }
COPY="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../omnigent/scripts" && pwd)/copy-bundled-agent.sh"

"$COPY" polly "$DEST" >/dev/null
N="$N" perl -pi -e 's/^(\s+max_dispatches_per_turn:)\s*\d+/$1 $ENV{N}/' "$DEST/config.yaml"
perl -pi -e 's/^name: polly$/name: polly-capped/' "$DEST/config.yaml"

grep -q "max_dispatches_per_turn: $N\$" "$DEST/config.yaml" \
  || { echo "error: couldn't set max_dispatches_per_turn in $DEST/config.yaml; has polly's config changed?" >&2; exit 1; }
echo "✅ $DEST: polly, at most $N worker(s) per wave"
"$(dirname "$COPY")/check-agent.sh" "$DEST" | head -1
