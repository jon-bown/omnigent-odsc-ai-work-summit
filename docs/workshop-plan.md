# Workshop plan: ODSC AI for Work Summit

*Your outline, aligned with this repo. For each slide: what's on it, what's live, and which file backs it. Run-of-show details and fallbacks are in the [facilitator guide](facilitator-guide.md); what's proven is in the [verification log](verification-log.md).*

**Lab numbers:** your outline numbers the labs by slide (Lab 1–4). The repo numbers them within each module, so outline **Lab 2** is Module 2's `03-first-agent.md` (steps 1–6), outline **Lab 3** is Module 3's only lab, and outline **Lab 4** is Module 4's only lab. Below, "Lab N" means the outline's number.

**Harness:** you demo on Claude: Claude Code (`claude-native`) and the Claude Agent SDK (`claude-sdk`), with Codex where installed. Present it as *your* choice. Every slide and lab works with the attendee's own harness ([Bring your own harness](../omnigent/bring-your-own-harness.md)).

**Format:** about 51 minutes, four modules, four labs. Attendees install Omnigent **before** the session (Module 2, Lab 1 is pre-work).

**The rule for the live path:** in the room, attendees run only the labs marked **Live**. Everything else in the repo is take-home: deeper labs, references, and the repo agents.

## At a glance

| Module | Time | Live lab | Demo (you) | Repo |
| --- | --- | --- | --- | --- |
| 1. Getting comfortable with Git worktrees | 8 min | M1 Lab 1 | — | [`worktrees/`](../worktrees/README.md) |
| 2. Getting started with Omnigent | 13 min | M2 Lab 3, steps 1–6 | — | [`omnigent/`](../omnigent/README.md) |
| 3. Putting them together, with guardrails | 20 min | M3 Lab 3 | polly fan-out with a dispatch cap; a shared session | [`guardrails/`](../guardrails/README.md) |
| 4. Review and next steps | 10 min | M4 Lab 4 | optional: a PR review posted to GitHub | [`review/`](../review/README.md) |

## Module 1: Getting comfortable with Git worktrees (8 min)

