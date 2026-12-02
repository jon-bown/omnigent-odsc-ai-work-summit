# Lab 1: Install and set up Omnigent

**Goal:** Omnigent installed, connected to at least one model provider, and the web UI open.
**Time:** ~10 minutes. Do it before the workshop if you can: it involves downloads and sign-ins.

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

You need **one** harness, not the demo's two. No Claude Code or Codex? Use the agent you have: [Bring your own harness](../bring-your-own-harness.md) shows what to change.

## 2. Install Omnigent

The upstream one-liner also offers to install missing tools:

```bash
curl -fsSL https://raw.githubusercontent.com/omnigent-ai/omnigent/main/scripts/install_oss.sh | sh
```

Or, without piping a script to `sh`, use uv:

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

> `omnigent` and `omni` are the same CLI; the docs spell out `omnigent`. Keep it lowercase. See [One CLI, two names](../README.md#one-cli-two-names).

## 3. Connect your model credentials

```bash
omnigent setup
```

Pick a provider for each harness family: a Claude or ChatGPT subscription you're logged into, an API key, a local model, or a gateway. Credentials already in your environment (`ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, or a logged-in `claude`/`codex` CLI) are offered as the default.

Confirm what Omnigent will use:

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

At least one harness needs a `✓ default` provider. The workshop's agent files default to Claude, as the demo does.

## 4. Start Omnigent and open the web UI

Any one of these:

```bash
omni              # shortest
omnigent          # same thing
omnigent start    # explicit; the form to use in scripts
```

Each starts the local server and host daemon in the background, then opens the web UI at **http://127.0.0.1:6767**. `omni start` works too. In a script or CI job, bare `omni`/`omnigent` prints help instead, so scripts should say `omnigent start`. Running it again is harmless.

Check on them:

```bash
omnigent server status    # Background server: running at http://127.0.0.1:6767 …
omnigent host status      # mode=local … process=online host=online
```

Keep the web UI open in a tab; every session in the rest of the workshop shows up there.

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

With `-p` and no interactive terminal (`< /dev/null`), `omnigent run` sends one message, prints the reply, and exits. The session link shows the same conversation in the web UI.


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
