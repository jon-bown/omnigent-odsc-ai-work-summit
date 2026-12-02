# Omnigent cheatsheet

*ODSC AI for Work Summit: Module 2 quick reference (Omnigent 0.24). Every command and flag: [command guide](command-guide.md). Using a harness other than the demo's Claude: [bring your own harness](bring-your-own-harness.md).*

## Two names, one CLI

`omnigent` and `omni` are the same CLI; every command below works with either. Keep it lowercase.

## Start it (any of these)

| Command | Does |
| --- | --- |
| `omni` | Start the server + host in the background, open the web UI (interactive terminal only) |
| `omnigent` | Same as `omni` |
| `omnigent start` (or `omni start`) | Same, and works in scripts and CI too |
| `omni agent.yaml` | Shorthand for `omnigent run agent.yaml`: start if needed, then open that agent |

In a script or CI job, bare `omni`/`omnigent` prints help instead. Starting again while running is harmless.

## Lifecycle

| Command | Does |
| --- | --- |
| `omnigent setup` | Pick model providers and credentials per harness |
| `omnigent stop` | Stop the local server and every host daemon |
| `omnigent server status` | Is the server up? Which port? How many live sessions? |
| `omnigent host status` | Is this machine registered and online? |
| `omnigent diagnose` | Read-only environment snapshot for bug reports |
| `omnigent upgrade [--check]` | Upgrade in place (waits for running sessions) |

Web UI: **http://127.0.0.1:6767** (each session: `/c/<session-id>`)

## Launch a harness directly

| Command | Harness |
| --- | --- |
| `omnigent claude` | Claude Code (`claude-native`) |
| `omnigent codex` | Codex (`codex-native`) |
| `omnigent opencode` / `pi` / `goose` / `qwen` / … | see `omnigent --help` |
| `omnigent claude -p "…"` | Open the TUI with a first prompt |

## Run an agent file

| Command | Does |
| --- | --- |
| `omnigent run agent.yaml` | Interactive session with that agent |
| `omnigent run agent.yaml -p "…" < /dev/null` | One turn, print the reply, exit (scripts/CI) |
| `omnigent run agent.yaml -c` | Continue this agent's most recent conversation |
| `omnigent run agent.yaml --resume <id>` | Resume a specific conversation |
| `omnigent run agent.yaml --model <m>` | Override the model for this run (there is no effort flag) |
| `omnigent run agent-dir/` | Run a bundle (a folder with `config.yaml`) |
| `omnigent agent add <dir\|yaml\|owner/repo>` | Install an agent for your account (shows in the new-session picker) |
| `omnigent agent list` / `remove <name>` | Manage installed agents |

## Many agents on one problem

| Command | Does |
| --- | --- |
| `omni polly` | Coding tech lead: plans, one worktree + implementer per task (`.worktrees/<task>`, branch `polly/<task>`), cross-vendor review, you merge |
| `omni polly -p "…" < /dev/null` | Same, headless (waits up to 30 min for workers) |
| `omni debby` | Every question to Claude **and** GPT in parallel, answers side by side (needs both providers) |
| `/debate` (inside debby) | The two heads critique each other, then synthesize |
| `omnigent run` (no agent) | Launches polly when a Claude credential is configured |
| `omnigent/scripts/copy-bundled-agent.sh polly ~/odsc-agents/polly-gated` | Copy polly or debby to edit their guardrails, roster, or models |