| Slide | Content | Source in the repo |
| --- | --- | --- |
| Section divider | owl layout | — |
| Branch vs. clone vs. worktree | a simple diagram | the "Pick the right tool" table in [`worktrees/guide.md`](../worktrees/guide.md#pick-the-right-tool); the shared vs. separate table in [`worktrees/README.md` §2](../worktrees/README.md#2-the-fix-worktrees) |
| "Old feature, new job" | Git 2.5 (2015); parallel agents made worktrees useful again | [top README](../README.md#why-this-workshop-exists) |
| Everyday commands | `add`, `list`, `remove` | [`worktrees/cheatsheet.md`](../worktrees/cheatsheet.md) |
| **Lab 1 (live, ~5 min)** | create two worktrees, move between them, remove one | [`worktrees/labs/01-first-worktree.md`](../worktrees/labs/01-first-worktree.md), now matching your outline: two worktrees, `cd` between them, remove one |
| Checkpoint | what `git worktree list` should show | the "✅ Checkpoint" block in Lab 1, step 2 (three lines) |

**Take-home:** Module 1 Labs 2–4, the [field guide](../worktrees/guide.md).

## Module 2: Getting started with Omnigent (13 min)

| Slide | Content | Source in the repo |
| --- | --- | --- |
| Section divider | — | — |
| What a meta-harness is | your `01-omnigent-architecture.png` | [`omnigent/README.md` §1–3](../omnigent/README.md#1-what-a-meta-harness-is) |
| Agents and harnesses as config | a short snippet; the harness is one line, so "bring your own" | [`omnigent/agents/hello.yaml`](../omnigent/agents/hello.yaml) or the explainer from Lab 3; [Bring your own harness](../omnigent/bring-your-own-harness.md) |
| Sessions and the sandbox | sessions belong to the server; the sandbox | sessions: [Module 2's CLI tour](../omnigent/labs/02-cli-tour.md). Sandbox: [§5](../omnigent/README.md#5-why-sandbox-none). **Present it as "supported, but not with worktrees today"**: sandboxed agents can't commit from a worktree, and sandboxed `claude-sdk` failed to start on macOS. |
| **Lab 2 (live, ~7 min)** | run a task, then switch harness with a one-line change | [`omnigent/labs/03-first-agent.md`](../omnigent/labs/03-first-agent.md), **steps 1–6 only**: write the explainer, validate, run on `claude-sdk`, change one line to `claude-native`, run again |
| Checkpoint | the same task on two harnesses | both sessions show in the web UI under one agent name, with different harnesses |

**Pre-work:** [Module 2, Lab 1](../omnigent/labs/01-install-and-setup.md) (install, `omnigent setup`, smoke test). Include it in the attendee email.
**Take-home:** Module 2's other labs (`02-cli-tour`, `04-agent-per-issue`, `05-multi-agent`) and steps 7–10 of `03-first-agent`; [agent parameters](../omnigent/agent-parameters.md); [command guide](../omnigent/command-guide.md).

## Module 3: Putting them together, with guardrails (20 min)

| Slide | Content | Source in the repo |
| --- | --- | --- |
| Section divider | — | — |
| Sessions pointed at worktrees | one control layer above N worktrees | the diagram in [`guardrails/README.md` §1](../guardrails/README.md#1-one-control-layer-above-n-worktrees) |
| Fan-out in action | your `02-composition-debby-parallel-agents.png` | **Caption it carefully:** debby fans out *answers* to two models; polly fans out *coding work into worktrees*. Then **demo polly** (below). |
| Policies as code | spend caps, concurrency, approval before push; your `03-control-add-policy-dialog.png` | [§2–4](../guardrails/README.md#2-what-a-policy-is): allow / ask / deny, phases, the three levels. The dialog screenshot is the **session** level. The lab uses the **agent** level (YAML). |
| Shared sessions | your `04-collaboration-shared-session.png` | demo only: share the lab session with a second browser. **Rehearse it.** |
| **Lab 3 (live, ~8 min)** | agents in their own worktrees, policies kicking in | [`guardrails/labs/01-guardrails-live.md`](../guardrails/labs/01-guardrails-live.md): one guarded agent on Issue 3 trips the spend warning, then the push gate; approve one, refuse one |
| What to watch for | each policy kicking in live | spend warning (lab), push gate (lab), dispatch cap (your polly demo), force-push denied (lab step 5) |

**How the concurrency limit is shown:** as the dispatch cap in your polly demo, not in the attendee lab. Omnigent 0.24.0 has no setting that limits separate sessions; `spawn_bounds` limits how many workers an orchestrator starts per turn. Say it that way.

**Take-home:** [§6, current limits](../guardrails/README.md#6-current-limits-read-before-you-promise-anything), [§7, other policies](../guardrails/README.md#7-other-policies-worth-knowing).

## Module 4: Review and next steps (10 min)

| Slide | Content | Source in the repo |
| --- | --- | --- |
| Section divider | — | — |
| The review loop | one branch per agent, cross-review, a human merges, worktree cleanup | [`review/README.md` §1](../review/README.md#1-the-review-loop) |
| **Lab 4 (live, ~5 min)** | review and merge, then clean up | [`review/labs/01-review-and-merge.md`](../review/labs/01-review-and-merge.md): seed three branches, `review-branch.sh --all`, merge (one real conflict), `wt-clean.sh --yes` |
| Parallel-safety checklist | — | [§4](../review/README.md#4-is-this-work-safe-to-run-in-parallel) |
| Adoption path | laptop → shared team setup | [§5](../review/README.md#5-adoption-path-one-laptop-to-a-team) |
| Questions for product and security leads | — | [§6](../review/README.md#6-questions-for-product-and-security-leads) |

**Pull requests:** local review and merge by default (decided). The GitHub version is your optional demo: `repo-agents/scripts/review-pr.sh <n> --post` on a real PR.

## Decisions

| # | Decision | Status |
| --- | --- | --- |
| 1 | Live path = M1 Lab 1, M2 Lab 3 steps 1–6, M3 Lab 3, M4 Lab 4; everything else take-home | ✅ agreed |
| 2 | Module 4 reviews and merges locally; GitHub PRs are your optional demo | ✅ agreed |
| 3 | Add your four PNGs to the repo (`docs/images/`) and reference them from the READMEs | **open**: send the files and I'll wire them in |
| 4 | A machine with Codex for cross-vendor review | **open**: until then, cross-vendor review is shown with a second Claude model, and the Codex switch is documented but untested |

## Budget for the room

| Lab | Per attendee |
| --- | --- |
| M1 Lab 1 | $0 (git only) |
| M2 Lab 3, steps 1–6 | about $0.05 |
| M3 Lab 3 | an estimated $0.10–0.30 (Sonnet; confirm in rehearsal) |
| M4 Lab 4 | about $0.15–0.45 (three reviews) |
| **Total** | **under $1 per attendee** |

Your demos: polly fan-out about $1–2; the GitHub review about $0.35–0.80.
