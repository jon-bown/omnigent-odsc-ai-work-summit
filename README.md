<div align="center">

<a href="https://github.com/omnigent-ai/omnigent"><img src="docs/images/omnigent-logo.svg" alt="Omnigent logo" height="96" /></a>
&nbsp;&nbsp;&nbsp;&nbsp;
<a href="https://git-scm.com/docs/git-worktree"><img src="docs/images/git-logo.svg" alt="Git logo" height="96" /></a>

# One Harness to Rule Them All

### Governing parallel coding agents with Omnigent and Git worktrees

**Workshop materials for [ODSC AI for Work Summit](https://odsc.com/) — New York, December 2026**

[![ODSC AI for Work Summit](https://img.shields.io/badge/ODSC-AI_for_Work_Summit_2026-0B5FFF)](https://odsc.com/)
[![Omnigent 0.23+](https://img.shields.io/badge/Omnigent-0.23%2B-E60C7F)](https://github.com/omnigent-ai/omnigent)
[![Git 2.38+](https://img.shields.io/badge/Git-2.38%2B-F05032?logo=git&logoColor=white)](https://git-scm.com/docs/git-worktree)
[![Python 3](https://img.shields.io/badge/Python-3-3776AB?logo=python&logoColor=white)](https://www.python.org/)
[![Platform: macOS · Linux · WSL](https://img.shields.io/badge/platform-macOS%20%7C%20Linux%20%7C%20WSL-lightgrey)](#before-the-workshop)
[![Harness: bring your own](https://img.shields.io/badge/harness-bring_your_own-26A079)](omnigent/bring-your-own-harness.md)

[**Start the workshop**](worktrees/README.md) · [Prerequisites](#before-the-workshop) · [Repository layout](#repository-layout) · [Bring your own harness](omnigent/bring-your-own-harness.md)

</div>

This repository holds the hands-on resources, examples, and policy configs for the ODSC **AI for Work Summit** workshop on running several coding agents in parallel, safely, on one codebase.

---

## Why this workshop exists

Most teams that use coding agents now use more than one: Claude Code on one team, Codex on another, maybe a home-grown tool somewhere else. Each agent keeps its own sessions, permissions, and spend tracking, so the same governance work gets repeated or, more often, skipped. Teams end up in silos, and running several agents in one working directory causes more problems than it solves.

The workshop covers two tools that address this:

| Tool | What it solves |
| --- | --- |
| **Git worktrees** | Each agent gets its own branch *and* its own working directory, so parallel runs never collide on the same files. Worktrees have been in Git since 2015 (v2.5). They became much more useful once several agents started working on one codebase at the same time, each acting like a separate chat session off the same branch. |
| **[Omnigent](https://github.com/omnigent-ai/omnigent)** | An open-source (Apache 2.0) meta-harness from Databricks that sits above the individual coding agents and keeps policies, sessions, and review in one place across every harness. |

> **Your coding agent, not ours.** The live demos run on Claude Code and the Claude Agent SDK because that's what the presenter uses. Nothing in the workshop depends on it: each agent names its harness on one line, and the worktrees, sessions, policies, and review around it work the same for Codex, OpenCode, Pi, or the agent your team built. [Bring your own harness](omnigent/bring-your-own-harness.md) shows the swap.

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

You'll leave with a demo repository, policy examples, and a practical sense of how Omnigent fits into your development workflow.

**Who it's for:** AI engineers, platform leads, and architects whose teams already use coding agents. Product leaders and security folks are welcome too. The workshop shows how to move fast while treating security and design as first-class concerns.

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
│   ├── labs/                  ← install, CLI tour, first agent, agent per issue, polly & debby
│   └── scripts/               ← check-agent.sh (validate agents), copy-bundled-agent.sh (customize polly/debby), omni-python.sh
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
├── docs/                      ← for the presenter: plan, facilitator guide, verification log (+ images/ for README logos)
└── repo-agents/               ← agents that maintain THIS repo
    ├── README.md              ← how the three agents work, and how to use them
    ├── pr-reviewer/           ← reviews PRs against the workshop's conventions (different model + prompt)
    ├── security-scanner/      ← scans every commit for new vulnerabilities; blocks risky pushes
    ├── issue-resolution/      ← answers both agents' comments with fixes and replies; never resolves a thread
    ├── hooks/                 ← post-commit and pre-push (installed into .git/ by install-hooks.sh)
    └── scripts/               ← review-pr.sh, post-review.py, resolve-comments.sh, review-threads.py, scan-commit.sh, install-hooks.sh, security-status.sh, check-links.py
```

[`repo-agents/`](repo-agents/README.md) is a worked example of the workshop's idea applied to the workshop itself. Contributors: run `repo-agents/scripts/install-hooks.sh` once to scan every commit, and `repo-agents/scripts/review-pr.sh <n>` to review a PR, then `repo-agents/scripts/resolve-comments.sh <n>` to address its comments.

**Presenting, or reviewing the plan?** See [`docs/`](docs/):
- the [workshop plan](docs/workshop-plan.md): each slide, the live labs, and the repo file behind each
- the [facilitator guide](docs/facilitator-guide.md): run of show, demo scripts, fallbacks, rehearsal checklist
- the [verification log](docs/verification-log.md): what was tested for Modules 3 and 4, and how

## Before the workshop

You'll need:

- **Git 2.38+** (`git --version`). Older versions support worktrees but lack some of the conveniences used here.
- **Python 3** with `pytest` (the practice repo is a tiny Python project)
- **bash** or **zsh** (macOS, Linux, or WSL on Windows)
- **[Omnigent](https://github.com/omnigent-ai/omnigent)** 0.23+ and **`tmux`**: see [Module 2, Lab 1](omnigent/labs/01-install-and-setup.md)
- **A coding agent you already use**, installed and signed in: Claude Code, Codex, OpenCode, Pi, or any other harness Omnigent supports (or just a model provider for a headless harness). The demos use Claude Code, plus Codex where it's installed. That's the presenter's choice, not a requirement: see [Bring your own harness](omnigent/bring-your-own-harness.md).
- *Optional:* a GitHub account and the [`gh` CLI](https://cli.github.com/), only for the take-home PR review (`repo-agents/scripts/review-pr.sh`). No live lab needs them.

Then do the quick self-check:

```bash
git clone https://github.com/jon-bown/omnigent-odsc-ai-work-summit.git
cd omnigent-odsc-ai-work-summit
./worktrees/scripts/setup-sandbox.sh      # builds a throwaway practice repo
./omnigent/scripts/check-agent.sh omnigent/agents/*.yaml omnigent/agents/examples/*.yaml omnigent/agents/examples/*/
omnigent run omnigent/agents/hello.yaml -p "Reply with exactly: hello from omnigent" < /dev/null
# not using Claude? run the same check on yours: uncomment, and replace codex with your harness (pi, opencode, ...):
# omnigent run --harness codex -p "Reply with exactly: hello from omnigent" < /dev/null
```

If the sandbox prints a worktree list, every agent shows `✓`, and the last command prints `hello from omnigent`, you're ready.

> **`omnigent` or `omni`:** the install gives you both names for the same CLI, so `omni run …` works everywhere this workshop says `omnigent run …`. To start Omnigent and open its web UI, type `omni`, `omnigent`, or `omnigent start`. In a terminal all three do the same thing.

## Start here

1. 👉 **[Module 1: Git worktrees for parallel coding agents](worktrees/README.md)**
2. **[Module 2: Omnigent, the CLI, and agents as code](omnigent/README.md)**
3. **[Module 3: Putting them together, with guardrails](guardrails/README.md)**
4. **[Module 4: Review and next steps](review/README.md)**

In the workshop itself you run one lab per module (the **live path**): Module 1 Lab 1, Module 2 Lab 3 steps 1–6, Module 3 Lab 3, and Module 4 Lab 4. Everything else is for afterwards.

---

*Presented at ODSC AI for Work Summit, New York, 2026.*
