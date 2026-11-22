# Lab 3: Your first agent file

**Goal:** Write an agent YAML from scratch, validate it, break it on purpose, run it, then move it to a different harness by changing one line.
**Time:** ~10 minutes.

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

You'll make an agent that can look at a repository but is told not to change it. Create it **outside** the sandbox repo, so it never shows up in the repo's `git status`:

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

`os_env` is what gives the agent access to the local filesystem and shell. Leave it out and the agent can only talk.

## 3. Validate before you run

```bash
check-agent.sh ~/odsc-agents/explainer.yaml
```

```
✓ /Users/you/odsc-agents/explainer.yaml  name=repo-explainer  harness=claude-sdk  model=default provider  policies=none
```

`check-agent.sh` uses Omnigent's own loader, so a file that passes will parse when you run it. It doesn't start a session or spend anything.

## 4. Break it on purpose

Make each change, run `check-agent.sh` again, and note what happens. Undo each change before making the next.

| Change | Result |
| --- | --- |
| `harness: claude-sdk` → `harness: claud-sdk` | ✗ **Error**: `executor.config.harness: must be one of [...]`. Typos in the harness are caught. |
| Add `modle: gpt-5` under `executor:` | ✓ loads, ⚠ `unknown executor key 'modle' (ignored)`. **Omnigent itself says nothing**: the key is silently dropped. |
| Add `timeout: 60` under `executor:` | ✓ loads, ⚠ ignored. It looks like a run limit, but limits are policies (Module 3). |

The last two are why `check-agent.sh` exists. A config that looks safe but silently does nothing is worse than one that fails.

## 5. Run it

From inside the sandbox repo:

```bash
cd ~/odsc-worktrees-sandbox/shop-api
omnigent run ~/odsc-agents/explainer.yaml
```

That opens Omnigent's REPL. Ask it to explain the repo. Then try a one-shot run, the way a script or CI job would:

```bash
omnigent run ~/odsc-agents/explainer.yaml -p "List the open issues in one line each." < /dev/null
```

Both sessions appear in the web UI under the name **repo-explainer**. Run `git status` afterwards: the agent was asked not to change anything, and it shouldn't have.

## 6. Same agent, different harness

Now run the *same* agent on Claude Code instead of the headless SDK. Change one line:

```yaml
executor:
  harness: claude-native
```

```bash
check-agent.sh ~/odsc-agents/explainer.yaml
omnigent run ~/odsc-agents/explainer.yaml
```

This time the Claude Code TUI opens, with your prompt as its instructions. In the web UI it's another **repo-explainer** session: same agent, different harness underneath.

> **Note:** for this you edit the file, not a flag. `omnigent run <agent.yaml> --harness claude-native` is rejected with `--harness claude-native launches the Claude TUI and ignores an AGENT spec`. Native harnesses need the harness set in the file.

That one-line diff is what "harnesses configured as code" means in practice. Moving a team from one tool to another is a pull request, and the instructions, working directory, and (in Module 3) policies come along unchanged.

## 7. Move the prompt into a file

Long prompts are easier to review in Markdown, and the same file can serve other tools that read `AGENTS.md`. Replace the `prompt:` block with:

```yaml
instructions: explainer.md
```

and put the prompt text in `~/odsc-agents/explainer.md`. Relative paths resolve from the YAML file's directory. The workshop agents do exactly this: three YAML files share [`../agents/issue-fixer.md`](../agents/issue-fixer.md).

## Checkpoint

- [ ] `check-agent.sh` passes on your file
- [ ] You saw one error that Omnigent catches and one mistake it silently ignores
- [ ] You ran the same agent on two harnesses and found both in the web UI

**Next:** [Lab 4: One agent per issue](04-agent-per-issue.md)
