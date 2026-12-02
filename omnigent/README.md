# Module 2: Omnigent, the CLI, and agents as code

*Part of the ODSC AI for Work Summit workshop materials. [Back to the main README](../README.md).*

In Module 1 you gave each agent its own worktree, so they stopped colliding on files. That still leaves every agent with its own sessions, its own permissions, and its own spend tracking. This module puts all of them under **Omnigent**.

By the end of this module you'll be able to:

- explain what a meta-harness is and where Omnigent sits relative to Claude Code, Codex, and in-house agents
- start Omnigent, launch harnesses through it, and find, resume, and export sessions from the CLI
- read and write an agent YAML file, and validate it before you run it
- run the three workshop issues through three different harnesses, each in its own worktree, all tracked in one place
- put several agents on one problem with `omni polly` and `omni debby`, and build your own multi-agent bundle

Time: about 60 minutes for the labs.

> Tested against **Omnigent 0.24.0** on macOS. Omnigent is in alpha and moves fast. If a command's output looks different from what's shown here, `omnigent <command> --help` is the source of truth.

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

### One CLI, two names

The install puts **two names for the same CLI** on your `PATH`: `omnigent` and the shorter `omni`. They're interchangeable everywhere. `omni run`, `omni claude`, and `omni usage` behave exactly like their `omnigent` versions. This workshop spells out `omnigent` so it's easy to search for, but type whichever you like.

> Commands are lowercase: `omnigent`, not `Omnigent`. macOS may accept the capitalized form because its filesystem ignores case, but Linux and CI won't.

### Three ways to start it

All three of these do the same thing in a terminal: start the local server and host daemon in the background, then open the web UI.

```bash
omni              # shortest
omnigent          # same thing
omnigent start    # the explicit form; use this one in scripts
```

`omni start` works too. Bare `omni`/`omnigent` only means "start" when you're typing in a terminal. From a script or CI job (no terminal), it prints help instead, so scripts should always say `omnigent start`. To start *and* open an agent session in one step, name the agent: `omnigent run agent.yaml`, or the shorthand `omni agent.yaml`.

> The upstream README describes bare `omnigent` as opening a chat session. In 0.24.0 it starts Omnigent in the background instead. We checked the CLI source.

### What's running

Starting Omnigent brings up three things on your machine. You rarely manage them directly, but knowing they exist makes errors readable.

| Piece | What it does | How you see it |
| --- | --- | --- |
| **Server** | Stores sessions, history, policies, and usage. Serves the web UI. | `omnigent server status`; web UI at `http://127.0.0.1:6767` |
| **Host daemon** | Registers this machine with the server and launches agents on it. | `omnigent host status` |
| **Runner** | One per session: runs the harness and streams events to the server. | Appears under the session in the web UI |

`omnigent stop` shuts everything down. Most commands (`run`, `claude`, `codex`, …) start whatever isn't running yet, so you rarely need `start` before them.

Because the server owns the state, a session started in your terminal shows up in the web UI right away, and anyone you share it with sees the same thing. That's what makes "review in one place" possible.

## 3. Two kinds of harnesses

Every harness ID falls into one of two families. The difference matters for setup and for how approvals work.

| | **Native** (`claude-native`, `codex-native`, `opencode-native`, …) | **SDK / headless** (`claude-sdk`, `codex`, `pi`, `openai-agents`, …) |
| --- | --- | --- |
| What runs | The vendor's real TUI, inside a terminal Omnigent manages (via tmux) | An agent loop inside Omnigent's runner, no TUI |
| You need | The vendor CLI installed and logged in, plus `tmux` | Model credentials (from `omnigent setup`) |
| Feels like | Using Claude Code or Codex as usual, but tracked | A custom agent defined by your YAML |
| Approval prompts | The vendor's own, in its TUI (mirrored to the web UI where the harness supports it) | Omnigent's |

Any of these can run the workshop. The demos use Claude Code (native) and the Claude Agent SDK (headless) because that's what the presenter uses; see [Bring your own harness](bring-your-own-harness.md) to use yours.

