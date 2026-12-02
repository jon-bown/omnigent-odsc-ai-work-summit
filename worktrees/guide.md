# Git worktrees: a field guide

*ODSC AI for Work Summit: Module 1 reference. [Back to the tutorial](README.md).*

Recipes, setup, and what each error means. For the **why**, see the [tutorial](README.md); for every **command**, the [cheatsheet](cheatsheet.md).

> Every recipe and error message here was run against **Git 2.54** on macOS. Anything that needs a newer Git than the workshop's 2.38 minimum says so.

**Contents:** [Pick the right tool](#pick-the-right-tool) · [Set up once](#set-up-once) · [Recipes](#recipes) · [Per-worktree setup](#per-worktree-setup) · [Moving things](#moving-things) · [Troubleshooting](#troubleshooting)

---

## Pick the right tool

| You want to… | Use | Why not a worktree? |
| --- | --- | --- |
| Work on two branches **at the same time** (you and an agent, or two agents) | **worktree** | — |
| Review a PR or reproduce a bug without disturbing your work | **worktree** (detached) | — |
| Keep a long build, test run, or dev server going while you work elsewhere | **worktree** | — |
| Quickly look at another branch and come straight back | `git switch` | Fine if your tree is clean and nothing is running |
| Park a half-finished change for a few minutes | a WIP commit (or `git stash`) | The stash is shared by **all** worktrees, so prefer a WIP commit |
| A fully separate copy: different remotes, different Git config, a sandbox you'll hand to someone | `git clone` | Worktrees share config, hooks, refs, and the stash |

Rule of thumb: if two things need to **exist on disk at once**, use a worktree.

---

## Set up once

### A layout and naming scheme

```
~/code/
├── shop-api/                        ← main checkout: keep it on main, don't work here
└── shop-api-worktrees/
    ├── feat-discount-codes/         ← branch feat/discount-codes
    ├── agent-issue-1-negative-qty/  ← branch agent/issue-1-negative-qty
    └── pr-42/                       ← detached, for review
```

- **Sibling folder** named after the repo, so worktrees stay out of the repo and every tool finds them in one place.
- **Folder = branch with `/` replaced by `-`.** That's what [`scripts/wt-new.sh`](scripts/wt-new.sh) does.
- **Branch prefixes say who owns the branch**: `feat/`, `fix/`, `agent/`, `review/`. Filter with `git branch --list 'agent/*'`.

Polly, Omnigent's orchestrator, uses worktrees inside the repo at `.worktrees/<task>`, hidden by `.git/info/exclude` ([Module 2, Lab 5](../omnigent/labs/05-multi-agent.md)). Either works; pick one and stick to it.

### Optional settings worth turning on

```bash
# Store links between the repo and its worktrees as RELATIVE paths, so you can move
# or mount the whole folder (Docker, a synced drive) without repairing anything. Git 2.48+.
git config worktree.useRelativePaths true

# Allow settings that apply to one worktree only (see "Per-worktree setup").
git config extensions.worktreeConfig true
```

### A shell function to jump between worktrees

Add this to `~/.bashrc` or `~/.zshrc`:

```bash
# wtcd <text>: cd into the first worktree whose branch name contains <text>
wtcd() {
  local dir
  dir="$(git worktree list --porcelain | awk -v q="$1" '
    /^worktree / { p = substr($0, 10) }
    /^branch /   { b = substr($0, 8); sub("refs/heads/", "", b); if (index(b, q)) { print p; exit } }')"
  if [ -n "$dir" ]; then cd "$dir"; else echo "no worktree with a branch matching '$1'" >&2; return 1; fi
}
```

```
$ wtcd discount
$ pwd
~/code/shop-api-worktrees/feat-discount-codes      # printed with your full home directory
```

---

## Recipes

Run these from the main checkout unless the recipe says otherwise.

### Start a new task from the latest `main`

```bash
git fetch
git worktree add --no-track -b feat/discount-codes ../shop-api-worktrees/feat-discount-codes origin/main
cd ../shop-api-worktrees/feat-discount-codes
# …work, commit…
git push -u origin feat/discount-codes        # first push sets the upstream to the right branch
```

**Why `--no-track`:** without it, the branch tracks `origin/main` (`branch 'feat/discount-codes' set up to track 'origin/main'`) and `git status` compares you against `main`. `--no-track` leaves the upstream unset until your first `push -u`. Starting from `origin/main` also means you needn't update the main checkout first.

### Work on a branch that exists only on the remote

```bash
git fetch
git worktree add ../shop-api-worktrees/feat-y feat-y
```

If there's no local `feat-y` but there is an `origin/feat-y`, Git creates the local branch and sets it to track the remote one: `branch 'feat-y' set up to track 'origin/feat-y'`.

### Review a pull request without touching your work

```bash
git fetch origin pull/42/head                                  # GitHub's ref for PR #42
git worktree add --detach ../shop-api-worktrees/pr-42 FETCH_HEAD
cd ../shop-api-worktrees/pr-42
# read, run the tests, try it…
cd - && git worktree remove ../shop-api-worktrees/pr-42
```

`--detach` creates no local branch, so there's nothing to clean up but the folder. It's also a safe place for a review agent: it can run the PR's code without touching your branches.

### Ship an urgent fix while you're mid-feature

```bash
git fetch
git worktree add --no-track -b fix/checkout-crash ../shop-api-worktrees/fix-checkout-crash origin/main
cd ../shop-api-worktrees/fix-checkout-crash
# fix, test, commit, push, open the PR
cd - && git worktree remove ../shop-api-worktrees/fix-checkout-crash
```

No stashing or switching: your feature worktree, uncommitted changes and dev server included, is untouched.

### Compare two versions side by side

```bash
git worktree add --detach ../shop-api-worktrees/v1 v1.0      # a tag, commit, or branch
git worktree lock ../shop-api-worktrees/v1 --reason "benchmark running"
# run the old and new versions next to each other…
git worktree unlock ../shop-api-worktrees/v1
git worktree remove ../shop-api-worktrees/v1
```

`lock` stops `prune` and `remove` from deleting it; the reason shows in `git worktree list -v`.

### Try something you'll probably throw away

```bash
git worktree add --detach ../shop-api-worktrees/spike HEAD
# experiment freely…
git worktree remove --force ../shop-api-worktrees/spike      # --force: discard the changes
```

If the experiment works out, run `git switch -c spike/idea` inside it before removing it, and keep the branch.

### Start an unrelated branch (docs site, `gh-pages`)

```bash
git worktree add --orphan -b gh-pages ../shop-api-worktrees/gh-pages     # Git 2.42+
```

You get an empty worktree on a branch with no history (`## No commits yet on gh-pages`). Handy for a static site built from `main`.

### Keep a long-running branch up to date with `main`

Do it **inside that branch's worktree**:

```bash
cd ../shop-api-worktrees/feat-discount-codes
git fetch && git rebase origin/main
```

From anywhere else, Git refuses:

```
$ git rebase main feat/discount-codes
fatal: 'feat/discount-codes' is already used by worktree at '…/shop-api-worktrees/feat-discount-codes'
```

### Run a command in another worktree without leaving this one

```bash
git -C ../shop-api-worktrees/feat-discount-codes status -sb
git -C ../shop-api-worktrees/feat-discount-codes log --oneline -3
(cd ../shop-api-worktrees/feat-discount-codes && python3 -m pytest -q)
```

Compare branches from anywhere, no fetch needed: `git diff main...feat/discount-codes`.

### See what's going on everywhere

```bash
git worktree list -v           # every worktree, its branch, plus lock reasons and "prunable"
git branch -v                  # "+" marks branches checked out in another worktree; "*" is this one
worktrees/scripts/wt-status.sh # ahead/behind and clean/dirty, one line per worktree
```

```
$ git branch -v
+ feat-y   c912b68 y
+ feat/x   cee9f29 v1
* main     cee9f29 v1
```

### One worktree per coding agent

1. `wt-new.sh agent/<issue>` for each task.
2. Start each agent **inside** its worktree.
3. Review from the main checkout: `wt-status.sh`, then run each worktree's tests yourself.
4. Merge, then `wt-clean.sh --yes`.

Full walk-through: [Lab 3](labs/03-parallel-agents.md). Module 2 runs the same flow through Omnigent.

### Finish up: merge and clean up

```bash
git worktree remove ../shop-api-worktrees/feat-discount-codes   # refuses if there are uncommitted changes
git branch -d feat/discount-codes                               # refuses if the branch isn't merged
git worktree prune                                              # forget folders someone deleted by hand
```

In bulk: `worktrees/scripts/wt-clean.sh` previews, `--yes` removes. It only touches merged, clean, unlocked worktrees.

---

## Per-worktree setup

A new worktree has your tracked files and nothing else. Plan for the rest.

### Copy `.env` and friends automatically

A `post-checkout` hook runs on `git worktree add` with the previous HEAD set to all zeros, so it can tell a new worktree from a `git switch` (where it doesn't fire). Hooks are shared, so one install covers every worktree. Run this from any worktree; it won't overwrite an existing hook:

```bash
hook="$(git rev-parse --path-format=absolute --git-path hooks)/post-checkout"
if [ -e "$hook" ]; then
  echo "A post-checkout hook already exists at $hook. Add the block below to it instead."
else
cat > "$hook" <<'EOF'
#!/usr/bin/env bash
# $1 = previous HEAD: all zeros when `git worktree add` creates a new worktree
if [[ "$1" =~ ^0+$ ]]; then
  main="$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")"
  for f in .env .env.local; do
    [[ -f "$main/$f" && ! -e "$f" ]] && cp "$main/$f" "$f" && echo "post-checkout: copied $f"
  done
fi
exit 0
EOF
chmod +x "$hook"
fi
```

```
$ git worktree add -b feat/hook ../shop-api-worktrees/feat-hook
Preparing worktree (new branch 'feat/hook')
post-checkout: copied .env
```

### Dependencies, ports, and other untracked state

| Thing | Per worktree? | Do this |
| --- | --- | --- |
| `node_modules/`, `.venv/`, build output | yes, never shared | `npm ci`, `uv sync`, `python3 -m venv .venv && …` in each new worktree. Add it to the hook above if it's fast. |
| Dev-server ports | collide | Give each worktree its own port in its `.env` (for example `PORT=3001`, `3002`) |
| Submodules | **not** checked out | In each new worktree: `git submodule update --init --recursive`. Until then, the submodule folder is empty. |
| Editor/IDE | — | Open each worktree as its own window or project |

### Settings for one worktree only

With `extensions.worktreeConfig` on (see [Set up once](#set-up-once)), `--worktree` settings apply only where you run them:

```bash
cd ../shop-api-worktrees/agent-issue-1-negative-qty
git config --worktree user.name  "claude-code agent"
git config --worktree user.email "agent@example.com"
```

Commits from that worktree are now attributed to the agent; other worktrees keep your identity. Plain `git config` still changes every worktree.

---

## Moving things

| You moved… | What breaks | Fix |
| --- | --- | --- |
| one worktree | nothing, if you use `git worktree move` | `git worktree move ../old-path ../new-path` |
| the **main** repo folder | every linked worktree: `fatal: not a git repository: (null)` | run `git worktree repair` once, **inside the moved main repo** |
| the **whole** folder (repo and worktrees together) | every link, with absolute paths | `git worktree repair <worktree-path>…` from the main repo, listing each worktree |
| the whole folder, with **relative paths** | nothing | Nothing to fix. That's the reason to set `worktree.useRelativePaths true` (Git 2.48+) |

`repair` prints lines like `repair: .git file broken: …` or `repair: gitdir incorrect: …`. Those describe what it fixed, not new errors. Check with `git -C <worktree> status`.

---

## Troubleshooting

| You see | It means | Do this |
| --- | --- | --- |
| `fatal: 'X' is already used by worktree at '…'` | That branch is checked out in another worktree (on `switch`, `checkout`, or `rebase`) | Work in that worktree, or remove it first. Don't reach for `--ignore-other-worktrees` unless you're sure. |
| `error: cannot delete branch 'X' used by worktree at '…'` | You tried `git branch -d` on a branch that's still checked out somewhere | `git worktree remove <that path>`, then delete the branch |
| `fatal: '…' contains modified or untracked files, use --force to delete it` | `worktree remove` is protecting uncommitted work | Commit it or look at the diff; use `--force` only to throw it away |
| `prunable` in `git worktree list` | The folder was deleted without `git worktree remove` | `git worktree prune -v` (preview first with `--dry-run`) |
| `fatal: not a git repository: (null)` inside a worktree | The main repo (or everything) moved | See [Moving things](#moving-things) |
| Submodule folder is empty | Worktrees don't initialize submodules | `git submodule update --init --recursive` |
| App can't find its config or dependencies | Ignored files aren't in new worktrees | Copy `.env` (or use the hook above) and reinstall dependencies |
| `git stash pop` brought in someone else's changes | The stash is **shared** by every worktree | Use WIP commits, or `git stash push -m "<unique tag>"` and apply by SHA |
| `git status` compares against `main` on a new branch | It was created from `origin/main` **with** tracking | `git branch --unset-upstream`, then `git push -u origin <branch>`. Next time use `--no-track`. |

---

**See also:** the [tutorial](README.md) for the concepts, the [cheatsheet](cheatsheet.md) for every command on one page, and the [labs](README.md#6-labs) to practise in a sandbox.
