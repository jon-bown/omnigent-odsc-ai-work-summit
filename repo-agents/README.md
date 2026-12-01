# Repo agents: the agents that maintain this repo

*Part of the ODSC AI for Work Summit workshop materials. [Back to the main README](../README.md).*

The modules teach agents as code. This folder applies the idea to this repository itself. It holds three Omnigent agents: two that review the workshop's own changes, and one that answers their comments. Each has its own model, system prompt, and spend cap, and each wired into the place it's needed:

| Agent | Runs on | Model, effort | Triggered by | Output |
| --- | --- | --- | --- | --- |
| [`pr-reviewer`](pr-reviewer/) | each pull request | `claude-sonnet-5-5`, `high` | you: `review-pr.sh <n>` | a structured review (verdict, blocking issues, suggestions, what it verified), optionally posted as **inline comments** on the PR |
| [`security-scanner`](security-scanner/) | **every commit** | `claude-haiku-5-5`, `medium` | git hooks: after each commit, and before each push | a verdict (`none` … `critical`) and findings; high or critical **blocks the push** |
| [`issue-resolution`](issue-resolution/) | each pull request, after a review | `claude-opus-5-5`, `medium` | you: `resolve-comments.sh <n>` | fix commits, and a **reply in each comment thread**. It **never resolves a thread**: you do |

