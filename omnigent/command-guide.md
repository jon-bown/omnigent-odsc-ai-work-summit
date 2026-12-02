# Omnigent command guide

*ODSC AI for Work Summit: Module 2 reference. [Back to Module 2](README.md).*

Every command in the **Omnigent 0.24.0** CLI, grouped by what you're trying to do, with the flags worth knowing. The [cheatsheet](cheatsheet.md) is the one-page version for the labs. This guide is the full map.

- **`omnigent` and `omni` are the same CLI.** Use either for every command below. Keep it lowercase.
- ✅ means we ran the command while building these materials. Everything else comes from the CLI's own `--help`. When in doubt, `omnigent <command> --help` is the source of truth.

---

## I want to…

| …do this | Command |
| --- | --- |
| start Omnigent and open the web UI | `omni` · `omnigent` · `omnigent start` |
| stop everything | `omnigent stop` |
| use Claude Code or Codex, tracked by Omnigent | `omni claude` · `omni codex` |
| run an agent I defined in YAML | `omni run agent.yaml` (or just `omni agent.yaml`) |
| run one turn from a script or CI | `omni run agent.yaml -p "…" < /dev/null` |
| put several agents on one problem | `omni polly` · `omni debby` |
| pick up where I left off | `omni resume <id>` · `omni run agent.yaml -c` |
| see what I've spent | `omni usage` |
| save a transcript | `omni session export --id <id> -o file.jsonl` |
| change my defaults or credentials | `omni setup` · `omni config set …` |
| find out why something broke | `omni diagnose` · `omni debug logs` |

---

## Start, stop, and status

| Command | What it does | |
| --- | --- | --- |
| `omni` / `omnigent` (no arguments) | In an interactive terminal, the same as `omnigent start`. With no terminal (a script or CI), it **prints help instead**. | ✅ |
| `omnigent start` | Starts the local server and registers this machine as a host, in the background, then opens the web UI. Harmless to run again. | ✅ |
| `omnigent stop` | Stops every host daemon and the background server. Sessions and history are kept. | |
| `omnigent server status` | Is the background server up, and on which port? | ✅ |
| `omnigent host status` | Is this machine registered and online? Add `--sessions` for a session table, `--json` for scripts. | ✅ |
| `omnigent host stop-session <id>…` | Stop specific sessions without stopping anything else. | |
| `omnigent host stop` | Stop host sessions, then the daemon. The server stays up, so the web UI and history remain available. | |

