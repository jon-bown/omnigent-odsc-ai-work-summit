# Module 1: Git worktrees for parallel coding agents

*Part of the ODSC AI for Work Summit workshop materials. [Back to the main README](../README.md).*

By the end of this module you'll be able to:

- explain why two agents in one working directory is a bad idea, and how worktrees fix it
- create, inspect, and clean up one worktree per issue
- avoid the handful of gotchas that bite people running agents in parallel (shared stash, missing `.env`, port clashes, branch locks)
- set up the layout that Module 2 (Omnigent) builds on

Time: about 30–40 minutes for the labs.

---

## 1. The problem: one directory, many agents

A git checkout has exactly **one** working directory, **one** index (staging area), and **one** `HEAD`. Point two agents at it and they share all three:

```
            ┌──────────────── my-repo/ ────────────────┐
 Agent A ──▶│  HEAD: feature-a ← Agent B runs           │
            │        `git switch feature-b`...          │
 Agent B ──▶│  index: A's and B's staged changes mixed  │
            │  files: A's half-finished edit to cart.py │
            │         overwritten by B                  │
            └───────────────────────────────────────────┘
```

What goes wrong in practice:

- **Edit collisions.** Both agents touch `cart.py`. The last write wins and nobody notices until tests fail.
- **Branch whiplash.** One agent switches branches, and the other agent's files change under it mid-task.
- **Polluted commits.** `git add -A` from Agent A sweeps up Agent B's work-in-progress.
- **Untrustworthy tests.** A test run sees a mix of both agents' changes, so a pass or fail tells you nothing about either.

The common workaround, cloning the repo several times, works but wastes disk, duplicates fetches, and leaves you with clones that drift out of sync.

## 2. The fix: worktrees

A **worktree** is an extra working directory attached to the *same* repository. Each worktree has its own branch, index, and files, and they all share one object database and one set of refs.

```
                       ┌─────────── shared ───────────┐
                       │  .git objects (all commits)   │
                       │  refs (branches, tags)        │
                       │  config, hooks, STASH         │
                       └──────────────┬───────────────┘
           ┌──────────────────────────┼──────────────────────────┐
           ▼                          ▼                          ▼
   shop-api/ (main)       shop-api-worktrees/          shop-api-worktrees/
   HEAD: main             agent-issue-1-…              agent-issue-2-…
   own index + files      HEAD: agent/issue-1-…        HEAD: agent/issue-2-…
   ← you, the human       own index + files            own index + files
                          ← Agent A (Claude Code)      ← Agent B (Codex)
```

A commit made in any worktree is visible from all the others right away, with no push or fetch, because they share one repository. That's what makes review and merging cheap.

### What's shared vs. per-worktree

