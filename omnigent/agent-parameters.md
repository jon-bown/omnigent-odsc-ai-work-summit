# Agent parameters: model, reasoning effort, and the rest

*Part of [Module 2](README.md). Every example on this page was loaded with Omnigent 0.24.0's own loader. The runnable ones were run live on 0.23.0. Examples are in [`agents/examples/`](agents/examples/).*

An agent file answers four questions: **what are your instructions, which harness and model run you, where do you run, and what are you allowed to do.** This page covers the settings for the first three. "What you're allowed to do" means policies, which are Module 3.

---

## Pick a format first: the one surprise

Omnigent reads two agent formats, and **they don't honor the same settings.** The upstream spec documents `reasoning_effort` in single-file agents, but in 0.24.0 a single-file agent drops it without a word. We confirmed this on 0.23.0 by running the same agent both ways and reading back each session's recorded settings, and on 0.24.0 with Omnigent's loader.

| Setting | Single file (`agent.yaml`) | Bundle (`agent/config.yaml`) |
| --- | :---: | :---: |
| `executor.harness` | ✅ | ✅ (under `executor.config`) |
| `executor.model` | ✅ | ✅ |
| `executor.auth` | ✅ | ✅ |
| `executor.reasoning_effort` | ❌ silently ignored | ✅ |
| `executor.context_window` | ❌ silently ignored | ✅ |
| `params` | ❌ silently ignored | ✅ |
| `async` | ❌ silently ignored | ✅ |
| Sub-agent with its own harness and model | ✅ inline under `tools:` | ✅ folder under `agents/` |
| Sub-agent with its own reasoning effort | ❌ silently ignored | ✅ |

**Rule of thumb:** start with a single file. Switch to a bundle when you need reasoning effort, `params`, or per-sub-agent effort. [`check-agent.sh`](scripts/check-agent.sh) warns you when a single file sets something it will ignore:

```
✓ my-agent.yaml  [file] name=my-agent  harness=claude-sdk  model=claude-haiku-5-5  effort=default  policies=none
    ⚠ executor.reasoning_effort is ignored in a single-file agent; use the bundle format (see agent-parameters.md)
```

The two formats side by side:

<table>
<tr><th>Single file: <code>my-agent.yaml</code></th><th>Bundle: <code>my-agent/config.yaml</code></th></tr>
<tr><td>

```yaml
name: my-agent
prompt: |
  You fix small issues.

executor:
  harness: claude-sdk
  model: claude-sonnet-5-5
```

</td><td>

```yaml
spec_version: 1
name: my-agent
# prompt: optional; AGENTS.md next to
# this file is picked up automatically

executor:
  type: omnigent
  model: claude-sonnet-5-5
  reasoning_effort: high
  config:
    harness: claude-sdk
```

</td></tr>
</table>

Run either one the same way: `omnigent run my-agent.yaml` or `omnigent run my-agent/`.

---

## `executor`: harness, model, effort, credentials

### `harness`: which agent runtime

```yaml
executor:
  harness: claude-sdk        # headless Claude Agent SDK
  # harness: claude-native   # the Claude Code TUI
  # harness: codex-native    # the Codex TUI
  # harness: codex           # headless Codex
```

