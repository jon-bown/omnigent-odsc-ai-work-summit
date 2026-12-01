# Module 4: Review and next steps

*Part of the ODSC AI for Work Summit workshop materials. [Back to the main README](../README.md).*

Every issue now has its own branch: in the lab, three seeded branches; on a team, one per agent. Nothing has reached `main` yet, and that's the point: **agents propose, people merge.** This module closes the loop and then zooms out to how a team adopts it.

By the end you'll be able to:

- run the review loop: one branch per agent, a cross-review (on a different model from the author's), a human merge, then worktree cleanup
- resolve the conflict two agents created without seeing each other
- decide which work is safe to hand to parallel agents
- plan a path from one laptop to a team setup, and know what product and security leads should ask

**Time:** about 10 minutes: 5 of lab, 5 of discussion.

---

## 1. The review loop

```
  agent/issue-1 ──┐                                                     ┌─▶ wt-clean.sh
  agent/issue-2 ──┼─▶ cross-review ─▶ human reads the review ─▶ merge ──┤   (worktree + branch gone)
  agent/issue-3 ──┘   (different model,     and the diff                └─▶ next issue
                       no tools)
```

1. **One branch per agent.** Each agent worked in its own worktree on its own `agent/*` branch, so every change arrives as a separate, reviewable unit.
2. **Cross-review.** A *different* model reviews each branch against its issue's acceptance criteria. If the same model reviews its own work, it tends to agree with itself. You choose the model per run (`review-branch.sh --model …`), because the reviewer's default, Sonnet, is also Module 3's implementer. The reviewer has no tools, so the code it reads can't get it to run anything. The wrapper does run each branch's **tests** on your machine, so only review branches whose code you'd run anyway.
3. **A human merges.** The review is advice. You read it and the diff, and you decide. Policies made sure nothing reached the remote without approval; this step makes sure nothing reaches `main` without a person.
4. **Clean up.** Once a branch is merged, its worktree and branch go: `wt-clean.sh --yes`.

The tools:

| Step | Local sandbox (the lab) | Real GitHub repo |
| --- | --- | --- |
| Review | [`scripts/review-branch.sh`](scripts/review-branch.sh) runs [`agents/branch-reviewer/`](agents/branch-reviewer/) on a local branch | [`repo-agents/scripts/review-pr.sh`](../repo-agents/README.md) reviews a PR, and posts inline comments with `--post` |
| Merge | `git merge` | merge the PR in GitHub |
| Clean up | `wt-clean.sh --yes` | `wt-clean.sh --yes` after `git pull` |

## 2. What the branch reviewer catches

We tested it on a correct branch and on one with planted flaws:

| Branch | Verdict | What it said |
| --- | --- | --- |
| Issue 1, correct fix | ✅ Ready to merge (31s) | quoted both acceptance criteria with the lines and tests that meet them; two optional suggestions |
| Issue 2, sloppy fix | ⛔ Not ready (23s) | unknown codes don't raise `KeyError`; two of the three required tests are missing; an unrelated file was changed; the commit message's "fully tested" isn't true |

The script exits 1 on ⛔, so it can be one check in front of a merge in a script or CI job. Don't make it the only gate: the diff and files it reviews are the branch's own content, so a crafted branch can try to steer the verdict. Treat ✅ as advice, and keep a human approval or required tests alongside it.

## 3. The conflict two agents made

Issues 1 and 2 both change `shop/cart.py` and `tests/test_cart.py`, and the agents never saw each other's work. When you merge both:

- **`shop/cart.py` merges by itself.** The changes are in different parts of the file (`add()` for Issue 1; `__init__` and `total()` for Issue 2), and git combines them.
- **`tests/test_cart.py` conflicts.** Both branches added tests at the end of the file, at the same spot. The right resolution is to keep both.

That's the general lesson: **worktrees prevent collisions while agents work, not conflicts at merge time.** The parallel-safety checklist below is how you keep those conflicts small.

## 4. Is this work safe to run in parallel?

Before you give tasks to parallel agents, check each pair of tasks:

| Question | Safe to parallelize | Run in sequence, or split differently |
| --- | --- | --- |
| Do they change the **same files**? | different files, or different functions in the same file | the same function, the same config block, the same migration |
| Do they share **state** at runtime? | each has its own test data | one database, one fixed port, one cache, one cloud resource |
| Are the **tests independent**? | each task's tests pass on its own branch | tests that only pass with both changes in |
| Does one **depend** on the other? | no | B needs A's new function or schema |
| Is the **interface** settled? | yes, both code against what's on `main` | both are inventing it at the same time |
| Can each be **reviewed alone**? | yes, a small diff with its own acceptance criteria | only makes sense together |
| What's the **blast radius** if one goes wrong? | local code, behind review | infrastructure, data, permissions, anything public |

Two or more answers in the right-hand column: run the tasks in sequence, or have one agent do both.

## 5. Adoption path: one laptop to a team

| Stage | What you run | What you get | Guardrails to add |
| --- | --- | --- | --- |
| **1. One developer** | worktrees + `omnigent` on a laptop, like this workshop | parallel agents without collisions; one place for sessions and spend | agent-level policies in YAML: a spend cap, the push gate |
| **2. A team's agents as code** | agent files and policies in a repo, changed by PR | the same agents, models, and rules for everyone; changes are reviewed | per-agent policies reviewed like code; `check-agent.sh` in CI |
| **3. A shared server** | one Omnigent server (`omnigent server`, or managed on Databricks); teammates `omnigent login` | shared sessions to follow along and co-drive; one usage view for the team | server-level policies for everyone; per-user daily spend caps |
| **4. Checks in CI** | review and security agents on every PR (like this repo's [`repo-agents/`](../repo-agents/README.md)) | every change reviewed before merge, whoever or whatever wrote it | **deny** rules only (nobody is there to approve), and required status checks |
| **5. Sandboxed and remote** | agents in cloud sandboxes (`omnigent sandbox create`) | no agent touches a laptop or production credentials | sandbox network rules; scoped, short-lived credentials |

Move a stage at a time, and only once the guardrails for the current stage are in place. Stages 3–5 weren't exercised for this workshop.

## 6. Questions for product and security leads

**For product leads**
- Which kinds of work do we hand to agents now, and which stay human? (Use the checklist above.)
- Who reviews and merges agent PRs, and how do we keep that from becoming a bottleneck?
- How will we measure whether this helps: cycle time, review time, escaped defects, spend per merged change?
- What's our monthly budget for agent spend, and who gets the warning when a session or a person goes over?
- If we standardize on one meta-harness, can teams still pick their own coding agent?

**For security leads**
- Where are the policies defined, who can change them, and is every change reviewed?
- What can an agent never do, at any level (force-push, touching production, reading secrets)? Is that a **deny**, not an **ask**?
- Which credentials does an agent run with? Can we scope them per agent and per repository?
- Is every agent action recorded: who started the session, which model, what it ran, what it cost? Can we export it (`omnigent session export`)?
- Does any agent read untrusted input (PR content, issues, web pages) while holding a shell? If so, what stops a prompt injection from becoming a command?
- What runs in CI with nobody there to approve, and what does it fail closed on?

---

**Lab:** [Lab 4: Review and merge](labs/01-review-and-merge.md)
