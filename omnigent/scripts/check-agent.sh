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
#   - a model the chosen harness can't run (for example a Claude model on a Codex
#     harness: the usual mistake after swapping harnesses)
#   - a harness that isn't installed or signed in on THIS machine, when a local
#     Omnigent server is running (set OMNI_CHECK_READINESS=0 to skip this)
#
# Usage:
#   check-agent.sh                      # every workshop agent (omnigent/agents/ and its examples/)
#   check-agent.sh <agent.yaml | agent-dir> [...]

set -euo pipefail

if [[ $# -eq 0 ]]; then
  # No arguments: check the workshop's own agents, from the repo root, so the
  # paths print the same wherever this is run from.
  cd "$(dirname "${BASH_SOURCE[0]}")/../.."
  set -- omnigent/agents/*.yaml omnigent/agents/examples/*
fi

# The Python interpreter Omnigent is installed in (uv tool, pipx, Homebrew, venv).
OMNI_PY="$("$(dirname "${BASH_SOURCE[0]}")/omni-python.sh")"

exec "$OMNI_PY" -I - "$@" <<'PY'
import json
import os
import socket
import sys
import urllib.request
from pathlib import Path

import yaml
from omnigent.spec import load

# Internal modules: a newer Omnigent may move them. If so, skip those two checks
# and keep the loader-based check working.
try:
    from omnigent.harness_availability import harness_launch_availability
except ImportError:
    harness_launch_availability = None
try:
    from omnigent.models.model_override import model_family_mismatch
except ImportError:
    model_family_mismatch = None
from omnigent.util.reasoning_effort import efforts_for_harness

ORDER = ("none", "minimal", "low", "medium", "high", "xhigh", "max", "ultra")

# Verified against Omnigent 0.24.0 by loading and running agents (see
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


def family_warning(model, harness, who):
    """Omnigent's own rule for which model ids a harness can run."""
    if not model or model_family_mismatch is None:
        return []
    reason = model_family_mismatch(harness, model)
    if not reason:
        return []
    reason = reason.split(". Use the ")[0]          # drop polly-specific advice
    return [f"{who}{reason}. Change `model:`, or remove it to use your provider's default"]


def host_readiness():
    """Which harnesses this machine can launch, from the local Omnigent server (or None)."""
    if os.environ.get("OMNI_CHECK_READINESS", "1") == "0" or harness_launch_availability is None:
        return None
    url = os.environ.get("OMNI_CHECK_SERVER", "http://127.0.0.1:6767").rstrip("/")
    try:
        with urllib.request.urlopen(f"{url}/v1/hosts", timeout=2) as r:
            hosts = json.load(r).get("hosts") or []
    except Exception:
        return None
    mine = [h for h in hosts if h.get("name") == socket.gethostname()] or (hosts if len(hosts) == 1 else [])
    return mine[0].get("configured_harnesses") if mine else None


READINESS = host_readiness()


def readiness_warning(harness, who):
    if READINESS is None:
        return []
    ok, reason = harness_launch_availability(harness, READINESS)
    if ok is False:
        hint = {"binary-missing": "its CLI isn't installed",
                "needs-auth": "it isn't signed in",
                "unconfigured": "it isn't set up (run `omnigent setup`)"}.get(reason, reason or "not ready")
        return [f"{who}harness '{harness}' can't run on this machine yet: {hint}"]
    return []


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
    warnings += family_warning(ex.model, ex.harness_kind, "")
    warnings += readiness_warning(ex.harness_kind, "")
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
        warnings += family_warning(sub_model, sub.executor.harness_kind, f"sub-agent {sub.name}: ")
        warnings += readiness_warning(sub.executor.harness_kind, f"sub-agent {sub.name}: ")

    for w in warnings:
        print(f"    ⚠ {w}")

if model_family_mismatch is None:
    print("  (skipped the model/harness check: this Omnigent version doesn't have model_family_mismatch)")
if harness_launch_availability is None:
    print("  (skipped the installed-harness check: this Omnigent version doesn't have harness_launch_availability)")
elif READINESS is None and os.environ.get("OMNI_CHECK_READINESS", "1") != "0":
    print("  (skipped the installed-harness check: no local Omnigent server; start one with `omnigent start`)")
sys.exit(1 if failed else 0)
PY
