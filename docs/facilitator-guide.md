# Facilitator guide

*Lab numbers here follow the slide outline (Lab 1–4), not the repo's per-module file numbers; see the [workshop plan](workshop-plan.md).*

*For whoever presents the ODSC AI for Work Summit workshop. Read with the [workshop plan](workshop-plan.md) (what's on each slide) and the [verification log](verification-log.md) (what's proven).*

Everything below assumes **Omnigent 0.24.0**. If a newer release is out by the day, rehearse on it, because policy behavior is the part most likely to change.

---

## Before the day

### One week before: the attendee email

> **Before you arrive (15 minutes):**
> 1. Clone the workshop repo: `git clone https://github.com/jon-bown/omnigent-odsc-ai-work-summit.git`
> 2. Install Omnigent and set up a model provider: follow [Module 2, Lab 1](../omnigent/labs/01-install-and-setup.md) (needs `uv`, Python 3.12+, `tmux` for native harnesses, and **a coding agent you already use**, signed in. I'll demo with Claude Code, and any harness Omnigent supports works: see `omnigent/bring-your-own-harness.md`).
> 3. Self-check, from the repo root:
>    ```bash
>    ./worktrees/scripts/setup-sandbox.sh
>    ./omnigent/scripts/check-agent.sh omnigent/agents/*.yaml
>    omnigent run omnigent/agents/hello.yaml -p "Reply with exactly: hello from omnigent" < /dev/null
>    ```
>    You're ready when the last line prints `hello from omnigent`.
> 4. Optional: run `omnigent run omnigent/agents/hello.yaml` once interactively, so the first-run theme picker is out of the way.
>
> Expect to spend under $1 in model usage during the workshop.

### The day before: rehearse on the presenting machine

Run every live lab and every demo end to end, on the machine and network you'll present from. Work through the [rehearsal checklist](#rehearsal-checklist) at the bottom of this page: those are the things only a person can verify (they need an approval clicked, or a browser).

### 30 minutes before

```bash
cd ~/path/to/omnigent-odsc-ai-work-summit
git pull
export PATH="$PWD/worktrees/scripts:$PWD/omnigent/scripts:$PWD/guardrails/scripts:$PWD/review/scripts:$PATH"
omnigent --version                     # the version you rehearsed on
omnigent start                         # server + host up, web UI opens
omnigent server status && omnigent host status
omnigent config list                   # a ✓ default for Claude
guardrails/scripts/make-polly-capped.sh            # ~/odsc-agents/polly-capped, for the Module 3 demo
```

Screen setup: **terminal on the left, web UI on the right** (http://127.0.0.1:6767). Bump the terminal font. Close other Omnigent sessions in the web UI, so the session list on screen only shows the workshop.

---

## Module 1: Worktrees (8 min)

**Say:** a checkout has one working directory, one index, one HEAD. Two agents in it share all three. A worktree is a second working directory on the same repository: separate files, shared history.

**Lab 1, live (~5 min):** [`worktrees/labs/01-first-worktree.md`](../worktrees/labs/01-first-worktree.md). Walk it with the room. At the **checkpoint**, ask everyone to show their `git worktree list` output: three lines, one per worktree, all on the same commit.

**If someone's behind:** `setup-sandbox.sh --force` resets them in a second.

## Module 2: Omnigent (13 min)

**Say:** a meta-harness doesn't replace Claude Code or Codex. It launches them and keeps sessions, policy, and cost in one place. An agent is a YAML file.

**Also say, early:** "I'm demoing on Claude Code and the Claude Agent SDK, because that's what I use. Use whatever your team uses. The harness is one line in each agent file, and everything else here works around it." Point at [`omnigent/bring-your-own-harness.md`](../omnigent/bring-your-own-harness.md). Attendees on other harnesses should run `check-agent.sh` on their copies before Lab 2.

**On the sandbox slide, say exactly this:** "Omnigent can sandbox an agent. With worktrees it's not usable yet: a worktree's git data lives in the main checkout, outside the sandbox, so a sandboxed agent can't commit. The workshop agents run unsandboxed, and Module 3's policies do the guarding."

**Lab 2, live (~7 min; the repo's Module 2 `03-first-agent.md`):** [`omnigent/labs/03-first-agent.md`](../omnigent/labs/03-first-agent.md), **steps 1–6**. The moment to point at: step 6, where one line changes `claude-sdk` to `claude-native`, and both sessions appear in the web UI under the same agent name.

**If Omnigent won't start for someone:** `omnigent stop && omnigent start`. If a session mentions HTTP 401 or stale hosts, the same fix applies. Pair them with a neighbor rather than debugging live.

## Module 3: Guardrails (20 min)

### Concepts (~5 min)

Three levels (session, agent, server); three decisions (allow, ask, deny); the three policies. Use your add-policy dialog screenshot for the **session** level, and say the lab uses the **agent** level because that's the one that goes through code review.

### Module 3 demo: fan-out with a cap

**What it shows:** one orchestrator, three issues, three worktrees, at most two workers per wave.

```bash
setup-sandbox.sh --force
cd ~/odsc-worktrees-sandbox/shop-api
omnigent run ~/odsc-agents/polly-capped
```

Paste:

> Fix all three issues in issues/ in parallel: one git worktree and one implementer per issue. Commit on each branch. Do not push and do not open pull requests.

**Point at, in this order:**
1. **The web UI's Subagents panel:** two Claude Code workers start, each in `.worktrees/<issue>`.
2. **polly's tool calls:** the third `sys_session_send` returns `Denied by policy: Exceeded 2 worker dispatches this turn; fan out in waves (collect the running batch before dispatching more).` That's the concurrency policy.
3. **Later:** when the first two report back, polly starts the third, in the next wave. (⬜ Not yet observed. Rehearse it.)

**Say about it:** "That's how you limit how many agents run at once in Omnigent 0.24.0: put them under one orchestrator and cap its waves. There's no setting that caps separate sessions yet."

**Cost and time:** about $1–2, a few minutes. Let it run while you introduce the lab; come back to it for step 3.

**Why this demo has no spend warning or push gate:** in testing, an ask never let polly's Claude Code workers carry on: on 0.23.0 they stopped, and on 0.24.0 one ended as cancelled even after the ask was approved. Lab 3 shows both on a single agent, where they work.

### Lab 3, live (~8 min)

[`guardrails/labs/01-guardrails-live.md`](../guardrails/labs/01-guardrails-live.md). Do it on screen alongside the room.

| Step | What the room sees | Your line |
| --- | --- | --- |
| 3. Fix the issue | the agent edits, tests, commits | "No push yet. Watch the cost in the web UI." |
| 4. "Push your branch now." | **approval 1:** the spend warning | "Spend is checked when a message arrives. This is what a team budget looks like." |
| 4, continued | **approval 2:** the push gate, with `origin` still empty | "Nothing has left the laptop. Now I approve." |
| 5. Force-push | denied, no question asked | "Some things are never okay. That's deny, not ask." |
| 5. Refuse a push | `› refused`; `origin` unchanged | "You answer for the team, not the agent." |

**Answering approvals:** in the terminal, type `y` or `n` **and press Enter**. A key alone does nothing. Or click the card in the web UI.

**Shared session demo (~1 min, if rehearsed):** open the Lab 3 session from a second browser window, to show a reviewer following along. If it isn't working on the day, show your `04-collaboration-shared-session.png` and move on.

## Module 4: Review and next steps (10 min)

**Lab 4, live (~5 min):** [`review/labs/01-review-and-merge.md`](../review/labs/01-review-and-merge.md). Point at:
1. `review-branch.sh --all`: three verdicts, citing each acceptance criterion
2. the conflict: only `tests/test_cart.py`, while `cart.py` merged by itself. "Worktrees prevent collisions while agents work, not conflicts at merge time."
3. `wt-clean.sh --yes`: only merged, clean worktrees go

**Optional GitHub demo:** on a real PR in a repo you control, `repo-agents/scripts/review-pr.sh <n> --post`, then show the inline comments on the PR. Run it beforehand and show the result; a live review takes 2½–5 minutes.

**Close (~4 min):** the parallel-safety checklist, the adoption path, the questions for product and security leads ([`review/README.md` §4–6](../review/README.md#4-is-this-work-safe-to-run-in-parallel)).

---

## If something breaks

| Problem | Fix in the room |
| --- | --- |
| An attendee's Omnigent won't start | `omnigent stop && omnigent start`; otherwise pair them with a neighbor |
| No model credentials | `omnigent setup`; otherwise they follow along on your screen |
| An approval never appears | Is the session **interactive**? Approvals don't work in `-p` runs. Is the web UI open on the right session? |
| A push went through without asking | Check they're running `guardrails/agents/homegrown-guarded`, not Module 2's `homegrown.yaml` (which has no policies) |
| The spend warning didn't fire | The fix cost under $0.05 (for example on a cheaper model). Send another message; or lower `ask_thresholds_usd` in a copy of the agent |
| polly's workers stop (`PreToolUse:Bash hook error`), or end as cancelled | an **ask** policy reached native workers. Use `polly-capped`, which has none |
| Someone's Module 3 agents didn't finish | Module 4 starts from `seed-agent-branches.sh`, so they're not blocked |
| The provider is rate-limited or down | Present from your screen. Every lab has its expected output in the doc |

## Reset between rehearsals

```bash
omnigent stop && omnigent start
setup-sandbox.sh --force                          # or --force --with-origin
rm -rf ~/odsc-agents/explainer* ~/odsc-agents/polly-capped && guardrails/scripts/make-polly-capped.sh
```

---

## Rehearsal checklist

These weren't verified while building the materials, either because they need a person to click an approval or because they need a browser. Run each once, on the presenting machine, and tick it off.

**Module 3**
- [ ] **Spend warning, approve and continue:** in Lab 3 step 4, approve the warning. Does the agent carry on and reach the push?
- [ ] **Web UI approval cards:** do the spend and push approvals appear as cards in the web UI, and does clicking approve or refuse work?
- [ ] **Unanswered approval:** in testing, one was still waiting after 13 minutes despite `ask_timeout: 600` (0.23.0), and after 4 minutes despite `ask_timeout: 60` (0.24.0). Check it on your release; if it still waits, tell the room to answer every approval.
- [ ] **Force-push, live:** Lab 3 step 5. Denied without asking?
- [ ] **polly second wave:** in the fan-out demo, does polly start the third issue after the first two report back?
- [ ] **polly with an ask policy on workers:** optional. Confirms the "native workers don't carry on" limit is still true on your release. If it's fixed, the demo can show the push gate on workers too.
- [ ] **Add-policy dialog:** add a policy to a session in the web UI. Does it apply to that session's next action?
- [ ] **Shared session:** how do you share a session on the local server, and what does a second viewer see? Can they approve?

**Module 4**
- [ ] **GitHub demo:** `review-pr.sh --post` on the PR you'll show.

**If you have Codex**
- [ ] Module 2 Lab 4 with `codex.yaml`; the branch reviewer switched to Codex for a cross-vendor review.
