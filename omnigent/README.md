# Module 2: Omnigent, the CLI, and agents as code

*Part of the ODSC AI for Work Summit workshop materials. [Back to the main README](../README.md).*

In Module 1 you gave each agent its own worktree, so they stopped colliding on files. That still leaves every agent with its own sessions, its own permissions, and its own spend tracking. This module puts all of them under **Omnigent**.

By the end of this module you'll be able to:

- explain what a meta-harness is and where Omnigent sits relative to Claude Code, Codex, and in-house agents
- start Omnigent, launch harnesses through it, and find, resume, and export sessions from the CLI
- read and write an agent YAML file, and validate it before you run it
- run the three workshop issues through three different harnesses, each in its own worktree, all tracked in one place

Time: about 45 minutes for the labs.

> Tested against **Omnigent 0.23.0** on macOS. Omnigent is in alpha and moves fast. If a command's output looks different from what's shown here, `omnigent <command> --help` is the source of truth.

---

## 1. What a meta-harness is

A **harness** is the program that wraps a model and turns it into an agent: the loop, the tools, the permission prompts, the session history. Claude Code is a harness. So is Codex. So is the script your platform team wrote on top of an SDK.

A **meta-harness** sits one level up. It doesn't replace those harnesses. It launches them and keeps the things every team would otherwise rebuild per tool in one place:

```
                ┌───────────────────────── Omnigent ──────────────────────────┐
                │  sessions & history  ·  policies  ·  usage & cost  ·  web UI │
                └───────┬──────────────────────┬───────────────────────┬──────┘
                        │                      │                       │
                 claude-native            codex-native             claude-sdk
                 (Claude Code TUI)        (Codex TUI)              (YAML-defined agent)
                        │                      │                       │
          shop-api-worktrees/        shop-api-worktrees/      shop-api-worktrees/
          agent-issue-1-…            agent-issue-2-…          agent-issue-3-…
```

Each agent still runs its own way. What changes is that you look in **one** place to see what's running, what it cost, and what it's allowed to do.

## 2. The moving parts

Running `omnigent` for the first time starts three things on your machine. You rarely manage them directly, but knowing they exist makes errors readable.

| Piece | What it does | How you see it |
| --- | --- | --- |
| **Server** | Stores sessions, history, policies, and usage. Serves the web UI. | `omnigent server status`; web UI at `http://127.0.0.1:6767` |
| **Host daemon** | Registers this machine with the server and launches agents on it. | `omnigent host status` |
| **Runner** | One per session: runs the harness and streams events to the server. | Appears under the session in the web UI |

`omnigent start` brings up the server and host in the background; `omnigent stop` shuts everything down. Most commands start what they need automatically.

Because the server owns the state, a session started in your terminal shows up in the web UI right away, and anyone you share it with sees the same thing. That's what makes "review in one place" possible.

## 3. Two kinds of harnesses

Every harness ID falls into one of two families. The difference matters for setup and for how approvals work.

| | **Native** (`claude-native`, `codex-native`, `opencode-native`, …) | **SDK / headless** (`claude-sdk`, `codex`, `pi`, `openai-agents`, …) |
| --- | --- | --- |
| What runs | The vendor's real TUI, inside a terminal Omnigent manages (via tmux) | An agent loop inside Omnigent's runner, no TUI |
| You need | The vendor CLI installed and logged in, plus `tmux` | Model credentials (from `omnigent setup`) |
| Feels like | Using Claude Code or Codex as usual, but tracked | A custom agent defined by your YAML |
| Approval prompts | The vendor's own, in its TUI (mirrored to the web UI where the harness supports it) | Omnigent's |

