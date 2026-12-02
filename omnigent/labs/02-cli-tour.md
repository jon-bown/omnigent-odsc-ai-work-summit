# Lab 2: CLI tour

**Goal:** Use a coding agent *through* Omnigent inside a worktree, then find, resume, export, and cost that session from the CLI. The demo uses Claude Code; use whichever agent you have.
**Time:** ~10 minutes.

Start from a fresh sandbox (Module 1's labs clean up the worktree this lab needs). **From the repo root**:

```bash
export PATH="$PWD/worktrees/scripts:$PWD/omnigent/scripts:$PATH"
setup-sandbox.sh --force
cd ~/odsc-worktrees-sandbox/shop-api
wt-new.sh agent/issue-1-negative-qty
```

> `setup-sandbox.sh --force` **deletes and rebuilds** `~/odsc-worktrees-sandbox`, including any worktrees and branches you still have there from an earlier lab. It only ever touches that one folder.

## 1. Launch a harness through Omnigent

```bash
cd ~/odsc-worktrees-sandbox/shop-api-worktrees/agent-issue-1-negative-qty
omnigent claude          # or your agent's launcher: omnigent codex, omnigent opencode, omnigent pi, …
```

It's the normal TUI. Ask it something harmless:

> What's in this directory, and which issue files exist? Don't change anything.

Switch to the web UI (http://127.0.0.1:6767): the same session is there, live.

Exit Claude Code (`/exit` or Ctrl-D). Note the session ID it printed, or copy it from the web UI URL (`…/c/<session-id>`). Every launcher: `omnigent --help`.

## 2. Resume it

```bash
omnigent resume <session-id>
```

`resume` reopens a stored session in the harness it used: a `claude-native` session reopens in Claude Code with its history. With no ID, `omnigent claude --resume` opens a picker of your Claude Code sessions.

`omnigent attach <session-id>` joins a session that's **already running**, such as one a teammate shared. It never starts anything; if the session isn't live, it says so.

## 3. See what it cost

```bash
omnigent usage
```

Your numbers will differ. The shape looks like this:

```
Costs are best-effort estimates; consult your provider for actual billing.

Summary
  Today        $0.31
  Last 7 days  $0.31
  …
Per session (last 10)
 Session ID                         Model              Cost
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
 39cc43b76967491ebe615c6726eb786d   claude-opus-5-5   $0.16
 …
```

Claude Code, Codex, and your YAML agents all report into the **same** table. For scripts and dashboards: `omnigent usage --json`.

## 4. Export a transcript

```bash
omnigent session export --id <session-id> --output issue-1-session.jsonl
```

A portable JSONL record of the session: messages, tool calls, and metadata, including which agent ran. Attach it to a PR, archive it for an audit, or `omnigent session import` it elsewhere.

## 5. Defaults: user vs. project

`omnigent config` works like `git config`: user level in `~/.omnigent/config.yaml`, project level in `.omnigent/config.yaml` **in the current directory**, which wins.

```bash
omnigent config set default_agent=hello            # project level, in the cwd
omnigent config list                               # shows which file each value came from
git status --short                                 # ?? .omnigent/
omnigent config unset default_agent
```

> **Worktree gotcha:** `config set` inside a worktree creates an untracked `.omnigent/` **only in that worktree**, and an agent running `git add -A` will commit it. Commit project config on `main` on purpose (so every worktree inherits it), or add `.omnigent/` to `.gitignore`. Use `omnigent config set --global …` for settings that follow you everywhere.

## 6. Stopping

```bash
omnigent stop          # stops the server and every host daemon on this machine
omnigent start         # brings them back
```

Sessions and history survive a stop: they're in the server's database, not the processes.

## What you just saw

- `omnigent claude` is still Claude Code, but now recorded, visible in the web UI, resumable, and costed.
- Sessions belong to the server, not your terminal, and usage from every harness lands in one table.


**Next:** [Lab 3: Your first agent file](03-first-agent.md)