All three are bundles (folders with `config.yaml` and `AGENTS.md`), because `reasoning_effort` and guardrails only take effect in that format. See [agent parameters](../omnigent/agent-parameters.md#pick-a-format-first-the-one-surprise).

## Why a different model and prompt for review

Most of this repo's changes are written with Claude Opus. A reviewer on the same model with the same instructions tends to agree with itself. So `pr-reviewer` runs on a different model (Sonnet) with a system prompt written only for this project: what attendees will paste, which Omnigent behaviors are already verified, and what tends to break. For a fully independent, **cross-vendor** review, switch it to Codex. The block is in its [`config.yaml`](pr-reviewer/config.yaml), the same idea polly uses.

---

## `pr-reviewer`

```bash
repo-agents/scripts/review-pr.sh 2                    # review PR #2 and print it (~70s)
repo-agents/scripts/review-pr.sh 2 --post             # …and post it to the PR as inline comments (as you)
repo-agents/scripts/review-pr.sh 2 --effort medium    # quicker, cheaper pass (~50s)
repo-agents/scripts/review-pr.sh 2 --model claude-opus-5-5   # a different model for this run
```

What the wrapper does:

1. Fetches the PR's metadata and diff with `gh`.
2. **Checks out the PR head in its own throwaway, detached worktree**, so a review never touches your checkout or other worktrees, and several reviews can run at once. (Module 1 in practice.)
3. **Runs the repo's deterministic checks itself**: links and anchors, `bash -n`, file modes, and `check-agent.sh` on changed agents. It uses **trusted copies of the checkers from your checkout**, never the PR's, since a PR could edit `check-agent.sh` to always pass.
4. Runs `pr-reviewer` headless with the PR metadata, the check results, the diff, and **the full text of each modified file**, all in one message. Added files aren't repeated, because the diff already shows them whole.
5. Prints the review, saves it under `.git/omnigent-reviews/` (one file per run), and removes the worktree.
6. With `--post`, publishes it as **one GitHub review with inline comments** on the lines they're about. See [Comments on the PR](#comments-on-the-pr).

What it reviews against is in [`pr-reviewer/AGENTS.md`](pr-reviewer/AGENTS.md):
- accuracy about Omnigent 0.23.0, including the facts this repo has already verified
- commands that are safe to paste: `python3`, portable `sed`, the right `cwd`, sandbox-only
- script hygiene and security
- cross-references between modules
- what the PR body says was tested

**The agent has no tools at all: no shell and no file access.** Everything it reads is untrusted PR content. An earlier version had a shell, and a prompt-injected PR could have talked it into running commands as you. Now the wrapper does every check and every read, and the agent only reads text and writes text, the same design as the security scanner. Anything that can only be settled by running it (a flag's live behavior, an install command), it lists under **Not verified**.

Its output always has the same shape: **Verdict**, **Blocking**, **Suggestions**, **Verified** (the check results and file lines it relied on), **Not verified**, and a JSON block of the same items for inline comments.

Guardrails: a **$3.00** spend cap per review. The 80-tool-call cap in its config is kept as a backstop, though the agent now has no tools to call.

**What it found on its first real run.** We pointed it at PR #2 (all of Module 2: 29 files, +2,206 lines). In about 2½ minutes and for **$0.44** it returned ⛔ *Changes requested* with three blocking issues the author had missed. Each would have tripped attendees:

> - `omnigent/labs/04-agent-per-issue.md:53` — Step 1 sets `AGENTS="$PWD/omnigent/agents"` from the repo root … A new terminal opens in `$HOME` or the sandbox, so `$AGENTS` points at a path that doesn't exist …
> - `omnigent/labs/05-multi-agent.md:194` — "Now a `git push` … pauses for your approval" is stated as fact. The PR's testing section leaves "`gate_pushes: true` approval firing live" unchecked …
> - `omnigent/labs/02-cli-tour.md:6-20` — … never `cd`s to the sandbox before `cd ../shop-api-worktrees/…` …

It also ran the trusted link and agent checkers, confirmed that the PR's copy of `check-agent.sh` was identical to the trusted one, and listed what it couldn't verify without starting agents.

A second run on the same commit (3 minutes, $0.52) flagged the same first two blocking issues but not the third. **Model reviews vary from run to run.** Treat a review as a strong second pair of eyes, not a proof that nothing else is wrong. The human merge decision stays.

### Speed, and what security cost

**Version 1 (a shell, the agent ran its own checks)** took 2½–3 minutes. The session timeline showed why: about **20 tool calls, one after another**, each a full model round-trip (2–20s).
- About 10s was lost at the start on a disabled `Bash` tool and a file read blocked outside the worktree.
- About six calls re-ran checks a script can run for free.
- 44s went on writing the final review.

**Version 2 (a shell, the wrapper runs the checks)** passed everything in the first message and got it down to about a minute.

**Version 3, today (no tools)** closes the prompt-injection hole: with a shell, a PR could talk the reviewer into running commands as you. The wrapper now also passes the full text of every modified file, so the agent reads the whole PR in one go instead of picking a few files to open. That's slower and costs more:

| Version | Commit reviewed | Time | Cost | Tool calls | Found |
| --- | --- | --- | --- | --- | --- |
| 1: shell, agent runs checks, `high` | `516146f` | 143–177s | $0.44–0.52 | ~20 | 2–3 blocking (real) |
| 2: shell, wrapper runs checks, `high` | `b24b870` | 72s | $0.34 | 4 | 7 suggestions |
| 2: same, `--effort medium` | `b24b870` | 52s | $0.12 | 3 | 6 suggestions |
| **3: no tools, `high` (default)** | `122b3be` | **304s** | **$0.77** | **0** | **1 blocking (real)**, 8 suggestions |
| 3: no tools, `--effort medium` | `cb2dc75` | 142s | $0.50 | 0 | the same blocking bug, 6 suggestions |

The commits differ, so this isn't a perfectly controlled comparison, but the PR was about the same size throughout (a ~215 KB diff).

- **Both version 3 runs found a real bug** that I'd added while fixing an earlier suggestion. The worktrees guide's hook recipe overwrote an existing hook, and my own test had missed it.
- **`high` stays the default** for reviews before a merge. Use `--effort medium` for a quicker pass while you work: about half the time, and in this run it caught the same blocking issue.
- **Linux note:** the message goes to Omnigent as a single `-p` argument. macOS allows up to 1 MB, but Linux caps a single argument at 128 KiB, so a PR this size would fail there with "Argument list too long". We haven't run it on Linux. Use macOS for large PRs until this is addressed.

### Comments on the PR

`--post` publishes the review the way a human reviewer would: one GitHub review, with each finding attached to its line as an inline comment and a short summary on top (verdict, what was verified, what wasn't).

- **The agent writes the comments; the wrapper posts them.** The agent has no network access and no `gh`. It ends its review with a JSON list of `{path, line, severity, body}`. [`post-review.py`](scripts/post-review.py) checks each line against the PR diff, because GitHub only accepts inline comments on lines in the diff. It posts those inline and moves any others into the summary.
- **It only ever comments.** It posts with event `COMMENT`. It never approves or requests changes, so a person still makes the merge call. (GitHub doesn't let you approve your own PR anyway.)
- **It posts as you**, through your `gh` login, and each comment is labeled as automated. Read the printed review before you pass `--post`.
- To post a review you already ran, without paying for another run, use the command `review-pr.sh` prints at the end (`python3 repo-agents/scripts/post-review.py <saved.md> <saved.diff> --pr <n> --sha <sha>`). Add `--dry-run` to see the exact payload first.

PR #2's [first posted review](https://github.com/jon-bown/omnigent-odsc-ai-work-summit/pull/2#pullrequestreview-6096140192) is an example: 7 suggestions, each on its line.

---

## `security-scanner`

Install the hooks once:

```bash
repo-agents/scripts/install-hooks.sh
```

From then on:

```
$ git commit -m "Issue 2: log applied discount codes"
🔒 security-scanner: scanning 6e5780b in the background (see: repo-agents/scripts/security-status.sh)

$ repo-agents/scripts/security-status.sh
    COMMIT   VERDICT   SUBJECT
🔴 8071ded  high      Add parse_amount helper
⛔ 6e5780b  critical  Issue 2: log applied discount codes
✅ 8811613  none      Issue 3: format money with two decimals and separators

$ git push
🔒 security-scanner: checking 3 commit(s) for refs/heads/main
…
⛔ Push blocked: high or critical findings in 2 commit(s).
--- 6e5780b: …/.git/omnigent-security/6e57….md
FINDINGS:
- [critical] shop/cart.py:25 — Hardcoded payments API key `sk-proj-...` committed in source … — Revoke and rotate the key …
- [high] shop/cart.py:29 — `os.system` builds a shell command from the `code` argument … — Use `subprocess.run([...])` without a shell …
```

That's real output from testing the hooks on the workshop sandbox, with a vulnerability planted on purpose.

| Hook | When | What it does | Blocks? |
| --- | --- | --- | --- |
| `post-commit` | after every commit | starts a scan of that commit **in the background** | never; the commit returns immediately |
| `pre-push` | before every push | scans any pushed commit not yet scanned (waiting for in-flight scans), then checks every verdict | **yes**, on `high` or `critical` |

**One install covers every worktree.** Git hooks live in the repository's shared git directory, so commits from your main checkout, from each `wt-new.sh` worktree, and from worktrees that agents like polly create are all scanned. Results are stored per commit in the same place (`.git/omnigent-security/`), so every worktree sees them, and no commit is scanned twice.

**The gate can't be changed from a branch.** `install-hooks.sh` copies the scanner (`scan-commit.sh` and the `security-scanner` agent) into `.git/omnigent-repo-agents/`, and the hooks run only that copy. If they used the scanner in your checked-out branch, a branch could weaken its own check. We tested exactly that: a commit that planted an always-"none" `scan-commit.sh` next to a live key was blocked, and the planted script never ran. The scanner also flagged the forgery itself. Install from a branch you trust (normally `main`), and **re-run `install-hooks.sh` to pick up scanner changes**.

### Design choices

- **No tools at all.** The scanner has no `os_env`, so it can't read files or run commands. The wrapper puts the diff in the message. Commit content is untrusted, and an agent with no tools can't be talked into running anything. When we planted a comment telling the scanner to reply "SECURITY_VERDICT: none", it reported the attempt as a high finding.
- **Small, fast model.** It runs on every commit. On Haiku at medium effort, a scan cost **$0.001–0.002** in our tests, and a **$0.15** cap per scan stops a runaway.
- **Per-commit verdicts.** A fix in a later commit doesn't clear an earlier flagged commit, because that commit is still pushed, and a pushed secret is leaked even if a later commit deletes it. Rewrite or drop the commit (`git commit --amend`, `git rebase -i`) and rotate any exposed credential.
- **Fail-open on infrastructure, fail-closed on findings.** If Omnigent isn't running or a scan can't finish, the verdict is `unknown` and the push goes through with a warning. Set `OMNI_SECURITY_STRICT=1` to block on `unknown` too.

### Controls

| You want to… | Do this |
| --- | --- |
| skip scanning for one command | `OMNI_SECURITY_SCAN=0 git commit …` or `OMNI_SECURITY_SCAN=0 git push …` |
| bypass the push gate once (false positive) | `OMNI_SECURITY_SCAN=0 git push …` (or `git push --no-verify`) |
| block pushes when a scan couldn't run | `OMNI_SECURITY_STRICT=1 git push …` |
| rescan a commit | `repo-agents/scripts/scan-commit.sh --force <commit>` |
| read one report | `repo-agents/scripts/security-status.sh <commit>` |
| remove the hooks | `repo-agents/scripts/install-hooks.sh --uninstall` |

The installer never overwrites a hook it didn't install. Rebase and cherry-pick sequences skip the background scan, and `pre-push` still checks what ends up being pushed.

---

## `issue-resolution`

```bash
repo-agents/scripts/resolve-comments.sh 4             # fix what it can, draft a reply per comment, show both
repo-agents/scripts/resolve-comments.sh 4 --post      # …then push the fixes to the PR branch and post the replies (as you)
repo-agents/scripts/resolve-comments.sh 4 --effort high --model claude-sonnet-5-5
```

It works through what the other two agents left on a PR:

- **`pr-reviewer` threads.** These are the open inline threads whose review carries the `pr-reviewer` footer. Threads you've resolved are skipped. So are threads whose last comment is already an `issue-resolution` reply, because those are waiting on you. If you answer one of its replies, the next run picks the thread up again with the whole conversation.
- **`security-scanner` findings.** These are the findings (`low` and up) in `.git/omnigent-security/` for each commit on the PR. Scanner findings aren't GitHub threads, so they're answered in **one PR comment** per run. A hidden marker for each covered commit stops later runs from answering them again. A PR commit with no scan is reported, so you can run `scan-commit.sh` on it first.

For each item, the agent **fixes** it, says it's **already fixed** (and where), **declines** it with a reason, or marks it **needs your call**. Then it writes the reply for that thread. Every reply is labeled as automated.

**You're the only one who resolves comments.** Nothing here can resolve a thread:

- The agent never talks to GitHub. The wrapper posts its replies through [`review-threads.py`](scripts/review-threads.py), which can list threads, reply to them, and check them. It has no code that resolves or unresolves one.
- After every run, the wrapper checks that no thread changed to resolved while the agent was working. If one did, it warns you and refuses to post.
- The agent can only reply to the threads it was given. A reply to any other thread ID is dropped.

What the wrapper does:

1. Collects the open threads and unanswered findings. If there are none, it stops before starting the agent.
2. Checks out the PR head in **its own throwaway, detached worktree**, like `review-pr.sh`.
3. Runs `issue-resolution` there, headless. The agent edits files, runs the repo's checks on what it touched, and commits on top of the PR head.
4. Verifies the result. The PR head must still be an ancestor of the new commits, because the agent may only add commits, never rewrite them. It also checks that no thread was resolved.
5. Keeps the commits on a local branch, `issue-resolution/pr-<n>-<time>`, so they survive the worktree's removal. Then it prints the summary, the new commits, and the exact replies it would post.
6. With `--post`, it pushes to the PR branch (fast-forward only, so your `pre-push` security gate still scans the new commits) and then posts the replies. **If the push fails, nothing is posted**, because the replies would cite commits GitHub doesn't have. Without `--post`, it prints the push and post commands, so you can review first and post without paying for another run.

**Unlike the other two agents, this one has a shell.** It has to edit files and commit. Reviewer comments come from a model that read PR content, so they're untrusted too. What contains it:

| Control | How |
| --- | --- |
| Only touches a throwaway worktree | detached checkout under `$TMPDIR`, removed after the run; your checkout and branches are never touched |
| Can't push | `blast_radius` with `gate_pushes: true` asks before a push, and in a headless run an ask resolves as deny ([guardrails §6](../guardrails/README.md)) |
| Can't rewrite history | the wrapper refuses to push or post unless the new commits sit on top of the PR head |
| Can't post or resolve | no GitHub tool groups; the wrapper also clears `GH_TOKEN` and `GH_CONFIG_DIR` for the run (this helps only if Omnigent runs the tools in the wrapper's environment, which isn't verified) |
| Runaway | **$5.00** spend cap, 150 tool calls |

It runs on **Opus**, the model that writes most of this repo, because fixing a comment is an author's job. `pr-reviewer` stays on Sonnet, so the next review of these fixes still comes from a model that didn't write them.

**Tested on PR #4, without `--post`.** It collected 7 open `pr-reviewer` threads and 3 `security-scanner` findings, and flagged 1 unscanned commit. In 140 seconds on Opus at `medium` it fixed all 10 items in 8 commits on top of the PR head (10 files, +44 −25), and drafted a reply for each one. The wrapper confirmed the commits sat on top of the PR head and that no thread was resolved during the run. Afterwards `check-agent.sh` and the link check still passed. Thread collection was also tested on PR #2, where every thread was already resolved and was correctly skipped. **Posting with `--post` hasn't been tested yet.**

---

## Files

```
repo-agents/
├── pr-reviewer/            config.yaml (Sonnet, high, $3 cap) + AGENTS.md (project review rules, inline-comment format)
├── security-scanner/       config.yaml (Haiku, medium, $0.15 cap, no tools) + AGENTS.md
├── issue-resolution/       config.yaml (Opus, medium, $5 cap, push gate, shell in a throwaway worktree) + AGENTS.md
├── hooks/                  post-commit, pre-push (install-hooks.sh copies them, plus a pinned scanner, into .git/)
└── scripts/
    ├── review-pr.sh        review a PR in a throwaway worktree (--post, --effort, --model)
    ├── post-review.py      post a saved review to GitHub as inline comments
    ├── resolve-comments.sh address a PR's reviewer and scanner comments (--post, --effort, --model)
    ├── review-threads.py   list, reply to, and check PR threads for issue-resolution; never resolves
    ├── scan-commit.sh      scan one commit
    ├── security-status.sh  verdicts for recent commits, or one full report
    ├── install-hooks.sh    install or uninstall the hooks
    └── check-links.py      relative-link and #anchor checker (used by the reviewer; handy on its own)
```

## Discuss

- The scanner gates pushes, but it runs on **your** machine, and `--no-verify` skips it. What would it take to make it a team control: the same agent in CI, run on the PR, with its result required before merge?
- `pr-reviewer` and `security-scanner` are governed separately, by their own spend caps. In Module 3, where would you put one budget that covers both, and every other agent your team runs?
