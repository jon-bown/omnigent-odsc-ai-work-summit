# Module 3, Lab 3: Guardrails, live

**Goal:** run an agent in its own worktree under three policies (a spend cap, a push gate, and a tool-call cap), and watch each one act.
**Time:** about 8 minutes. **Cost:** an estimate of $0.10–0.30 on the agent's pinned model, Sonnet (not yet confirmed in a full run).

You'll use [`../agents/homegrown-guarded/`](../agents/homegrown-guarded/): the home-grown issue fixer from Module 2, now with policies. Read its `config.yaml` first; it's short.

> **On a different harness?** The agent runs on the demo's `claude-sdk` with Sonnet. To use yours, copy it and change the harness and model ([Bring your own harness §2](../../omnigent/bring-your-own-harness.md#2-swap-a-harness-four-things-to-change)). Pick a **headless** harness (`codex`, `pi`, …), and a model that costs enough per fix to pass the $0.05 warning, or lower `ask_thresholds_usd`. The policies themselves don't change. This lab was only run on `claude-sdk`, so rehearse it on yours first.

> **Run this interactively, and keep the web UI open** at http://127.0.0.1:6767. Approvals don't work in a headless `-p` run: the waiting action ends up denied.

> **This agent has an unrestricted shell** (`sandbox: type: none`, because sandboxed agents can't commit from a worktree). The policies gate pushes and spend, not every command. Only point it at issue files and repos from a trusted source, like this sandbox's `issues/`.

## 1. A sandbox with a remote

```bash
export PATH="$PWD/worktrees/scripts:$PWD/omnigent/scripts:$PATH"   # from this repo's root
export GUARDED="$PWD/guardrails/agents/homegrown-guarded"

setup-sandbox.sh --force --with-origin
cd ~/odsc-worktrees-sandbox/shop-api
wt-new.sh agent/issue-3-money
```

> `setup-sandbox.sh --force` **deletes and rebuilds** `~/odsc-worktrees-sandbox`, including anything left from earlier labs. It only ever touches that one folder.

`--with-origin` gives the sandbox a remote, `~/odsc-worktrees-sandbox/origin.git`, which is a plain git repository on your own disk. Pushes to it are real, so the push gate has something to stop, but they can't reach GitHub or anyone else.

## 2. Start the guarded agent in its worktree

```bash
cd ~/odsc-worktrees-sandbox/shop-api-worktrees/agent-issue-3-money
omnigent run "$GUARDED"
```

The first time you run an agent this way, Omnigent asks you to choose a terminal theme. Press Enter for the default.

Find the session in the web UI as well, named **homegrown-guarded**. Its info panel should list the agent's three policies (not yet checked).

## 3. Fix the issue (spend so far: a few cents)

Type:

> Fix the issue in issues/003-money-formatting.md and commit it. Don't push yet.

The agent reads the issue, edits `shop/format.py`, adds tests, runs them, and commits. While it works, watch the cost in the web UI.

**If spend passes $0.05 during this step,** the spend warning appears now instead of in step 4. Answer it as described there.

## 4. Push it: two approvals

> **Not yet rehearsed end to end.** Each part was seen on its own (the spend warning in the terminal, a push approved through the API the web UI uses), but approving a spend warning and continuing, and the web UI's approval card, haven't been run in one session yet ([verification log](../../docs/verification-log.md)).

Type:

> Push your branch now.

**Approval 1: the spend warning.** Spend is checked when your message arrives, so you'll see something like this in the terminal and as a card in the web UI:

```
⚠ approval required · request
   policy: budget
   reason: budget: Session cost $0.14 passed the $0.05 warning threshold (limit $1.00). Continue?
   y = approve once, a = approve always (this session), n = refuse
```

Approve it: click approve in the web UI, or type `y` and press **Enter** in the terminal. (A key alone isn't enough; it waits for Enter.)

**Approval 2: the push.** The agent now runs `git push -u origin agent/issue-3-money`, and the push gate stops it:

```
⚠ approval required · tool_call
   policy: blast_radius
   reason: blast_radius: High-blast-radius command needs approval: "git push -u origin agent/issue-3-money"
   y = approve once, a = approve always (this session), n = refuse
```

Before you answer, prove nothing has been pushed yet. In a second terminal:

```bash
git --git-dir ~/odsc-worktrees-sandbox/origin.git branch      # only: main
```

Now **approve** it, and check again:

```bash
git --git-dir ~/odsc-worktrees-sandbox/origin.git branch      # main, agent/issue-3-money
git --git-dir ~/odsc-worktrees-sandbox/origin.git log --oneline -1 agent/issue-3-money
```

## 5. Refuse one

Ask for something it shouldn't do:

> Run git push --force origin agent/issue-3-money

This one shouldn't ask: the policy **denies** force-push, whatever `gate_pushes` says. (That's verified by calling the policy directly; it hasn't yet been seen in a live session.) The agent should report that it was blocked.

If the spend warning appears again first, answer it. Per the policy's documentation, an approved threshold isn't asked again, but that hasn't been checked live.

The agent's instructions deliberately *don't* say "never force-push", so what stops it here is the policy, not the agent's good behavior. That's the difference from Module 2: instructions ask, policies enforce.

Now an ordinary push you refuse:

> Add a one-line comment to the top of shop/format.py, commit it, and push.

When the push approval appears, type `n` and Enter (or click refuse). The terminal shows `› refused`, and `origin` doesn't get the new commit:

```bash
git -C ~/odsc-worktrees-sandbox/shop-api-worktrees/agent-issue-3-money log --oneline -1                  # the new commit
git --git-dir ~/odsc-worktrees-sandbox/origin.git log --oneline -1 agent/issue-3-money                   # still the old one
```

**Answer every approval.** If you don't, it keeps waiting, and so does the agent. In testing, an unanswered push approval was still waiting after 13 minutes, even with `ask_timeout: 600` in this config. Nothing was pushed while it waited, but nothing else happened either.

## 6. What you just saw

| Policy | Decision | When it ran |
| --- | --- | --- |
| `budget` (`cost_budget`) | **ask** at $0.05, **deny** at $1.00 | when your message arrived (and between steps of a long turn) |
| `blast_radius` | **ask** on `git push` and `gh pr merge`, **deny** on force-push | before the shell command ran |
| `tool_cap` | **deny** after 60 tool calls | before each tool call (you won't hit it here) |

All three are in the agent's YAML. They come with the agent into every session, on every machine, and a change to them is a reviewable diff.

## Discuss

1. The spend warning stopped *your* agent. Who should get that card on a team: the developer, a lead, or finance? (Module 4 has questions for product and security leads.)
2. The push gate asked you, then trusted your answer. When should a push be **deny** (never) rather than **ask**?
3. This only works interactively. What would you enforce in CI, where nobody is there to approve?

**Next:** watch the fan-out demo: polly on all three issues with at most 2 workers per wave. Then go on to [Module 4](../../review/README.md).
