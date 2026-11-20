# Lab 4: Break it on purpose

**Goal:** trigger each common worktree failure once, in a safe place, so you recognize it when an agent hits it.
**Time:** about 8 minutes

## Setup

```bash
setup-sandbox.sh --force
cd ~/odsc-worktrees-sandbox/shop-api
wt-new.sh agent/a
wt-new.sh agent/b
WT=../shop-api-worktrees
```

---

## 1. Same branch, two worktrees

```bash
git switch agent/a
```

```
fatal: 'agent/a' is already used by worktree at '…/shop-api-worktrees/agent-a'
```

**Why it's good:** git guarantees that one branch has one working directory, so two agents can't commit to the same branch.
**Fix:** work in the existing worktree, or `git worktree remove` it first.

---

## 2. The shared stash

```bash
(cd $WT/agent-a && echo "# A's work" >> shop/cart.py && git stash push -m "A wip")
(cd $WT/agent-b && git stash list)
```

```
stash@{0}: On agent/a: A wip
```

Agent B can see, and `pop`, Agent A's stash. If two agents both "stash, do something, pop," they can swap each other's work between branches.

**Fix:** tell agents never to stash. Use a WIP commit instead (`git commit -m "WIP"`, then `git reset --soft HEAD~1` later). If you must stash, tag it uniquely and apply by SHA, not with `pop`.

Clean up: `(cd $WT/agent-a && git stash pop)`

---

## 3. Removing a dirty worktree

```bash
git worktree remove $WT/agent-a
```

```
fatal: '…/agent-a' contains modified or untracked files, use --force to delete it
```

**Why it's good:** this is your last line of defense against deleting an agent's uncommitted work.
**Fix:** review with `git -C $WT/agent-a diff`, commit or discard, then remove. Use `--force` only after you've looked.

Clean up: `git -C $WT/agent-a checkout -- .`

---

## 4. Deleting the folder by hand

```bash
rm -rf $WT/agent-b
git worktree list
```

```
…/shop-api-worktrees/agent-b  37c7856 [agent/b] prunable
```

Git still thinks the worktree exists, and the branch is still "in use."

```bash
git worktree prune -v
```

```
Removing worktrees/agent-b: gitdir file points to non-existent location
```

**Fix:** always use `git worktree remove`. If someone (or some agent) already deleted the folder, run `prune`.

---

## 5. Port collisions (thought exercise)

The sandbox has no server, but picture each worktree running `npm run dev` on port 3000. The second and third agents either crash or, worse, run tests against the *first* agent's server.

**Fix:** give each worktree its own port. For example, add a line to each worktree's `.env` after `wt-new.sh`:

```bash
echo "PORT=$((3000 + RANDOM % 1000))" >> $WT/agent-a/.env
```

---

## 6. Locking a long-running worktree

If an agent's worktree lives on removable or network storage, or you just want to protect it from cleanup scripts:

```bash
git worktree lock $WT/agent-a --reason "agent run in progress"
wt-clean.sh              # will skip it
git worktree unlock $WT/agent-a
```

---

## Clean up

```bash
git worktree remove --force $WT/agent-a
git branch -D agent/a agent/b
git worktree prune
```

**You've finished Module 1.** Back to the [module overview](../README.md).
