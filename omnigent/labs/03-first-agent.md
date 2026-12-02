# Module 2, Lab 3: Your first agent file (slide: Lab 2, steps 1–6)

**Goal:** Write an agent YAML from scratch, validate it, break it on purpose, run it, and move it to a different harness by changing one line. Then tune its model and reasoning effort.
**Time:** ~20 minutes in all. **In the workshop: steps 1–6 only, ~7 minutes** (the slides call this Lab 2). Steps 7–10 are take-home.

From the repo root, put the helper scripts on your `PATH` for this shell:

```bash
export PATH="$PWD/worktrees/scripts:$PWD/omnigent/scripts:$PATH"
REPO="$PWD"
```

## 1. Read the smallest agent

```bash
cat omnigent/agents/hello.yaml
```

Three parts matter: a `name`, a `prompt`, and an `executor.harness`. No model is pinned, so Omnigent uses the default provider you picked in `omnigent setup`.

## 2. Write a read-only "repo explainer"

An agent that can look at a repository but is told not to change it. Create it **outside** the sandbox repo, so it never shows up in `git status`:

```bash
mkdir -p ~/odsc-agents
cat > ~/odsc-agents/explainer.yaml <<'EOF'
name: repo-explainer
description: Explains a repository's layout and open issues without changing anything.

prompt: |
  You explain codebases to new contributors. Look around the current
  directory, then summarize what the project does, how it is laid out, and
  what the open issues in issues/ ask for. Do not create, edit, or delete
  any files, and do not run git commands that change state.

executor:
  harness: claude-sdk

os_env:
  type: caller_process
  cwd: .
  sandbox:
    type: none
EOF
```

Paste went wrong (a lost `EOF`, curly quotes)? Copy the finished file instead. From the workshop repo root: `mkdir -p ~/odsc-agents && cp omnigent/labs/solutions/explainer.yaml ~/odsc-agents/`