Native harnesses (`*-native`) need the vendor CLI and `tmux`. See [§3 of the Module 2 README](README.md#3-two-kinds-of-harnesses) and the [full harness list](https://github.com/omnigent-ai/omnigent/blob/main/docs/AGENT_YAML_SPEC.md#executor). A misspelled harness is an error, with a list of valid IDs.

### `model`: which model

```yaml
executor:
  harness: claude-sdk
  model: claude-haiku-5-5    # or claude-sonnet-5-5, claude-opus-5-5
```

- **Unset** uses the default provider you picked in `omnigent setup`. That's the most portable choice for a workshop file that many people will run.
- **Pinned** uses exactly this model, which matters for cost and reproducibility. The model must belong to the harness's family: Claude models for `claude-*`, OpenAI models for `codex*`. The IDs in this repo (`claude-haiku-5-5`, `claude-sonnet-5-5`, `claude-opus-5-5`) are the ones we tested with. If your provider doesn't offer one, use any model `omnigent setup` offered you; the examples work the same way.
- **Per run**, without editing the file: `omnigent run agent.yaml --model claude-sonnet-5-5`.
- **Mid-session** (SDK harnesses, in Omnigent's REPL): `/model`. Native TUIs have their own model switch.

Why pin? In our test runs the same one-line reply cost **$0.0011 on `claude-haiku-5-5` and $0.023–$0.030 on `claude-sonnet-5-5`**, about 20×. Over a team's month of agent runs, the model line is a budget line.

### `reasoning_effort`: how hard it thinks (bundle only)

```yaml
# my-agent/config.yaml
executor:
  type: omnigent
  model: claude-sonnet-5-5
  reasoning_effort: high
  config:
    harness: claude-sdk
```

Each harness accepts a different set of values:

| Harness | Accepted `reasoning_effort` values |
| --- | --- |
| `claude-sdk`, `claude-native` | `low` `medium` `high` `xhigh` `max` |
| `codex` | `none` `minimal` `low` `medium` `high` `xhigh` |
| `codex-native` | `none` `minimal` `low` `medium` `high` `xhigh` `max` `ultra` |
| `pi` | `none` `minimal` `low` `medium` `high` `xhigh` `max` `ultra` |
| `copilot` | `low` `medium` `high` `xhigh` |
| `cursor`, `opencode-native`, `goose`, `antigravity` | no effort setting |

- A value that no harness accepts (say `banana`) is a **load error** in a bundle: `Effort 'banana' is not supported by reasoning_effort; supported values: none, minimal, low, medium, high, xhigh, max, ultra`.
- A value the *harness* doesn't take (for example `max` on `codex`) still loads. `check-agent.sh` flags it: `harness 'codex' doesn't accept reasoning_effort: max (accepts: none minimal low medium high xhigh)`.
- **Mid-session** (SDK harnesses, in Omnigent's REPL): `/effort` shows the options and sets an override for that session.
- **Precedence:** a per-dispatch effort (one agent calling another with an explicit effort) beats the agent's `reasoning_effort`, which beats the harness CLI's own default.

**How to choose:** higher effort means more thinking tokens, so it's slower and costs more per turn, and it's usually worth it for the step where mistakes are expensive. A common split is `high` for the agent writing the fix and `low` for a reviewer checking a diff. [`examples/effort-tuned/`](agents/examples/effort-tuned/) does exactly that.

### `auth`: which credentials

Leave it out to use the default provider for that harness (`omnigent config list` shows it). Otherwise pick one:

```yaml
executor:
  auth:                      # a provider by name from ~/.omnigent/config.yaml
    type: provider
    name: claude-subscription

  # auth:                    # an API key from your environment
  #   type: api_key
  #   api_key: ${ANTHROPIC_API_KEY}

  # auth:                    # a Databricks workspace profile
  #   type: databricks
  #   profile: DEFAULT
```

`${VAR}` is expanded from your shell when you run the agent, and `omnigent run` stops with an error if the variable isn't set. **Never commit a literal key.** The point of `${VAR}` is that the file can be reviewed and shared while the secret stays out of it.

### `context_window` (bundle only)

```yaml
executor:
  context_window: 200000     # tokens, input + output
```

Only needed for a model Omnigent can't look up, for example a new model behind a gateway. Omnigent uses it for its context meter and to decide when to compact.

---

## Instructions

```yaml
prompt: |                    # inline
  You fix small issues…

instructions: issue-fixer.md # or a file, relative to the agent file; wins over prompt
```

In a bundle, leave both out and Omnigent uses `AGENTS.md` (or `CLAUDE.md`, or `.cursorrules`) from the bundle folder. Keeping instructions in Markdown makes them easy to review, and the workshop's three agents [share one file](agents/issue-fixer.md).

`description` is a one-liner for humans. It appears in the agent picker, and for sub-agents it tells the lead agent what each one is for.

---

## Where it runs: `os_env`

```yaml
os_env:
  type: caller_process       # as you, on this machine
  cwd: .                     # the directory you launched from (cd into the worktree first)
  sandbox:
    type: none               # or: auto (seatbelt on macOS, bubblewrap on Linux)
    # write_paths: ["."]     # with a sandbox; relative paths inside the workspace only
    # allow_network: false
```

Leave `os_env` out and the agent has no file or shell tools at all. It can only talk. Why the workshop agents use `sandbox: none` is in [§5 of the Module 2 README](README.md#5-why-sandbox-none).

---

## Sub-agents: a different model per role

A lead agent can hand work to sub-agents. Each sub-agent picks its own harness and model, so you can put the expensive model where it pays off.

**Single file** (inline sub-agent; its harness and model are honored, its effort is not):

```yaml
tools:
  reviewer:
    type: agent
    description: Reviews a diff for correctness and missing tests.
    prompt: You review diffs. Don't edit files.
    executor:
      harness: claude-sdk
      model: claude-haiku-5-5
    os_env: inherit          # same working directory as the lead
    max_sessions: 2          # at most 2 reviewer sessions at once
```

**Bundle** (folder sub-agent; everything honored, including effort; each folder sub-agent declares its own `os_env`, since `inherit` only works inline):

```
effort-tuned/
├── config.yaml              ← tools: { agents: [reviewer] }
├── AGENTS.md
└── agents/reviewer/
    └── config.yaml          ← its own model: claude-haiku-5-5, reasoning_effort: low
```

We ran this bundle and had the lead call the reviewer. The lead ran on `claude-sonnet-5-5` at `high` and the reviewer on `claude-haiku-5-5` at `low`. `omnigent usage` showed one line for the lead's session, with the reviewer's cost broken out by model inside it.

---

## Smaller settings

| Setting | Format | What it does |
| --- | --- | --- |
| `timers: true\|false` | both | Expose timer tools (wait, check back later). Default `true` since 0.24.0 (it was `false`). Set `timers: false` to drop them. |
| `tool_groups:` | both | Turn off framework tool groups the agent doesn't need: `browser`, `scheduled_tasks`, `comments`, `policies`, `agent_discovery`, `journal`, `projects`, `user_inbox`, `memory`, `gadgets`. These default to `true`. One group is the other way round: `files` (`sys_files_upload`, `sys_files_list`, `sys_files_download`) is off until you set `files: true`. Fewer tools means a shorter prompt and fewer ways to wander. |
| `terminals:` | both | Named interactive terminals the agent can launch, e.g. `zsh: {command: zsh, args: [-l], os_env: inherit}`. |
| `params:` | bundle | Typed inputs (`type`, `description`, `default`) that tools and skills can read. |
| `async: false` | bundle | Hide the async-work tools. Default `true`. |

---

## Looks like a setting, isn't one

All of these load without error and do nothing. `check-agent.sh` flags each of them.

| You wrote | What happens | Do this instead |
| --- | --- | --- |
| `reasoning_effort:` in a single file | ignored | use a bundle |
| `executor.timeout:` / `max_iterations:` | ignored in a single file | cap spend and tool calls with **policies** (Module 3) |
| `executor.permission_mode:` / `yolo:` | ignored in a single file | native TUIs keep their own approval settings; policies add Omnigent's |
| `modle:` or any other typo | ignored | run `check-agent.sh` before committing |
| `omnigent run agent.yaml --harness claude-native` | rejected | set the harness in the file |

---

## The examples

| Example | Format | Shows | Verified |
| --- | --- | --- | --- |
| [`model-pinned.yaml`](agents/examples/model-pinned.yaml) | file | pinned model, three `auth` styles, trimmed `tool_groups` | ran live |
| [`model-per-role.yaml`](agents/examples/model-per-role.yaml) | file | lead and reviewer on different models, `max_sessions` | ran live |
| [`effort-tuned/`](agents/examples/effort-tuned/) | bundle | model + `reasoning_effort` per agent, `context_window`, `params`, auto `AGENTS.md`, folder sub-agent | ran live, sub-agent dispatch included |
| [`codex-effort/`](agents/examples/codex-effort/) | bundle | Codex at `high` effort | loader only (no Codex CLI on the test machine) |
| [`second-opinion/`](agents/examples/second-opinion/) | bundle | one question to two answerers on different models and efforts, then compared: the debby pattern | ran live |

```bash
omnigent/scripts/check-agent.sh omnigent/agents/examples/*.yaml omnigent/agents/examples/*/
```

Hands-on practice with these is in [Lab 3, steps 8–10](labs/03-first-agent.md#8-pin-a-model). For polly- and debby-style setups where several agents work one problem, see [§6 of the Module 2 README](README.md#6-many-agents-on-one-problem-polly-and-debby) and [Lab 5](labs/05-multi-agent.md).