Polly's defaults: `blast_radius` with `gate_pushes: false` (force-push, `rm -rf /`, and hard-reset to a remote are denied; **plain `git push` and `gh pr merge` aren't gated**), and `spawn_bounds` capping dispatches at 6 per turn. State: `.polly/registry.json`. `.worktrees/` and `.polly/` are hidden through `.git/info/exclude` (this clone only). Before gating her pushes, read the [current limits](../guardrails/README.md#6-current-limits-read-before-you-promise-anything).

## Sessions and spend

| Command | Does |
| --- | --- |
| `omnigent resume <id>` | Reopen a stored session in the right harness |
| `omnigent attach <id>` | Join a session that's already running (never starts one) |
| `omnigent session export --id <id> --output f.jsonl` | Portable transcript |
| `omnigent session import …` | Load a transcript |
| `omnigent usage [--limit N] [--json]` | Cost today / 7d / 30d, and per session |

## Config

| Command | Does |
| --- | --- |
| `omnigent config list` | Effective defaults and which file each came from; credentials per harness |
| `omnigent config set key=value` | Project level: `.omnigent/config.yaml` in the **cwd** |
| `omnigent config set --global key=value` | User level: `~/.omnigent/config.yaml` |
| `omnigent config unset key` | Remove a default |

Keys: `default_agent`, `harness`, `model`, `server`, `auto_open_conversation`.

## In-session commands (Omnigent REPL, SDK harnesses)

| Command | Does |
| --- | --- |
| `/model` | Show or switch the model for this session |
| `/effort` | List effort options, or set one for this session |
| `/help` | Everything else |

Native harnesses (`omnigent claude`, `omnigent codex`) use their own TUI's commands.

## Agent YAML: single file

```yaml
name: my-agent
description: One line for humans and for lead agents.
instructions: AGENTS.md          # or: prompt: |
executor:
  harness: claude-sdk            # claude-native, codex, codex-native, opencode-native, pi, …
  model: claude-haiku-5-5        # optional; unset = default provider
  auth:                          # optional; unset = default provider
    type: provider               # or api_key (api_key: ${VAR}) or databricks (profile: …)
    name: claude-subscription    # a name from `omnigent config list`
os_env:
  type: caller_process
  cwd: .
  sandbox:
    type: none                   # or auto (seatbelt / bwrap); write_paths must be relative
tools:
  reviewer:                      # inline sub-agent with its own harness and model
    type: agent
    prompt: You review diffs.
    executor: { harness: claude-sdk, model: claude-haiku-5-5 }
    os_env: inherit
    max_sessions: 2
tool_groups: { browser: false, memory: false }
timers: false
policies: {}                     # Module 3
```

## Agent YAML: bundle (needed for reasoning effort)

```
my-agent/
├── config.yaml
├── AGENTS.md                    ← instructions, picked up automatically
└── agents/reviewer/config.yaml  ← sub-agent with its own model + effort
```

```yaml
spec_version: 1
name: my-agent
executor:
  type: omnigent
  model: claude-sonnet-5-5
  reasoning_effort: high
  context_window: 200000         # optional
  config:
    harness: claude-sdk          # harness lives here in a bundle
params:
  issue_file: { type: string, default: issues/001-negative-quantity.md }
tools:
  agents: [reviewer]
```

## Reasoning effort by harness

| Harness | Values |
| --- | --- |
| `claude-sdk`, `claude-native` | `low` `medium` `high` `xhigh` `max` |
| `codex` | `none` `minimal` `low` `medium` `high` `xhigh` |
| `codex-native`, `pi` | `none` `minimal` `low` `medium` `high` `xhigh` `max` `ultra` |
| `copilot` | `low` `medium` `high` `xhigh` |
| `cursor`, `opencode-native`, `goose`, `antigravity` | — (no setting) |

Validate without running (single files and bundles): `omnigent/scripts/check-agent.sh my-agent.yaml my-agent/`. Full reference: [agent-parameters.md](agent-parameters.md).

## Gotchas

- Unknown keys are silently ignored. So are `executor.timeout`, `max_iterations`, `permission_mode`, and `yolo` in single-file YAML.
- **Single files silently ignore `reasoning_effort`**, `context_window`, `params`, and `async`. Use a bundle ([details](agent-parameters.md#pick-a-format-first-the-one-surprise)).
- An effort value can load fine and still be wrong for the harness (`max` on `codex`). `check-agent.sh` flags it.
- Folder sub-agents in a bundle need their own `os_env`; `os_env: inherit` only works for inline sub-agents in a single file.
- `--harness claude-native` (or any native harness) can't be combined with an agent file. Set the harness in the YAML.
- `cwd: .` means "where you ran the command." `cd` into the worktree first.
- A project `config set` inside a worktree creates an untracked `.omnigent/` that only that worktree sees.
- Sandboxed agents can't commit from a worktree: git's index and objects live in the main checkout's `.git/` ([why `sandbox: none`](README.md#5-why-sandbox-none)).

