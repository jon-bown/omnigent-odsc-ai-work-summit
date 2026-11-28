#!/usr/bin/env bash
# check-agent.sh — validate Omnigent agents without starting a session.
#
# Accepts both agent formats:
#   - a single-file agent:   my-agent.yaml
#   - a directory bundle:    my-agent/   (contains config.yaml with spec_version: 1)
#
# Uses Omnigent's own loader (the same one `omnigent run` uses), so an agent
# that passes here will parse at launch. On top of that it warns about the
# things the loader accepts silently and then ignores:
#   - unknown keys (a typo like `modle:` loads fine and does nothing)
#   - settings that only the bundle format honors (reasoning_effort, params, …)
#   - a reasoning_effort value the chosen harness doesn't accept
#
# Usage:
#   check-agent.sh omnigent/agents/*.yaml omnigent/agents/examples/*

set -euo pipefail

if [[ $# -eq 0 ]]; then
  echo "usage: $(basename "$0") <agent.yaml | agent-dir> [...]" >&2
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
from omnigent.util.reasoning_effort import efforts_for_harness

ORDER = ("none", "minimal", "low", "medium", "high", "xhigh", "max", "ultra")

# Verified against Omnigent 0.23.0 by loading and running agents (see
# omnigent/agent-parameters.md). Keys outside these sets load without error
# and are then ignored.
SINGLE_TOP = {"name", "description", "prompt", "instructions", "executor", "tools",
              "policies", "os_env", "terminals", "timers", "tool_groups", "skills",
              "spawn", "cancellable"}
SINGLE_EXECUTOR = {"harness", "model", "auth", "connection"}
# Keys that look right in a single file but only take effect in a bundle.
BUNDLE_ONLY = {"reasoning_effort", "context_window", "params", "async"}

BUNDLE_TOP = SINGLE_TOP | {"spec_version", "params", "async", "guardrails", "llm",
                           "interaction", "compaction"}
BUNDLE_EXECUTOR = {"type", "harness", "model", "reasoning_effort", "auth", "connection",
                   "context_window", "timeout", "max_iterations", "config", "profile"}


def effort_warning(effort, harness, who):
    if not effort:
        return []
    allowed = efforts_for_harness(harness)
    if not allowed:
        return [f"{who}harness '{harness}' has no reasoning-effort setting, so "
                f"reasoning_effort: {effort} won't apply"]
    if effort not in allowed:
        ok = " ".join(e for e in ORDER if e in allowed)
        return [f"{who}harness '{harness}' doesn't accept reasoning_effort: {effort} "
                f"(accepts: {ok})"]
    return []


def raw_config(path: Path) -> tuple[dict, bool]:
    """Return (raw YAML mapping, is_bundle)."""
    if path.is_dir():
        cfg = path / "config.yaml"
        return (yaml.load(cfg.read_text(), Loader=yaml.BaseLoader) or {}) if cfg.exists() else {}, True
    return yaml.load(path.read_text(), Loader=yaml.BaseLoader) or {}, False


def single_file_warnings(raw: dict) -> list[str]:
    out = []
    for k in raw:
        if k in BUNDLE_ONLY:
            out.append(f"'{k}' is ignored in a single-file agent; use the bundle format (see agent-parameters.md)")
        elif k not in SINGLE_TOP:
            out.append(f"unknown top-level key '{k}' (ignored)")
    ex = raw.get("executor")
    if isinstance(ex, dict):
        for k in ex:
            if k in BUNDLE_ONLY:
                out.append(f"executor.{k} is ignored in a single-file agent; use the bundle format (see agent-parameters.md)")
            elif k not in SINGLE_EXECUTOR:
                out.append(f"unknown executor key '{k}' (ignored)")
    tools = raw.get("tools")
    if isinstance(tools, dict):
        for name, tool in tools.items():
            sub_ex = tool.get("executor") if isinstance(tool, dict) else None
            if isinstance(sub_ex, dict) and "reasoning_effort" in sub_ex:
                out.append(f"tools.{name}.executor.reasoning_effort is ignored in a single-file agent")
    return out


def bundle_warnings(raw: dict) -> list[str]:
    out = [f"unknown top-level key '{k}' (ignored)" for k in raw if k not in BUNDLE_TOP]
    ex = raw.get("executor")
    if isinstance(ex, dict):
        out += [f"unknown executor key '{k}' (ignored)" for k in ex if k not in BUNDLE_EXECUTOR]
    return out


failed = 0
for arg in sys.argv[1:]:
    path = Path(arg)
    try:
        spec = load(path, expand_env=False)
    except Exception as exc:  # report every agent, don't stop at the first
        failed += 1
        print(f"✗ {path}\n    {str(exc).splitlines()[0][:300]}")
        continue

    raw, is_bundle = raw_config(path)
    warnings = bundle_warnings(raw) if is_bundle else single_file_warnings(raw)

    ex = spec.executor
    warnings += effort_warning(ex.reasoning_effort, ex.harness_kind, "")
    policies = [p.name for p in (spec.guardrails.policies or [])] if spec.guardrails else []
    fmt = "bundle" if is_bundle else "file"
    print(f"✓ {path}  [{fmt}] name={spec.name}  harness={ex.harness_kind}  "
          f"model={ex.model or 'default'}  effort={ex.reasoning_effort or 'default'}  "
          f"policies={policies or 'none'}")

    for sub in spec.sub_agents or []:
        sub_model = sub.executor.model or (sub.llm.model if sub.llm else None)
        print(f"    └ sub-agent {sub.name}: harness={sub.executor.harness_kind}  "
              f"model={sub_model or 'default'}  effort={sub.executor.reasoning_effort or 'default'}")
        warnings += effort_warning(sub.executor.reasoning_effort, sub.executor.harness_kind,
                                   f"sub-agent {sub.name}: ")

    for w in warnings:
        print(f"    ⚠ {w}")

sys.exit(1 if failed else 0)
PY
