<div align="center">

<a href="https://github.com/omnigent-ai/omnigent"><img src="docs/images/omnigent-logo.svg" alt="Omnigent logo" height="96" /></a>
&nbsp;&nbsp;&nbsp;&nbsp;
<a href="https://git-scm.com/docs/git-worktree"><img src="docs/images/git-logo.svg" alt="Git logo" height="96" /></a>

# One Harness to Rule Them All

### Governing parallel coding agents with Omnigent and Git worktrees

**Workshop materials for [ODSC AI for Work Summit](https://odsc.com/) — New York, December 2026**

[![ODSC AI for Work Summit](https://img.shields.io/badge/ODSC-AI_for_Work_Summit_2026-0B5FFF)](https://odsc.com/)
[![Omnigent 0.24+](https://img.shields.io/badge/Omnigent-0.24%2B-E60C7F)](https://github.com/omnigent-ai/omnigent)
[![Git 2.38+](https://img.shields.io/badge/Git-2.38%2B-F05032?logo=git&logoColor=white)](https://git-scm.com/docs/git-worktree)
[![Python 3](https://img.shields.io/badge/Python-3-3776AB?logo=python&logoColor=white)](https://www.python.org/)
[![Platform: macOS · Linux · WSL](https://img.shields.io/badge/platform-macOS%20%7C%20Linux%20%7C%20WSL-lightgrey)](#before-the-workshop)
[![Harness: bring your own](https://img.shields.io/badge/harness-bring_your_own-26A079)](omnigent/bring-your-own-harness.md)

[**Start the workshop**](worktrees/README.md) · [Prerequisites](#before-the-workshop) · [Repository layout](#repository-layout) · [Bring your own harness](omnigent/bring-your-own-harness.md) · [Omnigent docs](https://omnigent.ai/docs)

</div>

Hands-on resources, examples, and policy configs for running several coding agents in parallel, safely, on one codebase.

---

## Why this workshop exists

Most teams now use more than one coding agent: Claude Code on one team, Codex on another, a home-grown tool elsewhere. Each keeps its own sessions, permissions, and spend tracking, so governance gets repeated or skipped, and several agents in one working directory collide.

Two tools address this:

| Tool | What it solves |
| --- | --- |
| **Git worktrees** | Each agent gets its own branch *and* working directory, so parallel runs never collide on the same files. In Git since 2015 (v2.5); far more useful now that several agents work on one codebase at once. |
| **[Omnigent](https://github.com/omnigent-ai/omnigent)** | An open-source (Apache 2.0) meta-harness from Databricks that sits above the coding agents and keeps policies, sessions, and review in one place. [Docs](https://omnigent.ai/docs) |

> **Your coding agent, not ours.** The demos run on Claude Code and the Claude Agent SDK because the presenter uses them. Nothing depends on that: each agent names its harness on one line, and everything around it works the same for Codex, OpenCode, Pi, or your own agent. [Bring your own harness](omnigent/bring-your-own-harness.md) shows the swap.

## What you'll do

1. Start from a shared repository.
2. Create a **worktree per issue**.
3. Run each issue through **Omnigent** with a different harness, configured as code.
4. Put agents under policies that:
   - **limit spend**
   - **cap how many workers an orchestrator starts at once**
   - **require human approval before any push**
5. Trigger each policy live (the dispatch cap in a fan-out demo, the others in your own lab).
6. Cross-review and merge the resulting branches, locally (a GitHub PR version is shown too).

You'll leave with a demo repository, policy examples, and a sense of where Omnigent fits in your workflow.

**Who it's for:** AI engineers, platform leads, and architects whose teams already use coding agents; product and security leads too.

---

## Repository layout

```
.
├── README.md                  ← you are here
├── worktrees/                 ← Module 1: Git worktrees for parallel agents
│   ├── README.md              ← the tutorial (start here)
│   ├── cheatsheet.md          ← one-page command reference
│   ├── guide.md               ← field guide: recipes, per-worktree setup, troubleshooting
│   ├── labs/                  ← step-by-step exercises
│   └── scripts/               ← sandbox repo + worktree helpers
├── omnigent/                  ← Module 2: Omnigent, the CLI, and agents as code
│   ├── README.md              ← concepts: meta-harness, harness families, agent YAML
│   ├── bring-your-own-harness.md ← swap the demo's Claude harnesses for yours
│   ├── agent-parameters.md    ← model, reasoning effort, auth, sub-agents, …
│   ├── command-guide.md       ← every CLI command and flag, grouped by task
│   ├── cheatsheet.md          ← CLI and YAML reference
│   ├── agents/                ← one agent file per harness + shared instructions
│   │   └── examples/          ← pinned models, per-role models, reasoning effort, side-by-side agents
│   ├── labs/                  ← install, CLI tour, first agent, agent per issue, polly & debby, web UI tour (+ solutions/)
│   └── scripts/               ← check-agent.sh (validate agents), copy-bundled-agent.sh (customize polly/debby), seed-web-tour.sh (Lab 6), omni-python.sh
├── guardrails/                ← Module 3: policies as code (spend cap, dispatch cap, push gate)
│   ├── README.md              ← levels, decisions, the three policies, current limits
│   ├── agents/                ← homegrown-guarded: the Lab 3 agent
│   ├── labs/                  ← Lab 3: guardrails, live
│   └── scripts/               ← make-polly-capped.sh (the fan-out demo)
├── review/                    ← Module 4: review, merge, and next steps
│   ├── README.md              ← review loop, parallel-safety checklist, adoption path, questions for leads
│   ├── agents/                ← branch-reviewer: tool-less cross-review of a local branch
│   ├── labs/                  ← Lab 4: review and merge
│   └── scripts/               ← seed-agent-branches.sh, review-branch.sh
├── docs/                      ← verification log: what was tested, and how (+ images/ for README logos)
└── repo-agents/               ← agents that maintain THIS repo
    ├── README.md              ← how the three agents work, and how to use them
    ├── pr-reviewer/           ← reviews PRs against the workshop's conventions (different model + prompt)
    ├── security-scanner/      ← scans every commit for new vulnerabilities; blocks risky pushes
    ├── issue-resolution/      ← answers both agents' comments with fixes and replies; never resolves a thread
    ├── hooks/                 ← post-commit and pre-push (installed into .git/ by install-hooks.sh)
    └── scripts/               ← review-pr.sh, post-review.py, resolve-comments.sh, review-threads.py, scan-commit.sh, install-hooks.sh, security-status.sh, check-links.py
```

[`repo-agents/`](repo-agents/README.md) applies the workshop's idea to this repo. Contributors: run `repo-agents/scripts/install-hooks.sh` once to scan every commit, `repo-agents/scripts/review-pr.sh <n>` to review a PR, then `repo-agents/scripts/resolve-comments.sh <n>` to address its comments.

**What was tested, and how:** the [verification log](docs/verification-log.md) backs every claim about Omnigent's policies in Modules 3 and 4.

## Before the workshop

You need macOS, Linux, or WSL, plus:

| Tool | Check |
| --- | --- |
| Git 2.38+ | `git --version` |
| Python 3 with `pytest` | `python3 -m pytest --version` |
| `uv` | `uv --version` |
| `tmux` | `tmux -V` |
| A coding agent you use, signed in (Claude Code, Codex, OpenCode, Pi, …) | `claude --version`, `codex --version`, … |

The demos use Claude Code. Any harness Omnigent supports works: see [Bring your own harness](omnigent/bring-your-own-harness.md). The `gh` CLI is only needed for the take-home PR review.

**1. Install Omnigent** (0.24+) and connect a model provider:

```bash
uv tool install --python 3.12 omnigent
omnigent setup
```

Other install options: [Module 2, Lab 1](omnigent/labs/01-install-and-setup.md) or the [Omnigent docs](https://omnigent.ai/docs).

**2. Clone this repo:**

```bash
git clone https://github.com/jon-bown/omnigent-odsc-ai-work-summit.git
cd omnigent-odsc-ai-work-summit
```

**3. Check that everything works:**

```bash
./worktrees/scripts/setup-sandbox.sh
./omnigent/scripts/check-agent.sh
omnigent run omnigent/agents/hello.yaml -p "Reply with exactly: hello from omnigent" < /dev/null
```

You're ready when:
- the sandbox script prints a worktree list;
- every agent shows `✓`;
- the last command prints `hello from omnigent`.

Not using Claude? Replace the last command with `omnigent run --harness <yours> -p "Reply with exactly: hello from omnigent" < /dev/null` (for example `codex`, `pi`, or `opencode`).

> `omni` is the same CLI as `omnigent`, so `omni run …` works anywhere this workshop says `omnigent run …`.

## Start here

1. 👉 **[Module 1: Git worktrees for parallel coding agents](worktrees/README.md)**
2. **[Module 2: Omnigent, the CLI, and agents as code](omnigent/README.md)**
3. **[Module 3: Putting them together, with guardrails](guardrails/README.md)**
4. **[Module 4: Review and next steps](review/README.md)**

The **live path** is one lab per module. The slides number the labs 1–4; the folders number them within each module, so use this table to find the file:

| Slide | File | In the workshop | Time |
| --- | --- | --- | --- |
| Lab 1 | [`worktrees/labs/01-first-worktree.md`](worktrees/labs/01-first-worktree.md) | all of it | ~5 min |
| Lab 2 | [`omnigent/labs/03-first-agent.md`](omnigent/labs/03-first-agent.md) | steps 1–6 | ~7 min |
| Lab 3 | [`guardrails/labs/01-guardrails-live.md`](guardrails/labs/01-guardrails-live.md) | all of it | ~8 min |
| Lab 4 | [`review/labs/01-review-and-merge.md`](review/labs/01-review-and-merge.md) | all of it | ~5 min |

Everything else is for afterwards.

---

*Presented at ODSC AI for Work Summit, New York, 2026.*