**`start` flags:** `--no-open` (don't open a browser; env `OMNIGENT_HOST_NO_OPEN=1`) · `--open-in-desktop` (use the desktop app; env `OMNIGENT_HOST_OPEN_IN_DESKTOP=1`) · `--non-interactive` (fail instead of opening a sign-in page; use it in scripts) · `--server <url>` (host on a remote server instead of a local one).

**`stop` flags:** `--force` (continue past failures; SIGKILL daemons that ignore SIGTERM).

The web UI is at **http://127.0.0.1:6767**, and each session's page is `/c/<session-id>`.

<details>
<summary>Running the server yourself (port, database, behind a proxy)</summary>

`omnigent server` with no subcommand runs the server in the foreground. Useful flags: `-p/--port` (default `6767`), `--host` (default `127.0.0.1`), `--database-uri` (default: SQLite under the data directory), `--agent <dir>` (pre-register an agent; repeatable), `--execution-timeout` (seconds per agent run; default `7200`), `--base-path /prefix` (behind a reverse proxy), `--background`, and `-c/--config <file>`. `omnigent server stop` stops the background server and the local host daemon.

`omnigent host enable` / `disable` install or remove the host as a per-user system service, so it starts at login.
</details>

---

## Launch a coding agent through Omnigent

Each launcher opens that vendor's real TUI in a terminal Omnigent manages, and records the session (CLI, web UI, history, usage). They need the vendor's CLI installed and signed in, plus `tmux`.

| Launcher | Agent | Its own flags (beyond the common ones) |
| --- | --- | --- |
| `omni claude` | Claude Code | `-p "…"` first prompt · `--smart-routing` (server picks the model from your first message) · `--use-native-config` (use your own Claude Code login and settings instead of the configured provider) |
| `omni codex` | Codex | `--model` · `-p` · `--smart-routing` |
| `omni opencode` | OpenCode | `--model` |
| `omni agy` | Antigravity | `--model` |
| `omni devin` | Devin | `--model` · `--effort low…max` · `--permission-mode` · `--sandbox` · `-p` |
| `omni kiro` | Kiro | `--model` · `--effort` · `--agent` · `--trust-tools <tool>` · `--trust-all-tools` · `-p` |
| `omni goose`, `omni hermes`, `omni kimi`, `omni qwen`, `omni pi` | Goose, Hermes, Kimi Code, Qwen Code, Pi | — |

**Common to all launchers:** `-r/--resume [<id>]` (no id opens a picker) · `--server <url>` (run against a remote Omnigent server).

**Bundled multi-agent agents** take every [`run`](#run-an-agent-you-defined) option:

| Command | What it is | |
| --- | --- | --- |
| `omni polly` | Coding tech lead. Plans the work, gives each task its own worktree and implementer, routes cross-vendor review. You merge. | ✅ |
| `omni debby` | Every question goes to Claude **and** GPT; you get both answers side by side. `/debate` makes them critique each other. Needs both providers. | ✅ |

See [Module 2 §6](README.md#6-many-agents-on-one-problem-polly-and-debby) for what they do and how to change their guardrails.

---

## Run an agent you defined

```bash
omnigent run path/to/agent.yaml      # a single-file agent
omnigent run path/to/agent-dir/      # a bundle (folder with config.yaml)
omni path/to/agent.yaml              # shorthand: a .yaml file or a path as the first argument means `run`
```

| Flag | What it does | |
| --- | --- | --- |
| `-p, --prompt "…"` | Send this as the first message. With no interactive terminal (`< /dev/null`), runs that turn, prints the reply, and exits. | ✅ |
| `--model <m>` | Override the model for this run. There's no effort flag; use the bundle format or `/effort`. | ✅ |
| `-c, --continue` | Continue this agent's most recent conversation | |
| `-r, --resume [<id>]` | Resume a conversation (no id opens a picker) | |
| `--fork <id>` | Fork an existing session and continue on the copy | |
| `--harness <h>` | Run with a different headless harness, such as `claude-sdk`, `codex`, or `pi`. Native harnesses can't be combined with an agent file; set those in the YAML. | ✅ |
| `--system-prompt "…"` | Instructions to use for the agent | |
| `--no-session` | Use a fresh, temporary session store (nothing saved) | |
| `--log` | Write a JSON dump of the conversation to `~/.omnigent/logs/` on exit | |
| `--server <url>` | Run against a remote server; tools still run on your machine | |
| `--agent <name>` | With `--server`, start an agent already registered there | |

`omnigent run` with **no agent** launches polly when a Claude credential is configured.

**Headless runs, for scripts and CI:**

```bash
OMNIGENT_HEADLESS_TIMEOUT_S=600 omnigent run agent/ -p "Fix issues/003-money-formatting.md." < /dev/null
```

The output ends with the agent's final reply, and the `Omnigent session: http://…/c/<id>` line gives you the session id for `usage` and `session export`. Headless runs wait up to 30 minutes for asynchronous work such as sub-agents. `OMNIGENT_HEADLESS_TIMEOUT_S` changes that wait. ✅

---

## Sessions: resume, attach, share, archive

| Command | What it does | |
| --- | --- | --- |
| `omnigent resume <id>` | Reopen a stored session in the right harness. A `claude-native` session reopens in Claude Code; for other kinds it tells you the `run --resume` command. With no id it opens a picker, which needs `--server`. | |
| `omnigent attach <id>` | Join a session that's **already running**, for example one a teammate shared. It never starts anything. | |
| `omnigent session export --id <id> [-o file.jsonl]` | Write a portable JSONL transcript: messages, tool calls, and metadata, including the agent, harness, model, and reasoning effort. | ✅ |
| `omnigent session import -i file.jsonl [--title "…"]` | Load an exported transcript as a session | |
| `omnigent session create --agent claude -m "…"` | New in 0.24.0. Start a session with no terminal: it queues the first message, prints the session id, and exits. Follow it in the web UI or with `omnigent claude --resume`. Use `--agent-id` to run a registered agent, and `--message-file -` to read the message from stdin. `--permission-mode` refuses modes that skip approval. | |
| `omnigent import --harness claude --last 5` | Import your existing local chats from a coding agent (`claude`, `codex`, `kimi`, `kiro`, `opencode`, `pi`, `qwen`, or `all` with `--last`). Use `--session <native-id>` for one specific chat and `--force` to re-import. | |

---

## Agents for your account

| Command | What it does | |
| --- | --- | --- |
| `omnigent agent add <source>` | Install an agent so it appears in the web UI's new-session picker. The source can be a folder, a YAML file, a `.tar.gz`, or a GitHub repo (`owner/repo[/path][@agent]`, or a github.com URL). Re-adding replaces your copy. | |
| `omnigent agent add owner/repo --list` | List the agents in a GitHub repo without installing any | |
| `omnigent agent list` | Your installed agents: name, version, harness, id | ✅ |
| `omnigent agent remove <name or id>` | Remove one (`-y` skips the confirmation) | |

For a folder, `agent add` resolves `${VAR}` references from your shell. A YAML file or tarball is uploaded as is, and a GitHub repo's `${VAR}`s are never resolved from your shell.

---

## Defaults and credentials

| Command | What it does | |
| --- | --- | --- |
| `omnigent setup` | Interactive: choose a provider and credentials for each harness family | |
| `omnigent config list` | Effective defaults (and which file each comes from), plus credentials per harness | ✅ |
| `omnigent config set key=value…` | Set **project** defaults in `.omnigent/config.yaml` in the **current directory** | ✅ |
| `omnigent config set --global key=value…` | Set **user** defaults in `~/.omnigent/config.yaml` | |
| `omnigent config unset [--global] key…` | Remove defaults | ✅ |

**Keys:** `default_agent` · `harness` · `model` · `auto_open_conversation` · `server` · `session_title_instructions`. Project settings win, except that `server` and `session_title_instructions` are **user-level only** (`--global`); a project-level `server` is ignored.

> Running `config set` inside a worktree creates an untracked `.omnigent/` folder that only that worktree sees. Commit project config on `main` deliberately, or add `.omnigent/` to `.gitignore`.

`omnigent config cloud save | import | show | onboard` syncs portable defaults with a server. It needs `--server` or a configured server.

---

## Usage and cost

| Command | What it does | |
| --- | --- | --- |
| `omnigent usage` | Spend today, last 7 and 30 days, all time, and a per-session table | ✅ |
| `omnigent usage --limit 25` | More rows in the per-session table (default 10) | ✅ |
| `omnigent usage --json` | Everything as JSON: daily costs, and each session's cost broken out by model | ✅ |

Costs are Omnigent's estimates. Your provider's bill is authoritative.

```bash
# The five most expensive recent sessions
omnigent usage --json | python3 -c "
import json, sys
for s in sorted(json.load(sys.stdin)['sessions'], key=lambda s: -s['cost_usd'])[:5]:
    print(f\"\${s['cost_usd']:7.2f}  {s['id'][:8]}  {(s.get('title') or '')[:60]}\")"
```

---

## Remote servers, sandboxes, and chat integrations

| Command | What it does |
| --- | --- |
| `omnigent login <server-url>` | Sign in to a remote Omnigent server (password, browser OIDC, or a Databricks workspace, detected automatically). It also makes that server your user-level default. |
| `omnigent run agent.yaml --server <url>` | Run on a remote server; tools and terminals still run on your machine |
| `omnigent host --server <url> [--background]` | Register this machine as a host for a remote server |
| `omnigent sandbox create --provider <p> --server <url>` | Provision a cloud sandbox and ship Omnigent into it. Providers: `databricks`, `modal`, `daytona`, `blaxel`, `boxlite`, `microsandbox`, `cwsandbox`, `islo`, `e2b`, `gensee`, `openshell`, `kubernetes`, `agent_sandbox`, `lambda_microvm` |
| `omnigent sandbox connect --provider <p> --sandbox-id <id> --server <url>` | Register an existing sandbox as a host |
| `omnigent integration slack [--background]` | Run the `@omnigent` Slack bot. Then use `status`, `logs [-f]`, or `stop`. |

None of these are part of the workshop. They're how a team moves from one laptop to a shared server.

---

## Maintenance and troubleshooting

| Command | What it does | |
| --- | --- | --- |
| `omnigent --version` | Installed version | ✅ |
| `omnigent diagnose [--json]` | Read-only environment snapshot for bug reports: CLI, Python, OS, server version, auth source | ✅ |
| `omnigent debug logs` | The last 50 lines of the latest runner log | |
| `omnigent debug logs --list` | Every log file, with size and time | ✅ |
| `omnigent debug logs --session <id> [-n 0]` | All runner logs for one session (`-n 0` = whole file) | |
| `omnigent debug logs --type server -f` | Follow the server log (`--type runner\|host\|server\|cli`) | |
| `omnigent upgrade --check` | Is a newer release available? (exits non-zero if so) | |
| `omnigent upgrade [--dry-run] [--target-version X]` | Upgrade in place. It waits for running sessions to finish unless you pass `--force`. | |
| `omnigent doctor [--deep] [--json]` | Maintenance checks and one-off migrations | |
| `omnigent extensions list` / `doctor <id>` | Inspect installed web-UI extensions | ✅ |
| `omnigent uninstall --dry-run` | See what an uninstall would remove (`cli`, `state`, `desktop-data`, or `all`) | |

**Flags that go before any command:** `--debug` (verbose logs) · `--log-to-stderr` (mirror process logs to your terminal) · `--profiling` (time the CLI itself). For example: `omnigent --debug run agent.yaml`.

**When a session won't start**, try these in order:
1. `omnigent server status` and `omnigent host status`.
2. `omnigent stop && omnigent start`. This clears stale host processes, which is the fix the CLI suggests for HTTP 401 tunnel errors.
3. `omnigent debug logs --session <id>`.
4. `omnigent diagnose` for a bug report.

---

## Inside a session (Omnigent's REPL)

These work in `omnigent run` sessions on SDK harnesses. Native TUIs (`omni claude`, `omni codex`) use their own commands.

| Command | What it does |
| --- | --- |
| `/model` | Show or switch the model for this session |
| `/effort` | List reasoning-effort options, or set one for this session |
| `/context` · `/compact` | Show context-window use · compact the context now |
| `/new` · `/clear` | Start a new conversation (`/clear` also clears the screen) |
| `/switch` · `/fork` · `/history` | List or switch conversations · fork this one into a new session · show history |
| `/cancel` | Cancel the current response |
| `/theme light` · `/theme dark` | Terminal theme |
| `/logs` · `/report` | Zip this session's logs · open a pre-filled GitHub issue |
| `/help` · `/quit` | Help · exit |

---

## Environment variables

| Variable | Effect | |
| --- | --- | --- |
| `OMNIGENT_HEADLESS_TIMEOUT_S` | How long a headless `-p` run waits for asynchronous work (default 30 minutes) | ✅ |
| `OMNIGENT_HOST_NO_OPEN=1` | Don't open a browser on start (same as `--no-open`) | |
| `OMNIGENT_HOST_OPEN_IN_DESKTOP=1` | Open the desktop app instead of a browser | |
| `OMNIGENT_SESSION_ENV_PASSTHROUGH=A,B` | Forward the named variables from your shell into the session you're launching (sessions run under the host daemon, which may not share your shell's environment) | |
| `OMNIGENT_CLAUDE_PATH` | The Claude Code executable `omni claude` should run | |
| `OMNIGENT_CLAUDE_STARTUP_PROFILE=1` | Print Claude startup timing (same as `--profile-startup`) | |

---

**See also:** the [cheatsheet](cheatsheet.md) for the lab commands on one page · [agent parameters](agent-parameters.md) for everything in an agent file · the [upstream docs](https://github.com/omnigent-ai/omnigent) for what's changed since 0.24.0.
