#!/usr/bin/env bash
# check-agent.sh — validate Omnigent agent YAML files without starting a session.
#
# Uses Omnigent's own loader (the same one `omnigent run` uses), so a file that
# passes here will parse at launch. It also warns about keys the loader silently
# ignores: a typo like `modle:` loads fine and then does nothing.
#
# Usage:
#   check-agent.sh omnigent/agents/*.yaml

set -euo pipefail

if [[ $# -eq 0 ]]; then
  echo "usage: $(basename "$0") <agent.yaml> [more.yaml ...]" >&2
  exit 2
fi

# Find the Python interpreter that has Omnigent installed (uv tool or pipx),
# by reading the shebang of the `omnigent` entry point.
OMNI_BIN="$(command -v omnigent || true)"
if [[ -z "$OMNI_BIN" ]]; then
  echo "error: omnigent is not on PATH. See omnigent/labs/01-install-and-setup.md" >&2
  exit 2
fi
OMNI_PY="$(head -1 "$(realpath "$OMNI_BIN")" | sed 's/^#!//')"

exec "$OMNI_PY" -I - "$@" <<'PY'
import sys
from pathlib import Path

import yaml
from omnigent.spec import load

# Keys documented for single-file agent YAML in docs/AGENT_YAML_SPEC.md
# (Omnigent 0.23). Anything else loads without error and is then ignored.
# Note: `timeout`, `max_iterations`, `permission_mode`, and `yolo` look like
# executor settings but are dropped in this format, so they're flagged too.
TOP = {"name", "description", "prompt", "instructions", "executor", "tools",
       "policies", "params", "os_env", "terminals", "async", "cancellable",
       "timers", "spawn", "tool_groups", "skills"}
EXECUTOR = {"harness", "model", "reasoning_effort", "auth", "connection",
            "context_window"}

failed = 0
for arg in sys.argv[1:]:
    path = Path(arg)
    try:
        spec = load(path, expand_env=False)
    except Exception as exc:  # report every file, don't stop at the first
        failed += 1
        print(f"✗ {path}\n    {str(exc).splitlines()[0][:300]}")
        continue

    raw = yaml.load(path.read_text(), Loader=yaml.BaseLoader) or {}
    warnings = [f"unknown top-level key '{k}' (ignored)" for k in raw if k not in TOP]
    if isinstance(raw.get("executor"), dict):
        warnings += [f"unknown executor key '{k}' (ignored)"
                     for k in raw["executor"] if k not in EXECUTOR]

    model = spec.executor.model or "default provider"
    policies = [p.name for p in (spec.guardrails.policies or [])] if spec.guardrails else []
    print(f"✓ {path}  name={spec.name}  harness={spec.executor.harness_kind}  "
          f"model={model}  policies={policies or 'none'}")
    for w in warnings:
        print(f"    ⚠ {w}")

sys.exit(1 if failed else 0)
PY
