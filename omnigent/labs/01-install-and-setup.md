# Lab 1: Install and set up Omnigent

**Goal:** Omnigent installed, connected to at least one model provider, and the web UI open.
**Time:** ~10 minutes (do this before the workshop if you can; it involves downloads and sign-ins).

## 1. Prerequisites

| Tool | Why | Check |
| --- | --- | --- |
| `git` | worktrees (Module 1) | `git --version` |
| `uv` | installs Omnigent (the installer offers to set it up) | `uv --version` |
| Python 3.12+ | Omnigent's runtime (uv can provide it) | `uv python list` |
| `tmux` | required for native harnesses (`omnigent claude`, `omnigent codex`, `omnigent opencode`, …) | `tmux -V` |
| Node.js 22+ and `npm` | used to install harness CLIs | `node --version` |
| **Your** coding agent's CLI | the harness you'll use. The demo uses Claude Code (Issue 1) and Codex (Issue 2); any [supported harness](../bring-your-own-harness.md) works | `claude --version`, `codex --version`, `opencode --version`, … |

Install `tmux` with `brew install tmux` (macOS) or `sudo apt install tmux` (Debian/Ubuntu).

You need **one** harness, not the demo's two. If you don't have Claude Code or Codex, or can't use them at work, use the agent you do have: [Bring your own harness](../bring-your-own-harness.md) shows what to change.

## 2. Install Omnigent

The upstream one-liner installs Omnigent and offers to install missing tools:

```bash
curl -fsSL https://raw.githubusercontent.com/omnigent-ai/omnigent/main/scripts/install_oss.sh | sh
```

If you'd rather not pipe a script to `sh`, install with uv directly:

```bash
uv tool install --python 3.12 omnigent
```

Or with Homebrew: `brew install omnigent-ai/tap/omnigent`.

Check it:

```bash
omnigent --version        # e.g. omnigent 0.24.0
omni --version            # same CLI, shorter name
```

> **Already have an older Omnigent?** The workshop targets 0.24.0. Run `omnigent upgrade` (it waits for running sessions to finish). The 0.24.0 release notes say an existing uv install may need `uv tool upgrade --reinstall --link-mode copy omnigent`.

> **`omnigent` and `omni` are the same CLI.** The install puts both names on your `PATH`, and every command in this workshop works with either: `omni setup`, `omni run`, `omni usage`, and so on. The docs spell out `omnigent`. Type whichever you like, but keep it lowercase.

## 3. Connect your model credentials

```bash
omnigent setup
```

This walks you through picking a provider for each harness family: a Claude or ChatGPT subscription you're already logged into, an API key, a local model, or a gateway. It picks up credentials already in your environment (`ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, or a logged-in `claude`/`codex` CLI) and offers them as the default.

Then confirm what Omnigent will use:

```bash
omnigent config list
```

You should see something like:

```
Credentials (by harness)
  Claude
    🎟️ subscription claude-subscription via claude CLI ✓ default
  Codex
    …
```

At least one harness needs a `✓ default` provider. The workshop's agent files default to Claude because the demo does; if yours is different, see [Bring your own harness](../bring-your-own-harness.md).

## 4. Start Omnigent and open the web UI

Any one of these works:

```bash
omni              # shortest
omnigent          # same thing
omnigent start    # explicit; the form to use in scripts
```

Each one starts the local server and host daemon in the background, then opens the web UI at **http://127.0.0.1:6767**. `omni start` works too.

Bare `omni` or `omnigent` means "start" only when you type it in a terminal. In a script or CI job it prints help instead, so scripts should always say `omnigent start`. Running it again when Omnigent is already up is harmless.

Check on them any time:

```bash
omnigent server status    # Background server: running at http://127.0.0.1:6767 …
omnigent host status      # mode=local … process=online host=online
```

Keep the web UI open in a browser tab. Every session you start in the rest of the workshop shows up there.

## 5. Smoke test

From the root of this repo, run the smallest agent with a one-shot prompt:

```bash
omnigent run omnigent/agents/hello.yaml -p "Reply with exactly: hello from omnigent" < /dev/null
```

```
omnigent: Starting up…
…
Omnigent session: http://127.0.0.1:6767/c/7612171aaee04036914735116a3aec2a
hello from omnigent
```

With `-p` and no interactive terminal (`< /dev/null`), `omnigent run` sends that one message, prints the reply, and exits. Open the session link and you'll find the same conversation in the web UI.

## If something goes wrong

| Symptom | Try |
| --- | --- |
| `command not found: omnigent` | Open a new shell, or add `~/.local/bin` to `PATH` |
| No `✓ default` provider | Run `omnigent setup` again |
| Native harness fails to start | `tmux -V`: tmux must be installed |
| Session won't start, mentions HTTP 401 or stale hosts | `omnigent stop`, then `omnigent start` |
| `omnigent` with no arguments just prints help | You're not in an interactive terminal (a script, CI, or a piped shell). Use `omnigent start` |
| Anything else | `omnigent diagnose` prints a read-only environment snapshot |

**Next:** [Lab 2: CLI tour](02-cli-tour.md)
