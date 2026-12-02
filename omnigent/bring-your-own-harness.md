# Bring your own harness

*Part of the ODSC AI for Work Summit workshop materials. [Back to Module 2](README.md).*

> **The short version:** the workshop demos run on **Claude**, using Claude Code (`claude-native`) and the Claude Agent SDK (`claude-sdk`), with Codex where it's installed. That's the presenter's choice, not a requirement: every agent here names its harness on one line, and everything Omnigent adds (sessions, the web UI, usage, policies, review) works with any harness. **Use the coding agent your team already uses.**

Wherever the docs say "Claude Code" or `claude-sdk`, read "the demo's harness".

---

## 1. What the demo uses, and what to change

| File | Demo harness | Why the demo uses it | To use yours |
| --- | --- | --- | --- |
| [`agents/hello.yaml`](agents/hello.yaml) | `claude-sdk` | the smoke test; no extra CLI | any harness you have a provider for |
| [`agents/claude-code.yaml`](agents/claude-code.yaml) | `claude-native` | "the team on Claude Code" | your team's TUI harness (`codex-native`, `opencode-native`, …) |
| [`agents/codex.yaml`](agents/codex.yaml) | `codex-native` | "the team on Codex" | a second harness, or the same one again |
| [`agents/homegrown.yaml`](agents/homegrown.yaml) | `claude-sdk` | "the in-house tool": no TUI, just YAML | any headless harness (`codex`, `pi`, `openai-agents`, …) |
| [`agents/examples/`](agents/examples/) | `claude-sdk`, Claude models | the examples show model and effort settings | keep the pattern, change harness and model |
| [`../guardrails/agents/homegrown-guarded/`](../guardrails/agents/homegrown-guarded/) | `claude-sdk`, Sonnet | Module 3's lab agent | a **headless** harness (see §4) |
| [`../review/agents/branch-reviewer/`](../review/agents/branch-reviewer/) | `claude-sdk`, Sonnet | Module 4's reviewer | any harness; ideally a different vendor from the author's |
| [`../repo-agents/`](../repo-agents/README.md) | `claude-sdk` | the agents that maintain this repo | any headless harness |

The workshop agents are named after the **demo's** lineup (`claude-code.yaml`, `codex.yaml`). The point is *several harnesses side by side*, not *these three*. Copy one, rename it, change its harness. Or run all three issues on one harness: the worktree and policy lesson is the same.

## 2. Swap a harness: four things to change

Work on a copy so the repo's files stay as they are. This example moves Module 3's guarded agent from `claude-sdk` to `codex`:

```bash
export PATH="$PWD/omnigent/scripts:$PATH"   # from this repo's root, for check-agent.sh below
mkdir -p ~/odsc-agents
cp -R guardrails/agents/homegrown-guarded ~/odsc-agents/my-guarded     # a bundle: copy the folder
```

For a single-file agent, copy its instructions file too (`instructions:` is resolved relative to the YAML):
`cp omnigent/agents/homegrown.yaml omnigent/agents/issue-fixer.md ~/odsc-agents/`

Then check the copy:

**1. The harness line.**

```yaml
executor:
  harness: codex            # single-file agent
```

```yaml
executor:
  type: omnigent
  config:
    harness: codex          # bundle (a folder with config.yaml)
```

