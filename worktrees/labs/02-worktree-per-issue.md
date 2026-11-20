# Lab 2: One worktree per issue

**Goal:** stand up three isolated, ready-to-run workspaces, one per issue, using the helper scripts.
**Time:** about 8 minutes

## Setup

Start from a fresh sandbox so everyone is in the same state:

```bash
export PATH="/path/to/this-repo/worktrees/scripts:$PATH"   # if not already set
setup-sandbox.sh --force
cd ~/odsc-worktrees-sandbox/shop-api
```

## Step 1: Notice the file git doesn't track

```bash
cat .env          # API_KEY=sandbox-not-a-real-key
git status        # clean: .env is gitignored
```

Real projects always have files like this: secrets, local config, installed dependencies. Keep it in mind for Step 3.

## Step 2: Create a worktree per issue

```bash
wt-new.sh agent/issue-1-negative-qty
wt-new.sh agent/issue-2-discounts
wt-new.sh agent/issue-3-money
```

Each call:

1. creates the branch from your current `HEAD`
2. adds a worktree at `../shop-api-worktrees/<branch with / replaced by ->`
3. copies `.env` (and `.env.local` if present) into it

## Step 3: Compare with a plain `git worktree add`

```bash
git worktree add -b scratch ../scratch-plain main
ls -a ../scratch-plain | grep .env      # nothing: plain worktrees don't get .env
ls -a ../shop-api-worktrees/agent-issue-1-negative-qty | grep .env   # .env is there
git worktree remove ../scratch-plain && git branch -d scratch
```

This is the most common "my agent's tests fail in the worktree but pass in main" problem. For your own projects, extend the bootstrap step with whatever setup the project needs:

```bash
WT_COPY_FILES=".env .env.local config/dev.yaml" wt-new.sh agent/issue-4
# then, inside the worktree:  npm ci   /   uv sync   /   pip install -e .
```

## Step 4: Get a status view of everything

```bash
wt-status.sh
```

```
PATH                                          BRANCH                       AHEAD/BEHIND   STATE
shop-api                                      main                                    -   clean
shop-api-worktrees/agent-issue-1-negative-qty agent/issue-1-negative-qty          +0/-0   clean
shop-api-worktrees/agent-issue-2-discounts    agent/issue-2-discounts             +0/-0   clean
shop-api-worktrees/agent-issue-3-money        agent/issue-3-money                 +0/-0   clean
```

Keep this open in a spare terminal during Lab 3 (`watch -n 5 wt-status.sh` if you have `watch`). It's a simple dashboard for your agents.

## Check yourself

1. Issues 1 and 2 both touch `shop/cart.py`. Will the agents collide while they work? Will they collide at merge time? (Answers: no, and maybe. Lab 3 covers that.)
2. Why does `wt-new.sh` resolve paths from the *main* worktree even when you run it from inside another worktree?

**Next:** [Lab 3: Run agents in parallel](03-parallel-agents.md)
