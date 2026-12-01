# Module 4, Lab 4: Review and merge

**Goal:** cross-review three agent branches, merge them (including a real conflict), and clean up the worktrees.
**Time:** about 5 minutes. **Cost:** an estimate of $0.05–0.15 per review on Sonnet, three reviews (a Sonnet review's cost wasn't recorded in testing).

## 1. Start from three finished branches

In the live workshop, **everyone seeds**: Module 3 runs one agent on one issue, and polly's demo branches are named `polly/*`, which `review-branch.sh --all` doesn't pick up. Seeding gives everyone the same three `agent/*` branches, one worktree each:

```bash
export PATH="$PWD/worktrees/scripts:$PWD/review/scripts:$PATH"   # from this repo's root

setup-sandbox.sh --force --with-origin
seed-agent-branches.sh --push
cd ~/odsc-worktrees-sandbox/shop-api
```

> `setup-sandbox.sh --force` **deletes and rebuilds** `~/odsc-worktrees-sandbox`. To review your *own* agents' branches from Module 3 instead, skip both commands and `cd ~/odsc-worktrees-sandbox/shop-api`.

```
seeded agent/issue-1-negative-qty  3ea299b Issue 1: reject non-positive quantities and negative prices  (tests pass)
seeded agent/issue-2-discounts  1d46e67 Issue 2: support percentage discount codes  (tests pass)
seeded agent/issue-3-money  dc21f6b Issue 3: format money with two decimals and thousands separators  (tests pass)
```

Your hashes will differ.

## 2. Cross-review every branch

```bash
review-branch.sh --all
```

For each unmerged `agent/*` branch, the script:
1. finds its issue file (`agent/issue-1-…` → `issues/001-…md`)
2. runs `python3 -m pytest -q` on the branch itself
3. gives the issue, the test result, the diff, and the changed files to [`branch-reviewer`](../agents/branch-reviewer/), a separate agent with its own instructions and no tools

The seeded branches were written by a script. When you review a branch **an agent** wrote, make it a real cross-review by picking a different model from the agent's. Module 3's agent uses `claude-sonnet-5-5`, and so does the reviewer by default:

```bash
review-branch.sh --model claude-opus-5-5 agent/issue-3-money
```

For a cross-**vendor** review (Claude's work reviewed by Codex, or the other way round), change the reviewer's harness in a copy of [`branch-reviewer/config.yaml`](../agents/branch-reviewer/config.yaml), as its comment describes. See [Bring your own harness](../../omnigent/bring-your-own-harness.md).

> `review-branch.sh` **runs each branch's tests on your machine**, unsandboxed. Only review branches whose code you'd be willing to run yourself. On branches you didn't seed, read any `conftest.py` and test-file changes first (`git diff main...<branch> -- tests/ '*conftest.py'`): pytest runs them.

Each review takes about 20–30 seconds and looks like this:

```
## Review: agent/issue-1-negative-qty

**Verdict:** ✅ Ready to merge

The branch adds `ValueError` checks to `Cart.add()` for `qty <= 0` and `unit_price < 0`, and tests for both. …

### Acceptance criteria
- ✅ "`add()` raises `ValueError` for `qty <= 0` or `unit_price < 0`." — `shop/cart.py:9-12` …
- ✅ "Tests cover both cases." — `test_add_rejects_non_positive_qty` covers 0 and -3 …
```

Read each verdict, then read the diff yourself: `git diff main...agent/issue-1-negative-qty`. **The review is advice. The merge is your decision.**

## 3. Merge, and resolve the conflict

Merge in this order. The first two are clean:

```bash
git merge --no-edit agent/issue-3-money          # touches shop/format.py only
git merge --no-edit agent/issue-1-negative-qty   # touches cart.py: add()
```

The third conflicts:

```bash
git merge --no-edit agent/issue-2-discounts
```

```
Auto-merging shop/cart.py
Auto-merging tests/test_cart.py
CONFLICT (content): Merge conflict in tests/test_cart.py
Automatic merge failed; fix conflicts and then commit the result.
```

`shop/cart.py` merged by itself: the two agents changed different parts of it. `tests/test_cart.py` didn't, because both appended their tests at the end. Open it and you'll see:

```
<<<<<<< HEAD
def test_add_rejects_non_positive_qty():
    …Issue 1's tests…
=======
def test_valid_code_discounts_total():
    …Issue 2's tests…
>>>>>>> agent/issue-2-discounts
```

You want **both** sets of tests. Delete the three marker lines (`<<<<<<<`, `=======`, `>>>>>>>`) and keep everything between them. Then:

```bash
grep -c '^<<<<<<<' tests/test_cart.py     # 0
python3 -m pytest -q                      # 11 passed
git add tests/test_cart.py
git commit --no-edit
git log --oneline --graph -8
```

## 4. Clean up

```bash
wt-clean.sh            # dry run: lists the three merged worktrees it would remove
wt-clean.sh --yes      # removes the worktrees and their branches
git worktree list      # just main
```

`wt-clean.sh` only removes worktrees whose branches are merged, have no uncommitted changes, and aren't locked. An agent's unfinished work is never deleted.

## Optional: the same loop on GitHub

With a real GitHub repo, each agent pushes its branch and opens a PR, and the review lands on the PR as inline comments. This needs the `gh` CLI, signed in. Run it **from the workshop repo's root** (not the sandbox, which has no GitHub remote), on a PR in a repo you control:

```bash
repo-agents/scripts/review-pr.sh <pr-number>           # print the review
repo-agents/scripts/review-pr.sh <pr-number> --post    # post it to the PR as inline comments (as you)
```

That reviewer is tuned to this workshop repo's own conventions. See [repo agents](../../repo-agents/README.md) for how it works and how to adapt it.

## Check yourself

1. The reviewer said ✅ and the tests passed. What would you still look at before merging?
2. `cart.py` merged cleanly even though two agents edited it. Is a clean merge proof that the combined code is right? (Hint: what did `pytest` tell you after the merge?)
3. Which of this repo's three issues would you **not** have run in parallel, using the checklist in the [Module 4 README](../README.md#4-is-this-work-safe-to-run-in-parallel)?

**Next:** the [Module 4 README](../README.md) covers the adoption path and the questions for product and security leads.