The full list of harness IDs is in [Module 2 §3](README.md#3-two-kinds-of-harnesses). `omnigent --help` lists the launchers (as of 0.24.0): `omnigent claude`, `codex`, `opencode`, `pi`, `goose`, `kiro`, `qwen`, `kimi`, `devin`, `hermes`, `agy`. Only `claude` has been run for this workshop.

**2. The model.** Remove `model:` (Omnigent uses your provider's default), or pin one the harness can run. Omnigent's `model_family_mismatch` check in 0.24.0 says (only Claude's harnesses have been run here):

| Harness | Runs |
| --- | --- |
| `claude-sdk`, `claude-native` | Claude models (ids containing `claude`) |
| `codex`, `codex-native` | codex-compatible models (ids naming `gpt`, `codex`, `glm`, or `kimi`) |
| `antigravity`, `antigravity-native` | Gemini models (not Claude or GPT) |
| `pi`, `openai-agents` | any model your provider offers |
| `cursor` | not checked by Omnigent's rule; Cursor's own model ids (for example `auto`) are expected, but that's untested |

**3. Reasoning effort**, if set. Values differ by harness; Cursor and OpenCode have none. See [the effort table](agent-parameters.md#reasoning_effort-how-hard-it-thinks-bundle-only).

**4. What the harness needs on your machine.**
- **Native** (`*-native`): the vendor's CLI installed and signed in, plus `tmux`.
- **Headless:** a provider from `omnigent setup`.

Then validate: [`check-agent.sh`](scripts/check-agent.sh) checks all four, the last against your local Omnigent server. With only the harness line changed:

```
$ check-agent.sh ~/odsc-agents/my-guarded
✓ ~/odsc-agents/my-guarded  [bundle] name=homegrown-guarded  harness=codex  model=claude-sonnet-5-5  effort=medium  policies=['budget', 'blast_radius', 'tool_cap']
    ⚠ harness 'codex' only runs codex-compatible models (id naming 'gpt', 'codex', 'glm', or 'kimi'); got 'claude-sonnet-5-5'. Change `model:`, or remove it to use your provider's default
    ⚠ harness 'codex' can't run on this machine yet: its CLI isn't installed
```

Omnigent itself loads that file without complaint and would fail only at session start, which is why the checker exists. Remove `model:` (or pin a `gpt` model) to clear the first warning. `reasoning_effort: medium` is valid on `codex`, so no effort warning. The second warning clears once the Codex CLI is installed and signed in; then the agent comes out clean.

## 3. What stays the same, and what changes

**The same on every harness:**
- one session list and history, in the CLI and the web UI
- `omnigent usage`, `session export`, `resume`, sharing
- the worktree layout, and `cwd: .`, which is the worktree you launch from
- agent files and policies as code, reviewed in PRs
- Module 4's review loop, which works on branches whatever wrote them

**Different by harness:**

| What | How it differs | What it means here |
| --- | --- | --- |
| The interface | native harnesses open the vendor's TUI; headless ones run in Omnigent's REPL | `/model` and `/effort` are REPL commands; native TUIs have their own |
| Tool names | the shell tool is `sys_os_shell` on Omnigent's SDK harnesses (where `Bash` is disabled), `Bash` in Claude Code | the workshop's instructions name both |
| Approval prompts | native TUIs keep their own permission prompts; Omnigent's policies add theirs | see §4 |
| Cost | depends on the model's price, and on Omnigent being able to price the session | a cheaper model may not reach a spend warning: lower `ask_thresholds_usd`. Per the policy's docstring (untested), `cost_budget` doesn't fire on unpriced ($0) sessions, so check `omnigent usage` shows a cost after your first run |

## 4. Module by module

| Module | Demo | On your harness |
| --- | --- | --- |
| 1. Worktrees | git only | nothing to change |
| 2. Lab 2 (CLI tour) | `omnigent claude` | your launcher: `omnigent codex`, `omnigent opencode`, … |
| 2. Lab 3 (first agent) | `claude-sdk`, then `claude-native` | the same exercise with your pair, for example `codex` then `codex-native` |
| 2. Lab 4 (agent per issue) | Claude Code, Codex, `claude-sdk` | any three harnesses, or one harness three times |
| 2. Lab 5 (polly, debby) | Omnigent's bundled agents | polly uses whichever coding agents are installed. Debby is built for one Claude and one OpenAI head; for a single vendor, use [`second-opinion/`](agents/examples/second-opinion/) |
| 3. Lab 3 (guardrails) | `claude-sdk` + Sonnet | **use a headless harness** (`claude-sdk`, `codex`, `pi`, …). On a native TUI, policy approvals go through the vendor's hook, and an ask through Claude Code's hook never let the worker carry on (0.23.0 and 0.24.0; [details](../guardrails/README.md#6-current-limits-read-before-you-promise-anything)). Other native TUIs are untested: assume the same. Pin a model that costs enough to pass the $0.05 warning, or lower it |
| 4. Lab 4 (review) | `branch-reviewer` on Sonnet | `review-branch.sh --model <m>`, or change the reviewer's harness for a cross-vendor review |

## 5. What has been verified

The materials were built and tested on a machine with **only Claude** installed.
- **Ran live:** `claude-sdk` and `claude-native`.
- **Checked only by Omnigent's loader and `check-agent.sh`:** every other harness, including `codex.yaml`.

The policies aren't tied to Claude:
- `blast_radius` recognizes the shell tool of many harnesses by name (`Bash`, `Shell`, `sys_os_shell`, `shell`, `terminal`, `developer__shell`).
- `cost_budget` reads Omnigent's per-session cost.

But enforcement was only observed on `claude-sdk`. **If you present or teach with a different harness, rehearse Lab 3 on it first.** Details: [verification log](../docs/verification-log.md).
