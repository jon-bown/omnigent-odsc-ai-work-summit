# Lab 2: CLI tour

**Goal:** Use a coding agent *through* Omnigent inside a worktree, then find, resume, export, and cost that session from the CLI. The demo uses Claude Code; use whichever agent you have.
**Time:** ~10 minutes.

Start from a fresh sandbox. Module 1's labs merge and clean up their branches, so its sandbox won't have the worktree this lab needs. Run this **from the repo root**:

```bash
export PATH="$PWD/worktrees/scripts:$PWD/omnigent/scripts:$PATH"
setup-sandbox.sh --force
cd ~/odsc-worktrees-sandbox/shop-api
wt-new.sh agent/issue-1-negative-qty
```

> `setup-sandbox.sh --force` **deletes and rebuilds** `~/odsc-worktrees-sandbox`, including any worktrees and branches you still have there from an earlier lab. It only ever touches that one folder.

## 1. Launch a harness through Omnigent

Go into the worktree and start Claude Code through Omnigent:

```bash
cd ~/odsc-worktrees-sandbox/shop-api-worktrees/agent-issue-1-negative-qty
omnigent claude          # or your agent's launcher: omnigent codex, omnigent opencode, omnigent pi, …
```

It's the normal Claude Code TUI (or your agent's own). Ask it something harmless:

> What's in this directory, and which issue files exist? Don't change anything.

Now switch to the web UI tab (http://127.0.0.1:6767). The same session is there, live, with the same messages.

Exit Claude Code (`/exit` or Ctrl-D). Note the session ID it printed, or copy it from the web UI URL (`…/c/<session-id>`).

`omnigent codex`, `omnigent opencode`, `omnigent pi`, and the rest work the same way. Run `omnigent --help` to see every launcher.

## 2. Resume it

```bash
omnigent resume <session-id>
```

`resume` checks which harness the session used and reopens it the right way. A `claude-native` session reopens in Claude Code with its history. With no ID, `omnigent claude --resume` opens a picker of your Claude Code sessions.

`resume` reopens a stored session. `omnigent attach <session-id>` joins one that's **already running**, for example one a teammate started and shared with you. `attach` never starts anything. If the session isn't live, it says so.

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

This is the first payoff. Claude Code, Codex, and your YAML agents all report into the **same** table. For scripts and dashboards, use `omnigent usage --json`.

## 4. Export a transcript

```bash
omnigent session export --id <session-id> --output issue-1-session.jsonl
```

That gives you a portable JSONL record of the whole session: messages, tool calls, and metadata, including which agent ran. You can attach it to a PR, archive it for an audit, or `omnigent session import` it somewhere else.

## 5. Defaults: user vs. project

`omnigent config` works like `git config`. User-level settings live in `~/.omnigent/config.yaml`; project-level settings live in `.omnigent/config.yaml` **in the current directory** and win over user-level ones.

```bash
omnigent config set default_agent=hello            # project level, in the cwd
omnigent config list                               # shows which file each value came from
git status --short                                 # ?? .omnigent/
omnigent config unset default_agent
```

> **Worktree gotcha:** run `config set` inside a worktree and the setting exists **only in that worktree**, as an untracked `.omnigent/` folder. An agent that runs `git add -A` will happily commit it. Either commit project config on `main` on purpose, so every worktree inherits it, or add `.omnigent/` to `.gitignore`. Use `omnigent config set --global …` for settings that should follow you everywhere.

## 6. Stopping

```bash
omnigent stop          # stops the server and every host daemon on this machine
omnigent start         # brings them back
```

Sessions and history survive a stop. They're in the server's database, not in the processes.

## What you just saw

- One CLI fronts many harnesses. `omnigent claude` is still Claude Code, but now it's recorded, viewable in the web UI, resumable, and costed.
- Sessions belong to the server, not to your terminal, so they can be resumed, attached to, exported, and shared.
- Usage from every harness lands in one table.

**Next:** [Lab 3: Your first agent file](03-first-agent.md)