`os_env` gives the agent the local filesystem and shell; without it the agent can only talk. ([Why `sandbox: none`](../README.md#5-why-sandbox-none).)

> **Not using Claude?** Change `harness: claude-sdk` to your headless harness (`codex`, `pi`, `openai-agents`, …); the rest of the lab is the same. [Bring your own harness](../bring-your-own-harness.md) lists what else to check.

## 3. Validate before you run

```bash
check-agent.sh ~/odsc-agents/explainer.yaml
```

```
✓ ~/odsc-agents/explainer.yaml  [file] name=repo-explainer  harness=claude-sdk  model=default  effort=default  policies=none
```

(Your output shows the full path.) `check-agent.sh` uses Omnigent's own loader, so a file that passes will parse when you run it. It doesn't start a session or spend anything.

## 4. Break it on purpose

Make each change, run `check-agent.sh` again, and note what happens. Undo each change before making the next.

| Change | Result |
| --- | --- |
| `harness: claude-sdk` → `harness: claud-sdk` | ✗ **Error**: `executor.config.harness: must be one of [...]`. Typos in the harness are caught. |
| Add `modle: gpt-5` under `executor:` | ✓ loads, ⚠ `unknown executor key 'modle' (ignored)`. **Omnigent itself says nothing**: the key is silently dropped. |
| Add `timeout: 60` under `executor:` | ✓ loads, ⚠ ignored. It looks like a run limit, but limits are policies (Module 3). |

The last two are why `check-agent.sh` exists: a config that looks safe but silently does nothing is worse than one that fails.

## 5. Run it

From inside the sandbox repo. No `~/odsc-worktrees-sandbox/shop-api` (you skipped Module 1, or cleaned it up)? Build it first: `setup-sandbox.sh --force` (this deletes and rebuilds `~/odsc-worktrees-sandbox`).

```bash
cd ~/odsc-worktrees-sandbox/shop-api
omnigent run ~/odsc-agents/explainer.yaml
```

That opens Omnigent's REPL. Ask it to explain the repo. Then try a one-shot run, as a script or CI job would:

```bash
omnigent run ~/odsc-agents/explainer.yaml -p "List the open issues in one line each." < /dev/null
```

`omni ~/odsc-agents/explainer.yaml` is the same thing: a `.yaml` file or path as the first argument means `run`.

Both sessions appear in the web UI as **repo-explainer**. Run `git status` afterwards: the agent shouldn't have changed anything.

## 6. Same agent, different harness

Run the *same* agent on Claude Code instead of the headless SDK (on another vendor, use its pair: `codex` → `codex-native`, `pi` → `pi-native`). Change one line:

```yaml
executor:
  harness: claude-native
```

```bash
check-agent.sh ~/odsc-agents/explainer.yaml
omnigent run ~/odsc-agents/explainer.yaml
```

The Claude Code TUI opens with your prompt as its instructions. In the web UI it's another **repo-explainer** session on a different harness.

**✅ Checkpoint:** `check-agent.sh` shows `harness=claude-native` (or your vendor's native pair), and the web UI now also lists a **repo-explainer** session on that harness, next to the ones from step 5.

> **No native harness installed?** A native harness (`claude-native`, `codex-native`, …) needs that vendor's CLI installed and signed in, plus `tmux`. Without one, keep your headless harness and watch this step on the presenter's screen. The point is that only the `harness:` line changes. [Bring your own harness](../bring-your-own-harness.md) lists each vendor's pair.

> **Note:** edit the file, not a flag. `omnigent run <agent.yaml> --harness claude-native` is rejected with `--harness claude-native launches the Claude TUI and ignores an AGENT spec`.

That one-line diff is "harnesses configured as code": moving a team to another tool is a pull request, and the instructions, working directory, and (in Module 3) policies come along unchanged.

---

**⏸ The live workshop stops here.** Steps 7–10 are take-home, about 13 minutes more.

---

## 7. Move the prompt into a file

Long prompts are easier to review in Markdown, and other tools that read `AGENTS.md` can share the file. Replace the `prompt:` block with:

```yaml
instructions: explainer.md
```

and put the prompt text in `~/odsc-agents/explainer.md`. Relative paths resolve from the YAML file's directory. The three workshop agents share [`../agents/issue-fixer.md`](../agents/issue-fixer.md) this way.

## 8. Pin a model

Switch the explainer back to `harness: claude-sdk` and pin a small model:

```yaml
executor:
  harness: claude-sdk
  model: claude-haiku-5-5
```

```bash
check-agent.sh ~/odsc-agents/explainer.yaml       # model=claude-haiku-5-5
cd ~/odsc-worktrees-sandbox/shop-api
omnigent run ~/odsc-agents/explainer.yaml -p "List the open issues in one line each." < /dev/null
omnigent usage --limit 3
```

The newest `usage` row shows `claude-haiku-5-5`. Now override the model for one run:

```bash
omnigent run ~/odsc-agents/explainer.yaml --model claude-sonnet-5-5 -p "List the open issues in one line each." < /dev/null
omnigent usage --limit 3
```

Compare the costs. In our runs, the same one-line answer cost about **20× more** on Sonnet than on Haiku. Pinning the model in the file puts that cost decision in code review.

> If `claude-haiku-5-5` isn't available on your provider, use any model `omnigent setup` offered you. The model must match the harness's family: Claude models for `claude-*` harnesses, OpenAI models for `codex*`.

## 9. Try reasoning effort, and find the trap

Add a reasoning effort to the single file:

```yaml
executor:
  harness: claude-sdk
  model: claude-haiku-5-5
  reasoning_effort: high
```

```bash
check-agent.sh ~/odsc-agents/explainer.yaml
```

```
✓ …/explainer.yaml  [file] name=repo-explainer  harness=claude-sdk  model=claude-haiku-5-5  effort=default  policies=none
    ⚠ executor.reasoning_effort is ignored in a single-file agent; use the bundle format (see agent-parameters.md)
```

Omnigent itself says nothing; the run works, but effort stays at the default. **In 0.24.0, single-file agents ignore `reasoning_effort`** ([details](../README.md#two-file-formats)). Remove that line and use the bundle format:

```bash
mkdir -p ~/odsc-agents/explainer-tuned
cat > ~/odsc-agents/explainer-tuned/config.yaml <<'EOF'
spec_version: 1
name: repo-explainer-tuned
description: The explainer, thinking harder.

executor:
  type: omnigent
  model: claude-haiku-5-5
  reasoning_effort: high
  config:
    harness: claude-sdk

os_env:
  type: caller_process
  cwd: .
  sandbox:
    type: none
EOF
cat > ~/odsc-agents/explainer-tuned/AGENTS.md <<'EOF'
You explain codebases to new contributors. Summarize what the project does,
how it is laid out, and what the open issues ask for. Don't change any files.
EOF
check-agent.sh ~/odsc-agents/explainer-tuned       # [bundle] … effort=high
```

Three differences from the single file:
- `spec_version: 1` marks it as a bundle.
- The harness moves under `executor.config`.
- There's no `prompt`, because `AGENTS.md` in the same folder is picked up as the instructions automatically.

Run it, then confirm the effort was applied by reading it back from the session:

```bash
cd ~/odsc-worktrees-sandbox/shop-api
omnigent run ~/odsc-agents/explainer-tuned -p "List the open issues in one line each." < /dev/null
#   → note the session ID in the "Omnigent session: …/c/<id>" line
omnigent session export --id <session-id> --output ~/odsc-agents/tuned.jsonl
head -1 ~/odsc-agents/tuned.jsonl | grep -o '"reasoning_effort": "[a-z]*"'     # "reasoning_effort": "high"
```

Do the same export for a session from step 8 and you'll see `"reasoning_effort": null`.

Now break it. Claude takes `low` `medium` `high` `xhigh` `max`; Codex takes `none` through `xhigh`. Run `check-agent.sh` after each change:

| Change | Result |
| --- | --- |
| `reasoning_effort: banana` | ✗ load error listing the valid values |
| `reasoning_effort: minimal` | ✓ loads, ⚠ `harness 'claude-sdk' doesn't accept reasoning_effort: minimal (accepts: low medium high xhigh max)` |

Set it back to `high` when you're done. In an interactive SDK session, `/effort` lists and sets effort for that session only, and `/model` switches models.

## 10. A different model per role

Read [`../agents/examples/effort-tuned/`](../agents/examples/effort-tuned/). It's a bundle with a lead agent (`claude-sonnet-5-5`, effort `high`) and a `reviewer` sub-agent in `agents/reviewer/` (`claude-haiku-5-5`, effort `low`):

```bash
check-agent.sh "$REPO"/omnigent/agents/examples/effort-tuned
```

```
✓ …/effort-tuned  [bundle] name=effort-tuned  harness=claude-sdk  model=claude-sonnet-5-5  effort=high  policies=none
    └ sub-agent reviewer: harness=claude-sdk  model=claude-haiku-5-5  effort=low
```

Effort goes to writing the fix, where mistakes are expensive; checking the diff runs on the cheap model. In our run, the reviewer's session recorded its own model and effort, and `omnigent usage` broke out both models' costs under the lead's session.

Full reference (`auth`, `context_window`, `params`, `tool_groups`, per-harness effort): [Agent parameters](../agent-parameters.md).


## Checkpoint

- [ ] `check-agent.sh` passes on your file
- [ ] You saw one error that Omnigent catches and one mistake it silently ignores
- [ ] You ran the same agent on two harnesses and found both in the web UI
- [ ] You pinned a model, overrode it with `--model`, and compared costs in `omnigent usage`
- [ ] You set reasoning effort in a bundle and confirmed it in the session export

**Next:** [Lab 4: One agent per issue](04-agent-per-issue.md)
