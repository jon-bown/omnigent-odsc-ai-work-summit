# Module 1, Lab 1: Your first worktree

**Goal:** create two worktrees, move between them, and remove them, using only plain git commands.
**Time:** about 5 minutes

## Setup

From the root of this workshop repo:

```bash
export PATH="$PWD/worktrees/scripts:$PATH"
setup-sandbox.sh --force              # (re)creates ~/odsc-worktrees-sandbox/shop-api
cd ~/odsc-worktrees-sandbox/shop-api
```

`--force` rebuilds the sandbox if you already made one (for example in the pre-workshop self-check). It only ever touches `~/odsc-worktrees-sandbox`.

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

## Step 2: Add two worktrees, one per issue

```bash
git worktree add -b agent/issue-1-negative-qty ../shop-api-worktrees/agent-issue-1-negative-qty main
git worktree add -b agent/issue-3-money        ../shop-api-worktrees/agent-issue-3-money        main
```

Reading the first command piece by piece:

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

Three folders, three branches, one repository. Every line shows the same commit, because both new branches start from `main`. If you see only one line, the `add` commands failed; scroll up for the error.

## Step 3: Move between them

Each worktree is just a folder, so moving between branches is `cd`. There's no `git switch`, no stash, and nothing to commit first.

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

✅ **Key insight:** the *files* are isolated, but the *history* is shared. There's no need to push or fetch between worktrees.

## Step 5: Remove one, merge the other

You didn't use the Issue 3 worktree, so remove it. Then merge Issue 1 and remove its worktree too.

```bash
cd ~/odsc-worktrees-sandbox/shop-api
git worktree remove ../shop-api-worktrees/agent-issue-3-money   # the folder is gone; the branch is kept
git branch -d agent/issue-3-money                                # nothing on it, so -d is safe

git merge agent/issue-1-negative-qty
git worktree remove ../shop-api-worktrees/agent-issue-1-negative-qty
git branch -d agent/issue-1-negative-qty
git worktree list                    # back to one line: main
```

`git worktree remove` only removes the folder. The branch stays until you delete it, which is why each `remove` is followed by `git branch -d`.

## Check yourself

1. You ran `git commit` in the worktree. Why could `main` merge it without a `git fetch`?
2. What would `git switch agent/issue-1-negative-qty` in the main checkout have done *before* Step 5? (You'll try it in Lab 4.)

**Next:** [Lab 2: One worktree per issue](02-worktree-per-issue.md)