The launcher shortcuts map onto these: `omnigent claude` is `claude-native`, `omnigent codex` is `codex-native`. In an agent file you name the harness explicitly. Run `omnigent --help` for the full list of launchers, and see the [harness table in the upstream spec](https://github.com/omnigent-ai/omnigent/blob/main/docs/AGENT_YAML_SPEC.md#executor) for every ID.

## 4. Agents as code

An Omnigent **agent** is a YAML file that answers four questions: what are your instructions, which harness runs you, where do you run, and what are you allowed to do.

```yaml
name: homegrown-fixer                 # shows up in sessions, usage, and the web UI
instructions: issue-fixer.md          # or `prompt: |` inline; paths are relative to this file

executor:
  harness: claude-sdk                 # which harness runs this agent
  # model: claude-sonnet-5-5          # optional; unset = your default provider

os_env:                               # where it runs and what it can touch
  type: caller_process                # as you, on this machine
  cwd: .                              # the directory you launched from
  sandbox:
    type: none

# policies:                           # what it may do: Module 3
```

Run it with `omnigent run path/to/agent.yaml`, or the shorthand `omni path/to/agent.yaml`. Add `-p "…"` to send a first message, and in a non-interactive shell it runs that one turn and exits.

The workshop's three agents live in [`agents/`](agents/). They share one instructions file, [`issue-fixer.md`](agents/issue-fixer.md), and differ **only** in their `executor` block:

| File | Harness | Stands in for | Issue |
| --- | --- | --- | --- |
| [`claude-code.yaml`](agents/claude-code.yaml) | `claude-native` | the team on Claude Code | 1: negative quantities |
| [`codex.yaml`](agents/codex.yaml) | `codex-native` | the team on Codex | 2: discount codes |
| [`homegrown.yaml`](agents/homegrown.yaml) | `claude-sdk` | the in-house tool | 3: money formatting |
| [`hello.yaml`](agents/hello.yaml) | `claude-sdk` | — (smoke test) | — |

These are the **demo's** harnesses: the presenter's choice, and one example of mixing several. Use yours instead, or run all three issues on the one harness you have. [Bring your own harness](bring-your-own-harness.md) covers what to change alongside the harness line (the model, the reasoning effort, and what the harness needs installed).

Changing harnesses, models, or rules is now a diff in a pull request, not a setting someone changed on their laptop.

### Common parameters

The settings you'll reach for most, beyond `harness`, in a single-file agent:

```yaml
executor:
  harness: claude-sdk
  model: claude-haiku-5-5          # pin a model (cost and reproducibility)
  auth:                            # which credentials; unset = default provider
    type: api_key
    api_key: ${ANTHROPIC_API_KEY}  # expanded from your shell; never commit a real key

tools:
  reviewer:                        # a sub-agent with its own model
    type: agent
    prompt: You review diffs. Don't edit files.
    executor:
      harness: claude-sdk
      model: claude-haiku-5-5
    os_env: inherit
    max_sessions: 2

tool_groups:                       # drop framework tools this agent doesn't need
  browser: false
  memory: false
```

**Reasoning effort** goes in the bundle format, a folder whose `config.yaml` looks like this (a single file ignores it; see [Two file formats](#two-file-formats)):

```yaml
spec_version: 1
name: effort-tuned
executor:
  type: omnigent
  model: claude-sonnet-5-5
  reasoning_effort: high           # how hard it thinks
  config:
    harness: claude-sdk            # in a bundle the harness goes under executor.config
```

You can also override per run or per session without editing the file:

| Change | Per run | Mid-session (SDK harnesses, Omnigent REPL) |
| --- | --- | --- |
| Model | `omnigent run agent.yaml --model claude-sonnet-5-5` | `/model` |
| Reasoning effort | — | `/effort` (lists the options) |

Each harness accepts different effort values. Claude takes `low`–`max`, Codex takes `none`–`xhigh` (`codex-native` adds `max` and `ultra`), and Cursor and OpenCode have no effort setting at all. **[Agent parameters](agent-parameters.md)** has the full reference, the per-harness table, and real cost numbers. Worked examples are in [`agents/examples/`](agents/examples/):

| Example | Shows |
| --- | --- |
| [`model-pinned.yaml`](agents/examples/model-pinned.yaml) | a pinned model, three ways to supply credentials, trimmed tool groups |
| [`model-per-role.yaml`](agents/examples/model-per-role.yaml) | a lead and a reviewer on different models |
| [`effort-tuned/`](agents/examples/effort-tuned/) | model + reasoning effort per agent: `high` for the fix, `low` for the review |
| [`codex-effort/`](agents/examples/codex-effort/) | Codex at a pinned effort |
| [`second-opinion/`](agents/examples/second-opinion/) | one question, two answerers on different models, compared (see §6) |

### Two file formats

You'll see two shapes of agent config in the wild:

- **Single file** (`agent.yaml`, above): what the upstream README teaches, and what the three workshop agents use. Simple to read and diff.
- **Directory bundle**: a folder with `config.yaml` (it starts with `spec_version: 1`), an `AGENTS.md` that's picked up as the instructions automatically, and optional `skills/` and sub-`agents/` folders. Omnigent's bundled `polly` and `debby` use this format, and you can install a bundle for your team with `omnigent agent add`.

**They don't honor the same settings.** In 0.24.0 a single file silently ignores `reasoning_effort`, `context_window`, `params`, and `async`. We confirmed this on 0.23.0 by running the same agent both ways and reading back what each session recorded, and on 0.24.0 with Omnigent's loader. **Need reasoning effort? Use a bundle.** The [format table](agent-parameters.md#pick-a-format-first-the-one-surprise) has the details.

### Things the loader won't tell you

These came out of testing the workshop configs. Keep them in mind when you write your own.

1. **Unknown keys are silently ignored.** `modle: gpt-5` loads without error and does nothing. A misspelled harness *is* caught, with a list of valid IDs.
2. **Single files silently drop several documented settings**: `reasoning_effort`, `context_window`, `params`, `async`, and a sub-agent's `reasoning_effort`. Use a bundle for those.
3. **Some settings that look like run limits aren't**: `timeout`, `max_iterations`, `permission_mode`, `yolo` are dropped in single files. Limits belong in **policies** (Module 3).
4. **A harness may reject an effort value that loads fine.** `reasoning_effort: max` loads on `codex`, but `codex` only goes up to `xhigh`.
5. **`${VAR}` isn't expanded in sandbox paths**, and `write_paths` must be relative paths inside the workspace (no absolute paths, `~`, or `..`).

[`scripts/check-agent.sh`](scripts/check-agent.sh) validates single files and bundles with Omnigent's own loader, shows each agent's model and effort, and warns about 1–4:

```
$ omnigent/scripts/check-agent.sh omnigent/agents/*.yaml omnigent/agents/examples/*/
✓ omnigent/agents/claude-code.yaml  [file] name=claude-code-fixer  harness=claude-native  model=default  effort=default  policies=none
…
✓ omnigent/agents/examples/effort-tuned  [bundle] name=effort-tuned  harness=claude-sdk  model=claude-sonnet-5-5  effort=high  policies=none
    └ sub-agent reviewer: harness=claude-sdk  model=claude-haiku-5-5  effort=low
```

## 5. Why `sandbox: none`?

Omnigent can wrap an agent in an OS sandbox (`darwin_seatbelt` on macOS, `bubblewrap` on Linux) that limits writes to `write_paths`. It's natural to want "this agent can only write inside its worktree." Two things get in the way today:

- **A worktree's git data lives outside the worktree.** Its index and new objects are written under the *main* checkout's `.git/` (`shop-api/.git/worktrees/<name>/`). `write_paths` can't point there, since it only accepts paths inside the workspace. So a sandboxed agent can edit files but can't `git add` or `git commit`.
- **The sandbox hides `.git` too.** Hidden files in the workspace are blocked unless the sandbox lists them in `cwd_allow_hidden`, so by default git can't even open the repository: `fatal: not a git repository`. With `cwd_allow_hidden: [".git"]`, a sandboxed agent committed in an ordinary checkout. In a worktree it still failed (`fatal: not a git repository: (null)`) for the reason above. On our Mac, Xcode's `/usr/bin/git` couldn't start inside the sandbox at all, because the sandbox blocks Xcode's own files.

> Sandboxed `claude-sdk` does start on macOS in 0.24.0. In 0.23.0 it failed with `EPERM … open '/tmp/claude-<uid>'`. 0.24.0 also refuses, at startup, any sandbox policy a harness can't enforce, and `sandbox: type: none` opts out. If an existing uv install has trouble starting sandboxed agents after the upgrade, the release notes suggest `uv tool upgrade --reinstall --link-mode copy omnigent`.

So the workshop agents use `sandbox: type: none`, the same choice Omnigent's own `polly` makes for its coding sub-agents that work in worktrees. The layers that do the work here are:

| Layer | Stops | Module |
| --- | --- | --- |
| Git worktree | agents overwriting each other's files and branches | 1 |
| Instructions (`issue-fixer.md`) | an agent *meaning* to wander, stash, or push | 2 |
| Omnigent policies | an agent *actually* overspending, running too many at once, or pushing unreviewed | 3 |

The middle row is the weakest, and you'll see why in Lab 4. In our test run the agent was told to start its commit message with `Issue 3:` and didn't. Instructions are a request. Policies are enforced.

## 6. Many agents on one problem: polly and debby

Everything so far puts one agent on each problem. Omnigent also ships two agents that put **several agents on one problem**, and both are a single command away:

```bash
omni polly        # a coding tech lead: plans, delegates to coding agents in worktrees, routes cross-vendor review
omni debby        # a brainstorming partner with two heads (Claude and GPT) that answer side by side
```

Both take every `run` option: `omni polly -p "…"` for a headless run, `--model`, `--resume`, and so on. `omnigent run` with no agent at all launches polly when a Claude credential is configured.

### 🐙 polly: the workshop, automated

Polly does what Modules 1 and 2 have you do by hand, and **writes no code herself**:

1. **Checks the roster.** On her first turn she asks the host which of her seven workers can actually boot (`claude_code`, `codex`, `opencode`, `cursor`, `hermes`, `agy`, `pi`) and says which are missing and why.
2. **Plans** the goal into independent tasks.
3. **Gives each task its own worktree**: `git worktree add .worktrees/<task> -b polly/<task>`, tracked in `.polly/registry.json`.
4. **Dispatches** an implementer to each worktree in parallel. Native workers are real Claude Code or Codex TUIs, and you can open and take over any of them from the web UI's Subagents panel.
5. **Re-runs the tests herself** on each branch rather than trusting the worker's report.
6. **Routes each diff to a reviewer from a different vendor**, so Codex reviews Claude Code's work and the other way round.
7. Her instructions have each implementer open its own PR when the repo has a remote. **You merge**; polly never does. (We've only run her on the remote-less sandbox, where she commits to local branches instead. See Lab 5.)

We ran `omni polly` on the sandbox with "fix issues 1 and 3 in parallel" on a machine where only Claude was installed. In about two minutes she created both worktrees and branches, had two Claude Code workers fix the issues in parallel, re-ran each branch's tests (5 and 24 passing), and left `main` untouched. The session cost **$0.86**. She also said plainly that **neither diff was cross-vendor reviewed**, because no second vendor could boot. Cross-vendor review needs at least two vendors installed and signed in.

Three things to know before you point polly at a real repository:

| | What polly does | Why it matters |
| --- | --- | --- |
| **Worktree location** | Inside the repo, in `.worktrees/`, hidden through `.git/info/exclude` | Different from Module 1's sibling layout. `.git/info/exclude` applies to your clone only, so other tools and other clones still see the folders. |
| **Pushes** | Her bundled `blast_radius` guardrail has `gate_pushes: false`. Force-push, `rm -rf /`, and hard-resets to a remote are **denied**, but plain `git push` and `gh pr merge` are **not gated**. | With a remote configured, nothing in her guardrails stops her workers from pushing branches or opening PRs without asking. (This comes from her config, not from a live run with a remote.) Turning on her push gate isn't a fix yet: ask policies stop her native workers instead of waiting (Module 3 §6). |
| **Fan-out** | `spawn_bounds` caps her at 6 dispatches per turn | A built-in concurrency limit: work goes out in waves, not as an unbounded fleet. |

These guardrails live in her config, so you can change them. [`scripts/copy-bundled-agent.sh`](scripts/copy-bundled-agent.sh) copies polly out of your installed Omnigent so you can, for example, require approval before every push. Lab 5 walks through it.

### 🟠🔵 debby: two answers, side by side

Debby sends **every** question to two sub-agents in parallel, Claude (`claude-sdk`) and GPT (`codex`), then lays the answers out with a "where they agree and differ" section. Type `/debate` and the two critique each other for a round (or as many as you ask for) before she writes a synthesis.

She needs **both** a Claude and an OpenAI provider. Without the second one she still answers, reports `the codex harness isn't installed or configured on this host`, and gives you Claude's half.

### Build your own

Both are ordinary [bundles](agent-parameters.md#pick-a-format-first-the-one-surprise): a lead agent whose `tools.agents` lists sub-agent folders, each with its own harness, model, and effort. [`agents/examples/second-opinion/`](agents/examples/second-opinion/) is a small debby-style bundle that works with **one vendor**. It sends each question to `careful` (Sonnet, high effort) and `quick` (Haiku, low effort) and compares the answers. In our run on the sandbox, both read the code before answering, and the session cost $0.11.

| Pattern | Bundled agent | Workshop example | Use it for |
| --- | --- | --- | --- |
| **Fan-out and review**: split the work, one worker per task, independent review | `omni polly` | the three workshop agents, run by hand (Lab 4) | Parallel independent changes |
| **Side by side**: same question, several answerers, compare | `omni debby` | [`second-opinion/`](agents/examples/second-opinion/) | Design decisions, reviews, "is this right?" |
| **Lead and reviewer**: one does, one checks | — | [`effort-tuned/`](agents/examples/effort-tuned/), [`model-per-role.yaml`](agents/examples/model-per-role.yaml) | Spending effort where mistakes are expensive |
| **Gatekeepers**: an agent wired into your workflow | — | [`repo-agents/`](../repo-agents/README.md): a PR reviewer, and a security scanner on every commit through git hooks | Review and security checks that run without anyone remembering to ask |

## 7. Labs

| Lab | You'll practice |
| --- | --- |
| [Lab 1: Install and set up](labs/01-install-and-setup.md) | Installing Omnigent, connecting credentials, starting the server, finding the web UI |
| [Lab 2: CLI tour](labs/02-cli-tour.md) | Launching Claude Code through Omnigent in a worktree; finding, resuming, and exporting sessions; usage and costs |
| [Lab 3: Your first agent file](labs/03-first-agent.md) | Writing, validating, breaking, and running an agent YAML; swapping harnesses |
| [Lab 4: One agent per issue](labs/04-agent-per-issue.md) | Running the three workshop agents in their worktrees and reviewing them in one place |
| [Lab 5: Many agents, one problem](labs/05-multi-agent.md) | Running polly and debby, building a side-by-side agent, and copying polly to gate pushes |

The one-page reference is in the **[cheatsheet](cheatsheet.md)**. Every command and flag in the CLI, grouped by task, is in the **[command guide](command-guide.md)**.

---

**Next:** [Module 3: Putting them together, with guardrails](../guardrails/README.md) adds policies to cap spend, cap how many workers start at once, and require approval before any push, and triggers each one live.
