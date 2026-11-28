# Lab 1: Your first worktree

**Goal:** create, use, and remove a worktree by hand, using only plain git commands.
**Time:** about 8 minutes

## Setup

From the root of this workshop repo:

```bash
export PATH="$PWD/worktrees/scripts:$PATH"
setup-sandbox.sh                      # creates ~/odsc-worktrees-sandbox/shop-api
cd ~/odsc-worktrees-sandbox/shop-api
```

Look around: `ls issues/` lists three open issues. The repo has one commit on `main`.

## Step 1: See the single worktree you already have

```bash
git worktree list
```

```
~/odsc-worktrees-sandbox/shop-api  37c7856 [main]
```

Git prints the full path: your own home directory where this shows `~` (for example `/Users/<you>` on macOS or `/home/<you>` on Linux and WSL). Your commit hash will differ too. The same goes for every sample output in these labs.

Every repo starts with exactly one worktree, the "main worktree," which is the folder you cloned into.

## Step 2: Add a worktree for Issue 1

```bash
git worktree add -b agent/issue-1-negative-qty \
    ../shop-api-worktrees/agent-issue-1-negative-qty main
```

Reading that command piece by piece:

- `-b agent/issue-1-negative-qty` creates this new branch
- `../shop-api-worktrees/agent-issue-1-negative-qty` puts the worktree in this new folder
- `main` starts the new branch from this commit

```bash
git worktree list
ls ../shop-api-worktrees/agent-issue-1-negative-qty
```

You now have two folders on two branches, backed by one repository.

## Step 3: Make a change in the new worktree

```bash
cd ../shop-api-worktrees/agent-issue-1-negative-qty
git branch --show-current            # agent/issue-1-negative-qty
```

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
git commit -am "Reject non-positive quantities and negative prices"
```

## Step 4: Confirm the main checkout was untouched

```bash
cd ~/odsc-worktrees-sandbox/shop-api
git branch --show-current            # still main
grep -c ValueError shop/cart.py      # 0: your edit isn't here
git log --oneline --all              # ...but the commit IS visible
```

✅ **Key insight:** the *files* are isolated, but the *history* is shared. There's no need to push or fetch between worktrees.

## Step 5: Merge and clean up

```bash
git merge agent/issue-1-negative-qty
git worktree remove ../shop-api-worktrees/agent-issue-1-negative-qty
git branch -d agent/issue-1-negative-qty
git worktree list                    # back to one worktree
```

## Check yourself

1. You ran `git commit` in the worktree. Why could `main` merge it without a `git fetch`?
2. What would `git switch agent/issue-1-negative-qty` in the main checkout have done *before* Step 5? (You'll try it in Lab 4.)

**Next:** [Lab 2: One worktree per issue](02-worktree-per-issue.md)
