# One Harness to Rule Them All: Governing Parallel Coding Agents with Omnigent and Git Worktrees

> **Workshop materials for [ODSC AI for Work Summit](https://odsc.com/) — New York, December 2026**

This repository holds the hands-on resources, examples, and policy configs for the ODSC **AI for Work Summit** workshop on running several coding agents in parallel, safely, on one codebase.

---

## Why this workshop exists

Most teams that use coding agents now use more than one: Claude Code on one team, Codex on another, maybe a home-grown tool somewhere else. Each agent keeps its own sessions, permissions, and spend tracking, so the same governance work gets repeated or, more often, skipped. Teams end up in silos, and running several agents in one working directory causes more problems than it solves.

The workshop covers two tools that address this:

| Tool | What it solves |
| --- | --- |
| **Git worktrees** | Each agent gets its own branch *and* its own working directory, so parallel runs never collide on the same files. Worktrees have been in Git since 2015 (v2.5). They became much more useful once several agents started working on one codebase at the same time, each acting like a separate chat session off the same branch. |
| **Omnigent** | An open-source meta-harness from Databricks that sits above the individual coding agents and keeps policies, sessions, and review in one place across every harness. |

## What you'll do

1. Start from a shared repository.
2. Create a **worktree per issue**.
3. Run each issue through **Omnigent** with a different harness, configured as code.
4. Launch all three in parallel under policies that:
   - **limit spend**
   - **cap how many agents run at once**
   - **require human approval before any push**
5. Trigger each policy live.
6. Review and merge the resulting pull requests.

You'll leave with a demo repository, policy examples, and a practical sense of how Omnigent fits into your development workflow.

**Who it's for:** AI engineers, platform leads, and architects whose teams already use coding agents. Product leaders and security folks are welcome too. The workshop shows how to move fast while treating security and design as first-class concerns.

---

## Repository layout

```
.
├── README.md                  ← you are here
└── worktrees/                 ← Module 1: Git worktrees for parallel agents
    ├── README.md              ← the tutorial (start here)
    ├── cheatsheet.md          ← one-page command reference
    ├── labs/                  ← step-by-step exercises
    └── scripts/               ← helper scripts used in the labs
```

Coming next:

- `omnigent/`: harness configs-as-code and policy examples (spend limits, concurrency caps, push approval)
- `demo-app/`: the shared repository and the three workshop issues

## Before the workshop

You'll need:

- **Git 2.38+** (`git --version`). Older versions support worktrees but lack some of the conveniences used here.
- **Python 3** with `pytest` (the practice repo is a tiny Python project)
- **bash** or **zsh** (macOS, Linux, or WSL on Windows)
- At least one coding agent CLI installed and authenticated (for example Claude Code or Codex)
- A GitHub account and the [`gh` CLI](https://cli.github.com/) for the PR review step

Then do the quick self-check:

```bash
git clone <this-repo-url> omnigent-odsc-ai-work-summit
cd omnigent-odsc-ai-work-summit
./worktrees/scripts/setup-sandbox.sh      # builds a throwaway practice repo
```

If that prints a worktree list at the end, you're ready.

## Start here

👉 **[Module 1: Git worktrees for parallel coding agents](worktrees/README.md)**

---

*Presented at ODSC AI for Work Summit, New York, 2026.*
