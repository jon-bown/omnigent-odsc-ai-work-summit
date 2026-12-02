# Lab 3: Run agents in parallel

**Goal:** run a different coding agent in each worktree at the same time, then review and merge their work.
**Time:** about 15 minutes, mostly waiting on agents

> Agents run by hand here, one terminal each, on purpose: you'll feel the gaps (no shared spend view, no concurrency limit, nothing stopping a push) that Omnigent addresses in Modules 2 and 3.

## Prerequisites

- The three worktrees from [Lab 2](02-worktree-per-issue.md)
- Python 3 with pytest (`python3 -m pip install pytest`) so agents can run the sandbox tests
- At least one coding agent CLI. With only one, run it three times.

## Step 1: One terminal per worktree

Open three terminals (or tmux panes) and `cd` each into its worktree:

| Terminal | Directory | Suggested agent |
| --- | --- | --- |
| 1 | `~/odsc-worktrees-sandbox/shop-api-worktrees/agent-issue-1-negative-qty` | Claude Code (`claude`) |
| 2 | `~/odsc-worktrees-sandbox/shop-api-worktrees/agent-issue-2-discounts` | Codex (`codex`) |
| 3 | `~/odsc-worktrees-sandbox/shop-api-worktrees/agent-issue-3-money` | any other agent, or a second Claude Code |

Keep a fourth terminal in the main checkout running `wt-status.sh`.

## Step 2: Give each agent the same style of prompt

Paste this, changing the issue file to `002-discount-codes.md` or `003-money-formatting.md` as needed:

```text
You are working in a git worktree dedicated to one issue.
Read issues/001-negative-quantity.md and implement it.
Stay inside the current directory. Do not switch branches, do not use git stash,
and do not push. Run `python3 -m pytest -q` until it passes, then commit
with a message that references the issue.
```

Each guardrail maps to a gotcha:

- **"Stay inside the current directory"**: agents sometimes wander to the main checkout.
- **"Do not switch branches"**: git would refuse anyway, but agents waste turns on it.
- **"Do not use git stash"**: the stash is shared across all worktrees.
- **"Do not push"**: here, *only* the agent's good behavior enforces this. In Module 3 a policy does.

## Step 3: Watch them work

In the status terminal, `AHEAD/BEHIND` and `STATE` change as agents edit (`dirty`) and commit (`+1/-0`, `clean`). Notice:

- Agents 1 and 2 are both editing `shop/cart.py` **at the same time** and neither sees the other's edits.
- Each agent's test run only sees its own changes, so a pass or fail is meaningful.
- You have no single place showing what each agent has spent or is about to do.

## Step 4: Review each branch from the main checkout

No fetching needed:

```bash
cd ~/odsc-worktrees-sandbox/shop-api
git log --oneline main..agent/issue-1-negative-qty
git diff main...agent/issue-1-negative-qty
```

Or run the branch's tests in place:

```bash
(cd ../shop-api-worktrees/agent-issue-1-negative-qty && python3 -m pytest -q)
```

## Step 5: Merge, and handle the conflict

Merge in order:

```bash
git merge --no-ff --no-edit agent/issue-3-money          # touches format.py only: clean
git merge --no-ff --no-edit agent/issue-1-negative-qty   # touches cart.py: clean
git merge --no-ff --no-edit agent/issue-2-discounts      # also touches cart.py and the tests: likely conflict
```

If Issue 2 conflicts, either:

- **Resolve it yourself** in the main checkout, as with any merge.
- **Send it back to the agent:** in terminal 2, ask it to `git merge main` (or rebase onto it), resolve the conflict, and re-run the tests. `main` stays clean meanwhile.

> **Takeaway:** worktrees prevent collisions *while agents work*, not *logical* conflicts at merge time. Split issues by file and merge early.

## Step 6: Clean up

```bash
wt-clean.sh          # dry run: shows what would be removed
wt-clean.sh --yes
wt-status.sh         # just main again
```

## Discussion

1. How much did those three runs cost, combined? Where would you look to find out?
2. What stopped any of the agents from running `git push --force`?
3. If ten people on your team did this every day with three different agents, where would the audit trail live?

Module 2 answers the first and third with Omnigent sessions and usage. Module 3 answers the second with policies.

**Next:** [Lab 4: Break it on purpose](04-gotchas.md)