The launcher shortcuts map onto these: `omnigent claude` is `claude-native`, `omnigent codex` is `codex-native`. In an agent file you name the harness explicitly. Run `omnigent --help` for the full list of launchers, and see the [harness table in the upstream spec](https://github.com/omnigent-ai/omnigent/blob/main/docs/AGENT_YAML_SPEC.md#executor) for every ID.

## 4. Agents as code

An Omnigent **agent** is a YAML file that answers four questions: what are your instructions, which harness runs you, where do you run, and what are you allowed to do.

```yaml
name: homegrown-fixer                 # shows up in sessions, usage, and the web UI
instructions: issue-fixer.md          # or `prompt: |` inline; paths are relative to this file

executor:
  harness: claude-sdk                 # which harness runs this agent
  # model: …                          # optional; unset = your default provider

os_env:                               # where it runs and what it can touch
  type: caller_process                # as you, on this machine
  cwd: .                              # the directory you launched from
  sandbox:
    type: none

# policies:                           # what it may do: Module 3
```

Run it with `omnigent run path/to/agent.yaml`. Add `-p "…"` to send a first message, and in a non-interactive shell it runs that one turn and exits.

The workshop's three agents live in [`agents/`](agents/). They share one instructions file, [`issue-fixer.md`](agents/issue-fixer.md), and differ **only** in their `executor` block:

| File | Harness | Stands in for | Issue |
| --- | --- | --- | --- |
| [`claude-code.yaml`](agents/claude-code.yaml) | `claude-native` | the team on Claude Code | 1: negative quantities |
| [`codex.yaml`](agents/codex.yaml) | `codex-native` | the team on Codex | 2: discount codes |
| [`homegrown.yaml`](agents/homegrown.yaml) | `claude-sdk` | the in-house tool | 3: money formatting |
| [`hello.yaml`](agents/hello.yaml) | `claude-sdk` | — (smoke test) | — |

Changing harnesses, models, or rules is now a diff in a pull request, not a setting someone changed on their laptop.

### Two file formats

You'll see two shapes of agent config in the wild:

- **Single-file YAML** (above): what the upstream README and spec teach, and what this workshop uses.
- **Directory bundle**: a folder with `config.yaml` (it starts with `spec_version: 1`), an `AGENTS.md`, and optional `skills/` and sub-`agents/`. Omnigent's bundled `polly` and `debby` agents use this format. It's useful for packaging an agent with skills and installing it for your team with `omnigent agent add`. We won't need it today.

### Things the loader won't tell you

These came out of testing the workshop configs. Keep them in mind when you write your own.

1. **Unknown keys are silently ignored.** `modle: gpt-5` loads without error and does nothing. A misspelled harness *is* caught, with a list of valid IDs.
2. **Some settings that look like they belong in `executor:` are dropped in single-file YAML**: `timeout`, `max_iterations`, `permission_mode`, `yolo`. Limits belong in **policies** (Module 3).
3. **`${VAR}` isn't expanded in sandbox paths**, and `write_paths` must be relative paths inside the workspace (no absolute paths, `~`, or `..`).

[`scripts/check-agent.sh`](scripts/check-agent.sh) validates files with Omnigent's own loader and warns about the first two:

```
$ omnigent/scripts/check-agent.sh omnigent/agents/*.yaml
✓ omnigent/agents/claude-code.yaml  name=claude-code-fixer  harness=claude-native  model=default provider  policies=none
✓ omnigent/agents/codex.yaml  name=codex-fixer  harness=codex-native  model=default provider  policies=none
…
```

## 5. Why `sandbox: none`?

Omnigent can wrap an agent in an OS sandbox (`darwin_seatbelt` on macOS, `bubblewrap` on Linux) that limits writes to `write_paths`. It's natural to want "this agent can only write inside its worktree." Two things get in the way today:

- **A worktree's git data lives outside the worktree.** Its index and new objects are written under the *main* checkout's `.git/` (`shop-api/.git/worktrees/<name>/`). `write_paths` can't point there, since it only accepts paths inside the workspace. So a sandboxed agent can edit files but can't `git add` or `git commit`.
- **On macOS, sandboxed `claude-sdk` failed to start in our testing** (Omnigent 0.23.0), with `EPERM: operation not permitted, open '/tmp/claude-501'`: the Claude CLI's temp directory isn't granted.

So the workshop agents use `sandbox: type: none`, the same choice Omnigent's own `polly` makes for its coding sub-agents that work in worktrees. The layers that do the work here are:

| Layer | Stops | Module |
| --- | --- | --- |
| Git worktree | agents overwriting each other's files and branches | 1 |
| Instructions (`issue-fixer.md`) | an agent *meaning* to wander, stash, or push | 2 |
| Omnigent policies | an agent *actually* overspending, running too many at once, or pushing unreviewed | 3 |

The middle row is the weakest, and you'll see why in Lab 4. In our test run the agent was told to start its commit message with `Issue 3:` and didn't. Instructions are a request. Policies are enforced.

## 6. Labs

| Lab | You'll practice |
| --- | --- |
| [Lab 1: Install and set up](labs/01-install-and-setup.md) | Installing Omnigent, connecting credentials, starting the server, finding the web UI |
| [Lab 2: CLI tour](labs/02-cli-tour.md) | Launching Claude Code through Omnigent in a worktree; finding, resuming, and exporting sessions; usage and costs |
| [Lab 3: Your first agent file](labs/03-first-agent.md) | Writing, validating, breaking, and running an agent YAML; swapping harnesses |
| [Lab 4: One agent per issue](labs/04-agent-per-issue.md) | Running the three workshop agents in their worktrees and reviewing them in one place |

The one-page reference is in the **[cheatsheet](cheatsheet.md)**.

---

**Next:** Module 3 (coming soon) adds policies to these same three files to cap spend, limit how many agents run at once, and require approval before any push. Then you launch all three together and trigger each policy live.
