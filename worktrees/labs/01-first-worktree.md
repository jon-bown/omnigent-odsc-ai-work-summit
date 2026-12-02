# Module 1, Lab 1: Your first worktree

**Goal:** create two worktrees, commit in one, see that the files are separate but the history is shared, then merge one and throw the other away. Plain git commands only.
**Time:** about 5 minutes

## Setup

From the root of this workshop repo:

```bash
export PATH="$PWD/worktrees/scripts:$PATH"
setup-sandbox.sh --force              # (re)creates ~/odsc-worktrees-sandbox/shop-api
cd ~/odsc-worktrees-sandbox/shop-api
```

`--force` rebuilds an existing sandbox (for example from the pre-workshop self-check). It only touches `~/odsc-worktrees-sandbox`.

`ls issues/` lists three open issues. The repo has one commit on `main`.

## Step 1: See the single worktree you already have

```bash
git worktree list
```

```
~/odsc-worktrees-sandbox/shop-api  37c7856 [main]
```

Git prints your full home directory where this shows `~` (for example `/Users/<you>` on macOS, `/home/<you>` on Linux and WSL), and your commit hash will differ. Same for every sample output in these labs.

Every repo starts with one worktree, the "main worktree": the folder you cloned into.

## Step 2: Add two worktrees, one per issue

```bash
git worktree add -b agent/issue-1-negative-qty ../shop-api-worktrees/agent-issue-1-negative-qty main
git worktree add -b agent/issue-3-money        ../shop-api-worktrees/agent-issue-3-money        main
```

The first command, piece by piece:

- `-b agent/issue-1-negative-qty` creates this new branch
- `../shop-api-worktrees/agent-issue-1-negative-qty` puts the worktree in this new folder
- `main` starts the new branch from this commit

### ✅ Checkpoint: what `git worktree list` should show

```bash
git worktree list
```

```
~/odsc-worktrees-sandbox/shop-api                                       37c7856 [main]
~/odsc-worktrees-sandbox/shop-api-worktrees/agent-issue-1-negative-qty  37c7856 [agent/issue-1-negative-qty]
~/odsc-worktrees-sandbox/shop-api-worktrees/agent-issue-3-money         37c7856 [agent/issue-3-money]
```

Three folders, three branches, one repository, same commit (both branches start from `main`). Only one line means the `add` commands failed; scroll up for the error.

## Step 3: Move between them

Moving between branches is just `cd`: no `git switch`, no stash, nothing to commit first.

```bash
cd ../shop-api-worktrees/agent-issue-1-negative-qty
git branch --show-current            # agent/issue-1-negative-qty

cd ../agent-issue-3-money
git branch --show-current            # agent/issue-3-money

cd ../agent-issue-1-negative-qty     # back to Issue 1 for the next step
```

## Step 4: Make a change in one worktree

Open `shop/cart.py` and add validation to `add()`:

```python
    def add(self, sku, unit_price, qty=1):
        if qty <= 0:
            raise ValueError("qty must be positive")
        if unit_price < 0:
            raise ValueError("unit_price must be non-negative")
        price, current = self.items.get(sku, (unit_price, 0))
        self.items[sku] = (price, current + qty)
```

Commit it:

```bash
git commit -am "Issue 1: reject non-positive quantities and negative prices"
```

Now look at the other two folders:

```bash
grep -c ValueError ../agent-issue-3-money/shop/cart.py         # 0: the Issue 3 worktree doesn't have it
grep -c ValueError ~/odsc-worktrees-sandbox/shop-api/shop/cart.py  # 0: neither does main
git -C ~/odsc-worktrees-sandbox/shop-api log --oneline --all  # ...but the commit IS visible from main
```

### ✅ Checkpoint: what you should see

```
0
0
0b430a4 Issue 1: reject non-positive quantities and negative prices
37c7856 Initial shop-api skeleton with three open issues
```

Two zeros, then two commits (your hashes will differ). A number other than 0 from the first `grep` means you edited the Issue 3 worktree by mistake: `cd` back to `agent-issue-1-negative-qty` and check `git branch --show-current`.

✅ **Key insight:** the *files* are isolated, but the *history* is shared. No push or fetch between worktrees.

## Step 5: Remove one, merge the other

Remove the unused Issue 3 worktree, then merge Issue 1 and remove its worktree.

```bash
cd ~/odsc-worktrees-sandbox/shop-api
git worktree remove ../shop-api-worktrees/agent-issue-3-money   # the folder is gone; the branch is kept
git branch -d agent/issue-3-money                                # nothing on it, so -d is safe

git merge agent/issue-1-negative-qty
git worktree remove ../shop-api-worktrees/agent-issue-1-negative-qty
git branch -d agent/issue-1-negative-qty
git worktree list                    # back to one line: main
```

`git worktree remove` only removes the folder, so each `remove` is followed by `git branch -d`.

**Stuck?** If a worktree folder was deleted by hand, `git worktree prune` clears git's record of it. To start the lab over, rebuild the sandbox and `cd` back into it (the rebuild deletes the folder you're in), then go back to Step 1:

```bash
cd ~ && setup-sandbox.sh --force && cd ~/odsc-worktrees-sandbox/shop-api
```

## Check yourself

1. You ran `git commit` in the worktree. Why could `main` merge it without a `git fetch`?
2. What would `git switch agent/issue-1-negative-qty` in the main checkout have done *before* Step 5? (You'll try it in Lab 4.)

**Next:** [Lab 2: One worktree per issue](02-worktree-per-issue.md)
