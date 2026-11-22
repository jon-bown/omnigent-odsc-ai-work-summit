# Omnigent cheatsheet

*ODSC AI for Work Summit: Module 2 quick reference (Omnigent 0.23). `omni` is a shorter alias for `omnigent`.*

## Lifecycle

| Command | Does |
| --- | --- |
| `omnigent setup` | Pick model providers and credentials per harness |
| `omnigent start` / `omnigent stop` | Start / stop the local server and host daemon (background) |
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
| `omnigent run agent.yaml --model <m>` | Override the model for this run |
| `omnigent agent add <dir\|yaml\|owner/repo>` | Install an agent for your account (shows in the new-session picker) |
| `omnigent agent list` / `remove <name>` | Manage installed agents |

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

## Agent YAML skeleton

```yaml
name: my-agent
instructions: AGENTS.md          # or: prompt: |
executor:
  harness: claude-sdk            # claude-native, codex, codex-native, opencode-native, pi, …
  model: …                       # optional
os_env:
  type: caller_process
  cwd: .
  sandbox:
    type: none                   # or auto (seatbelt / bwrap); write_paths must be relative
policies: {}                     # Module 3
```

Validate without running: `omnigent/scripts/check-agent.sh my-agent.yaml`

## Gotchas

- Unknown keys are silently ignored. `executor.timeout`, `max_iterations`, `permission_mode`, and `yolo` are ignored in single-file YAML.
- `--harness claude-native` (or any native harness) can't be combined with an agent file. Set the harness in the YAML.
- `cwd: .` means "where you ran the command." `cd` into the worktree first.
- A project `config set` inside a worktree creates an untracked `.omnigent/` that only that worktree sees.
- Sandboxed agents can't commit from a worktree: git's index and objects live in the main checkout's `.git/`.