| Shared across all worktrees | Separate in each worktree |
| --- | --- |
| Commits and objects | Checked-out files |
| Branches and tags | `HEAD` (which branch you're on) |
| Remotes and `git fetch` results | Index / staging area |
| `.git/config` (by default) | Untracked and ignored files (`.env`, `node_modules/`, `.venv/`) |
| Hooks | In-progress merge/rebase state |
| **The stash** ⚠️ | |

Keep the last two rows in mind. They cause most of the surprises (see [§5 Gotchas](#5-gotchas-for-agent-workflows)).

### The one rule git enforces

**A branch can be checked out in only one worktree at a time.**

```
$ git switch agent/issue-2-discounts
fatal: 'agent/issue-2-discounts' is already used by worktree at '…/shop-api-worktrees/agent-issue-2-discounts'
```

For agents this rule helps you: two agents can't silently end up committing to the same branch.

---

## 3. Core commands

```bash
# Create a worktree on a NEW branch, starting from main
git worktree add -b agent/issue-1 ../shop-api-worktrees/agent-issue-1 main

# Create a worktree for an EXISTING branch
git worktree add ../shop-api-worktrees/review-pr-42 pr-42

# See every worktree and its branch
git worktree list

# Remove a worktree (refuses if it has uncommitted changes)
git worktree remove ../shop-api-worktrees/agent-issue-1

# Clean up records for worktree folders you deleted by hand
git worktree prune
```

The full list is in the **[cheatsheet](cheatsheet.md)**. For step-by-step recipes (reviewing a PR, a hotfix mid-feature, moving and repairing worktrees, auto-copying `.env`) and what each error means, see the **[field guide](guide.md)**.

## 4. A layout that scales

Put worktrees in a **sibling** directory named after the repo, one folder per branch:

```
~/code/
├── shop-api/                         ← main checkout (yours; keep it on main)
└── shop-api-worktrees/
    ├── agent-issue-1-negative-qty/   ← branch agent/issue-1-negative-qty
    ├── agent-issue-2-discounts/      ← branch agent/issue-2-discounts
    └── agent-issue-3-money/          ← branch agent/issue-3-money
```

Why a sibling folder and not inside the repo?

- Worktrees nested inside the main checkout show up as untracked files unless you gitignore them, and they confuse file watchers, test discovery, and agents that index "the whole repo."
- A predictable path lets scripts and harnesses (Omnigent in Module 2) find every agent's workspace.

Branch naming: use a prefix like `agent/` so agent branches are easy to filter (`git branch --list 'agent/*'`) and to target with policies (for example, "agents may only push to `agent/*`").

`scripts/wt-new.sh` sets up this layout for you.

> **You'll meet the other layout in Module 2.** Omnigent's `polly` orchestrator nests worktrees *inside* the repo, at `.worktrees/<task>` on branch `polly/<task>`, and hides them by adding `.worktrees/` to `.git/info/exclude`. That works, but the exclude applies to one clone only, so shared checkouts need a `.gitignore` entry. Either layout is fine. What matters is that it's consistent and predictable.

## 5. Gotchas for agent workflows

| Gotcha | What happens | What to do |
| --- | --- | --- |
| **Ignored files aren't copied** | A new worktree has no `.env`, `node_modules/`, or `.venv/`. The agent's first test run fails with missing config or deps. | Copy secrets/config in on create (`wt-new.sh` copies `.env` by default) and run your install step in each worktree. |
| **The stash is shared** | `git stash` in one worktree, `git stash pop` in another, and you've moved one agent's work into a different agent's branch. | Tell agents not to stash, or to use a temporary WIP commit instead. If you must stash: `git stash push -m "<unique tag>"` and apply by SHA. |
| **Port collisions** | Three agents each run `npm run dev` on port 3000. Two of them fail, or worse, test against the wrong server. | Give each worktree its own port, e.g. in its `.env`. |
| **Branch already checked out** | `fatal: '…' is already used by worktree` | Expected: that branch belongs to another worktree. Work there, or remove that worktree first. |
| **Deleting the folder by hand** | `rm -rf` leaves a stale entry; `git worktree list` marks it `prunable`. | `git worktree prune`. Better: always use `git worktree remove`. |
| **Removing a dirty worktree** | `fatal: '…' contains modified or untracked files, use --force to delete it` | That's git protecting you. Commit or check the diff first; use `--force` only when you mean it. |
| **Shared config** | `git config` in one worktree changes it for all of them. | For per-worktree settings, enable `git config extensions.worktreeConfig true` and then use `git config --worktree …`. |
| **Agent wanders out of its directory** | An agent `cd`s to the main checkout "to see the whole repo" and edits there. | Start the agent *inside* the worktree and tell it to stay there. Instructions only ask; a policy can enforce it. Omnigent ships a `worktree_guard` policy that confines an agent's file writes to its worktree, and Module 3 covers policies. |

## 6. Labs

Work through these in order. Every lab uses a disposable sandbox repo, so nothing you do touches real code.

| Lab | You'll practice |
| --- | --- |
| [Lab 1: Your first worktree](labs/01-first-worktree.md) | Creating, inspecting, and removing a worktree by hand |
| [Lab 2: One worktree per issue](labs/02-worktree-per-issue.md) | The helper scripts and three parallel workspaces |
| [Lab 3: Run agents in parallel](labs/03-parallel-agents.md) | Starting a different agent in each worktree, then reviewing and merging |
| [Lab 4: Break it on purpose](labs/04-gotchas.md) | Triggering each gotcha above so you recognize it live |

## 7. Helper scripts

All scripts live in [`scripts/`](scripts/) and can be run from anywhere inside a repo.

| Script | What it does |
| --- | --- |
| `setup-sandbox.sh [dir]` | Builds the throwaway `shop-api` practice repo with three issues. `--force` rebuilds it. |
| `wt-new.sh <branch> [base]` | Creates the branch and a sibling worktree, then copies `.env` and similar files in. |
| `wt-status.sh [base]` | One line per worktree: branch, commits ahead/behind, clean or dirty. |
| `wt-clean.sh [--yes] [base]` | Removes worktrees whose branches are merged. Dry run by default; never touches dirty, locked, or not-yet-committed worktrees. |

Optional: put them on your `PATH` for the session:

```bash
export PATH="$PWD/worktrees/scripts:$PATH"
```

---

**Next:** [Module 2: Omnigent, the CLI, and agents as code](../omnigent/README.md) runs each of these worktrees through Omnigent, with harnesses configured as code.
