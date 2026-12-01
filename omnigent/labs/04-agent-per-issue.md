# Lab 4: One agent per issue

**Goal:** Run the three workshop issues through three different harnesses, each in its own worktree, and review all three from one place.
**Time:** ~15 minutes, mostly waiting on agents.

This is Module 1's [Lab 3](../../worktrees/labs/03-parallel-agents.md) again, but through Omnigent: same worktrees, same issues, but every session, transcript, and dollar now lands in one place.

| Worktree | Agent file | Harness | Issue |
| --- | --- | --- | --- |
| `agent-issue-1-negative-qty` | `claude-code.yaml` | `claude-native` | 1: negative quantities |
| `agent-issue-2-discounts` | `codex.yaml` | `codex-native` | 2: discount codes |
| `agent-issue-3-money` | `homegrown.yaml` | `claude-sdk` | 3: money formatting |

## 1. Fresh sandbox, three worktrees

You'll use three terminals in step 3, and a new terminal doesn't inherit variables from this one. So write the settings to a small file once, **from the repo root**, with the absolute paths filled in:

```bash
cat > ~/odsc-env.sh <<EOF
export PATH="$PWD/worktrees/scripts:$PWD/omnigent/scripts:\$PATH"
export AGENTS="$PWD/omnigent/agents"
EOF
source ~/odsc-env.sh
echo "$AGENTS"                 # should print …/omnigent/agents inside your clone

setup-sandbox.sh --force
cd ~/odsc-worktrees-sandbox/shop-api
wt-new.sh agent/issue-1-negative-qty
wt-new.sh agent/issue-2-discounts
wt-new.sh agent/issue-3-money
wt-status.sh
```

> `setup-sandbox.sh --force` **deletes and rebuilds** `~/odsc-worktrees-sandbox`, including any worktrees and branches you still have there from an earlier lab. It only ever touches that one folder.

## 2. Validate the three agents

```bash
check-agent.sh "$AGENTS"/claude-code.yaml "$AGENTS"/codex.yaml "$AGENTS"/homegrown.yaml
```

All three should pass. Open them side by side: the `instructions`, `os_env`, and `name` patterns are identical, and only `executor.harness` differs.

### Using different harnesses?

The table is the **demo's** lineup. Use any harnesses you have: three different ones, or the same one three times. Make your own copy of any agent and change its harness:

```bash
mkdir -p ~/odsc-agents
cp "$AGENTS"/codex.yaml "$AGENTS"/issue-fixer.md ~/odsc-agents/
# edit ~/odsc-agents/codex.yaml: set `harness:` to yours (claude-sdk, opencode-native, pi, …)
check-agent.sh ~/odsc-agents/codex.yaml
```

Copy `issue-fixer.md` along with it, because `instructions:` is resolved relative to the YAML file. Then use `~/odsc-agents/codex.yaml` in step 3. [Bring your own harness](../bring-your-own-harness.md) covers the model and effort settings that go with a harness change.

## 3. Start one agent per worktree

Open **three terminals** (new windows or tabs). In **each** one, load the settings first. `~/odsc-env.sh` holds absolute paths, so this works from any directory:

```bash
source ~/odsc-env.sh
```

Then:

**Terminal 1: Claude Code → Issue 1**

```bash
cd ~/odsc-worktrees-sandbox/shop-api-worktrees/agent-issue-1-negative-qty
omnigent run "$AGENTS"/claude-code.yaml
```

When Claude Code opens, type: `Fix the issue in issues/001-negative-quantity.md.`

**Terminal 2: Codex → Issue 2**

```bash
cd ~/odsc-worktrees-sandbox/shop-api-worktrees/agent-issue-2-discounts
omnigent run "$AGENTS"/codex.yaml
```

Prompt: `Fix the issue in issues/002-discount-codes.md.`

**Terminal 3: home-grown → Issue 3** (headless, the way a script or CI job would run it)

```bash
cd ~/odsc-worktrees-sandbox/shop-api-worktrees/agent-issue-3-money
omnigent run "$AGENTS"/homegrown.yaml -p "Fix the issue in issues/003-money-formatting.md." < /dev/null
```

The working directory you launch from *is* the agent's workspace (`cwd: .` in each file), so the `cd` is the step that matters.

## 4. Watch them in one place

Switch to the web UI. You should see three live sessions, one per agent: `claude-code-fixer`, `codex-fixer`, and `homegrown-fixer`. Open each one:

- Each session shows its messages and tool calls as they happen.
- Where a harness supports it, its approval prompts are mirrored here as cards, so you can approve from the browser. Otherwise, answer them in that agent's terminal.

## 5. Review

When all three agents report back, check their work from the **main checkout**, not from the agents' claims:

```bash
cd ~/odsc-worktrees-sandbox/shop-api
wt-status.sh                                   # each agent branch should be +1/-0 and clean
git log --oneline --all --graph | head -20
for w in ../shop-api-worktrees/*/; do echo "== $w"; (cd "$w" && python3 -m pytest -q | tail -1); done
git branch --show-current && git log --oneline -1  # still main, still the initial commit
```

Then look at what it all cost, in one table:

```bash
omnigent usage --limit 5
```

In our test run, the home-grown agent fixed Issue 3 (tests passing, one commit) in about 70 seconds for **$0.16**. Your numbers will vary by model and provider.

Export one transcript to see what you'd attach to a pull request:

```bash
omnigent session export --id <session-id> --output issue-3-session.jsonl
```

## 6. What's still missing

Look at the commits. The instructions say every commit message must start with `Issue N:`. In our test run the home-grown agent wrote `Fix money formatting: … (issue 3)` instead. It's harmless here, but it shows the limit of instructions: **they're a request, not a control.**

Discuss with your neighbor:

1. All three agents were told not to push. What would have *stopped* one that tried?
2. What stops a fourth or a tenth agent from starting while three are running?
3. If one agent got stuck in a loop, what would cap what it spends?
4. Which of these should a platform team set once for everyone, and which should each team set in its own agent file?

Module 3 answers each of these with a policy added to the same three files, and has you trigger each one live.

## Keep or clean up

Keep the sandbox if you're continuing to Module 3. To reset everything instead:

```bash
setup-sandbox.sh --force
```

**Next:** [Lab 5: Many agents, one problem](05-multi-agent.md). Polly does this whole lab for you, then asks you to merge.
