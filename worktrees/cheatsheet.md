# Git worktrees cheatsheet

*ODSC AI for Work Summit: Module 1 quick reference*

## Create

| Command | Does |
| --- | --- |
| `git worktree add -b <new-branch> <path> [<start>]` | New branch + new worktree (start defaults to `HEAD`) |
| `git worktree add <path> <existing-branch>` | Check out an existing branch in a new worktree |
| `git worktree add --detach <path> <commit>` | Throwaway worktree at a commit, no branch |
| `git worktree add --track -b <b> <path> origin/<b>` | New worktree tracking a remote branch (e.g. to review a PR) |

## Inspect

| Command | Does |
| --- | --- |
| `git worktree list` | All worktrees, their commit and branch |
| `git worktree list --porcelain` | Machine-readable output, for scripts |
| `git rev-parse --show-toplevel` | Root of the *current* worktree |
| `git rev-parse --git-common-dir` | The shared `.git` directory (same for all worktrees) |

## Maintain

| Command | Does |
| --- | --- |
| `git worktree remove <path>` | Delete a worktree (refuses if dirty) |
| `git worktree remove --force <path>` | Delete even with uncommitted changes ⚠️ |
| `git worktree prune [-v]` | Drop records for folders that no longer exist |
| `git worktree move <path> <new-path>` | Relocate a worktree |
| `git worktree lock <path> [--reason "…"]` | Protect from prune/remove |
| `git worktree unlock <path>` | Undo lock |
| `git worktree repair` | Fix links after moving the main repo or worktrees by hand |

## Per-worktree config

```bash
git config extensions.worktreeConfig true    # once per repo
git config --worktree core.hooksPath .hooks-agent    # applies to current worktree only
```

## Rules to remember

- One branch can be checked out in **one** worktree at a time.
- Commits are visible across worktrees immediately, with no fetch needed.
- **Shared:** objects, refs, config, hooks, **stash**.
- **Not shared:** working files, index, `HEAD`, ignored files (`.env`, `node_modules/`).
- Keep the main checkout on `main`. Do your work and run agents in the worktrees.

Recipes, setup tips, and troubleshooting: **[the field guide](guide.md)**.

## Workshop helpers (`worktrees/scripts/`)

```bash
wt-new.sh agent/issue-7            # branch + sibling worktree + copy .env
wt-status.sh                       # ahead/behind and dirty state for every worktree
wt-clean.sh [--yes]                # remove merged worktrees (dry run by default)
setup-sandbox.sh [--force]         # rebuild the practice repo
```
