# Module 3, Lab 3: Guardrails, live

**Goal:** run an agent in its own worktree under three policies (a spend cap, a push gate, and a tool-call cap), and watch each one act.
**Time:** about 8 minutes. **Cost:** an estimate of $0.10–0.30 on the agent's pinned model, Sonnet (not yet confirmed in a full run).

You'll use [`../agents/homegrown-guarded/`](../agents/homegrown-guarded/), Module 2's home-grown issue fixer with policies added. Read its short `config.yaml` first.

> **On a different harness?** Copy the agent and change its harness and model ([Bring your own harness §2](../../omnigent/bring-your-own-harness.md#2-swap-a-harness-four-things-to-change)). Pick a **headless** harness (`codex`, `pi`, …) and a model that costs enough per fix to pass the $0.05 warning, or lower `ask_thresholds_usd`. The policies don't change. This lab was only run on `claude-sdk`, so rehearse on yours first.

> **Run this interactively, with the web UI open** at http://127.0.0.1:6767. Approvals don't work in a headless `-p` run ([current limits](../README.md#6-current-limits-read-before-you-promise-anything)).

> **This agent has an unrestricted shell** (`sandbox: type: none`, so it can commit from a worktree: [why](../../omnigent/README.md#5-why-sandbox-none)). The policies gate pushes and spend, not every command. Only point it at issue files and repos from a trusted source, like this sandbox's `issues/`.

## 1. A sandbox with a remote

```bash
export PATH="$PWD/worktrees/scripts:$PWD/omnigent/scripts:$PATH"   # from this repo's root
export GUARDED="$PWD/guardrails/agents/homegrown-guarded"

setup-sandbox.sh --force --with-origin
cd ~/odsc-worktrees-sandbox/shop-api
wt-new.sh agent/issue-3-money
```

> `setup-sandbox.sh --force` **deletes and rebuilds** `~/odsc-worktrees-sandbox`, including anything left from earlier labs. It only ever touches that one folder.

`--with-origin` adds a remote, `~/odsc-worktrees-sandbox/origin.git`: a plain git repository on your disk. Pushes to it are real, so the gate has something to stop, but they can't reach GitHub.

## 2. Start the guarded agent in its worktree

```bash
cd ~/odsc-worktrees-sandbox/shop-api-worktrees/agent-issue-3-money
omnigent run "$GUARDED"
```

On first run, Omnigent asks for a terminal theme; press Enter for the default.

In the web UI, the session is named **homegrown-guarded**. Its info panel should list the three policies (not yet checked).

## 3. Fix the issue (spend so far: a few cents)

Type:

> Fix the issue in issues/003-money-formatting.md and commit it. Don't push yet.

The agent edits `shop/format.py`, adds and runs tests, and commits. Watch the cost in the web UI.

**If spend passes $0.05 now,** the spend warning appears here instead of in step 4; answer it as described there.

## 4. Push it: two approvals

> **Not yet rehearsed end to end.** Each part was seen separately (the spend warning in the terminal, a push approved through the web UI's API), but approving a spend warning and continuing, and the web UI's approval card, haven't been run in one session ([verification log](../../docs/verification-log.md)).

Type:

> Push your branch now.

**Approval 1: the spend warning.** Spend is checked when your message arrives, so you'll see this in the terminal and as a web UI card:

```
⚠ approval required · request
   policy: budget
   reason: budget: Session cost $0.14 passed the $0.05 warning threshold (limit $1.00). Continue?
   y = approve once, a = approve always (this session), n = refuse
```

Approve it: click approve in the web UI, or type `y` then **Enter** in the terminal (it waits for Enter).

**Approval 2: the push.** The agent now runs `git push -u origin agent/issue-3-money`, and the push gate stops it:

```
⚠ approval required · tool_call
   policy: blast_radius
   reason: blast_radius: High-blast-radius command needs approval: "git push -u origin agent/issue-3-money"
   y = approve once, a = approve always (this session), n = refuse
```

Before answering, check nothing was pushed. In a second terminal:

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

This shouldn't ask: the policy **denies** force-push whatever `gate_pushes` says (verified by calling the policy directly, not yet in a live session). The agent should report it was blocked.

If the spend warning appears again first, answer it. (The policy's docs say an approved threshold isn't asked again; not checked live.)

The agent's instructions deliberately *don't* say "never force-push": the policy stops it, not good behavior. Instructions ask, policies enforce.

Now an ordinary push you refuse:

> Add a one-line comment to the top of shop/format.py, commit it, and push.

At the push approval, type `n` and Enter (or click refuse). The terminal shows `› refused`, and `origin` doesn't get the commit:

```bash
git -C ~/odsc-worktrees-sandbox/shop-api-worktrees/agent-issue-3-money log --oneline -1                  # the new commit
git --git-dir ~/odsc-worktrees-sandbox/origin.git log --oneline -1 agent/issue-3-money                   # still the old one
```

**Answer every approval.** Unanswered, it and the agent keep waiting, despite `ask_timeout: 600` in this config ([current limits](../README.md#6-current-limits-read-before-you-promise-anything)).

## 6. What you just saw

| Policy | Decision | When it ran |
| --- | --- | --- |
| `budget` (`cost_budget`) | **ask** at $0.05, **deny** at $1.00 | when your message arrived (and between steps of a long turn) |
| `blast_radius` | **ask** on `git push` and `gh pr merge`, **deny** on force-push | before the shell command ran |
| `tool_cap` | **deny** after 60 tool calls | before each tool call (you won't hit it here) |

All three live in the agent's YAML: they go with it into every session on every machine, and changes are reviewable diffs.

## Discuss

1. The spend warning stopped *your* agent. Who should get that card on a team: the developer, a lead, or finance? (Module 4 has questions for product and security leads.)
2. The push gate asked you, then trusted your answer. When should a push be **deny** (never) rather than **ask**?
3. This only works interactively. What would you enforce in CI, where nobody is there to approve?

**Next:** watch the fan-out demo: polly on all three issues with at most 2 workers per wave. Then go on to [Module 4](../../review/README.md).
