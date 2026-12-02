# Module 3: Putting them together, with guardrails

*Part of the ODSC AI for Work Summit workshop materials. [Back to the main README](../README.md).*

Module 1 gave every agent its own worktree. Module 2 put every agent under Omnigent: one place for sessions, history, and cost. This module adds **policies as code**: the rules every agent runs under, whichever harness it uses.

By the end you'll be able to:

- explain where a policy can be set (one session, one agent, a whole server) and what it can decide (allow, ask, deny)
- cap spend, cap how many workers an orchestrator starts at once, and require approval before any push
- trigger each of those live, and answer the approvals from the terminal or the web UI
- know the current limits, so you don't promise your team a control that isn't there yet

**Time:** about 20 minutes: 10 of concepts and demo, 8 of lab.

> **The behaviors described as "what we saw" were run against Omnigent 0.24.0** (most were first run on 0.23.0 and re-run on 0.24.0; see the [verification log](../docs/verification-log.md)). Everything else, including the session and server levels, the other phases, and §7, comes from Omnigent's source and documentation, and is marked as not exercised. Omnigent is in alpha and policies are changing fast; re-check on the release you teach with.

---

## 1. One control layer above N worktrees

```
                        ┌──────────────────── Omnigent ─────────────────────┐
   server policies ───▶ │  everyone, every agent (server config)             │
   agent policies ────▶ │  this agent, wherever it runs (agent YAML)         │
   session policies ──▶ │  this one conversation (web UI: Add policy)        │
                        └───────┬──────────────────┬──────────────────┬─────┘
                                │ ask / deny / allow, before every step │
                         Claude Code             Codex            home-grown
                                │                  │                  │
                  shop-api-worktrees/   shop-api-worktrees/   shop-api-worktrees/
                  agent-issue-1-…       agent-issue-2-…       agent-issue-3-…
```

The worktrees stop agents from colliding on files. The policies stop them from doing things you haven't agreed to, and they do it **in one place**, not separately in each tool's settings.

## 2. What a policy is

A policy is a function Omnigent calls at fixed points in the agent loop, and it returns one of three decisions:

| Decision | What happens |
| --- | --- |
| **allow** | The step goes ahead. |
| **ask** | The step waits for a person to approve it (in the terminal or the web UI). Approve: it runs. Refuse: it's denied. (Unanswered, it's meant to be denied after `ask_timeout`, but see §6.) |
| **deny** | The step is blocked, and the agent is told why. |

The points it can run at (its **phases**):

| Phase | When | Example |
| --- | --- | --- |
| `request` | a new message arrives, before the model runs | a spend cap checks the cost so far |
| `tool_call` | before each tool runs | the push gate checks the shell command |
| `tool_result` | after a tool runs, before the model sees the result | redact secrets from output (not exercised) |
| `response` | before the reply is shown | block a reply that leaks data (not exercised) |
| `llm_request` / `llm_response` | around each model call | route trivial work to a cheaper model (not exercised) |

## 3. Three places to set one

| Level | Who sets it | How | Applies to |
| --- | --- | --- | --- |
| **Session** | you, mid-conversation | web UI: the session's info panel, **Add policy**; or ask the agent ("add a policy that asks me before shell commands") | this one conversation |
| **Agent** | the agent's author | `guardrails: policies:` in the agent's YAML, reviewed in a PR | every session of that agent, on any machine |
| **Server** | a platform admin | `policies:` in the server config file (`omnigent server -c config.yaml`) | every agent and every session on that server |

Upstream says the stricter levels win. In this workshop **you set policies at the agent level**, because that's the one that travels with the agent through code review. The session level is your web UI demo, and the server level is the "where this goes next" slide. Neither of those two was exercised live while building this module (see the [rehearsal checklist](../docs/facilitator-guide.md#rehearsal-checklist)).

## 4. The three policies in this module

### Spend cap: `cost_budget`

```yaml
guardrails:
  policies:
    budget:
      type: function
      function:
        path: omnigent.policies.builtins.cost.cost_budget
        arguments:
          ask_thresholds_usd: [0.05]   # ASK once spend passes each of these
          max_cost_usd: 1.00           # DENY once spend reaches this
```

What we saw:
- **The warning is an ASK.** The terminal shows `⚠ approval required · request` and `budget: Session cost $0.59 passed the $0.50 warning threshold (limit $3.00). Continue?` (polly's run in the [verification log](../docs/verification-log.md)), with `y = approve once, a = approve always (this session), n = refuse`.
- **It's checked at the start of each turn, and between tool calls in a long turn.** A short one-turn run on a small model finished below the threshold without being checked. In polly's longer turn it fired between tool calls, 16 seconds in. **For a reliable live demo, trigger it with a second message,** which this module's lab does.
- **It counts the whole session tree.** Put it on an orchestrator like polly and its workers' spend counts too, which is the right behavior for a team budget. Native workers react badly to it, though (§6).
- **Other scopes ship too:** `subagent_cost_budget` (one sub-agent and its children) and `user_daily_cost_budget` (one person, all their sessions, per UTC day). Neither was exercised.

### Concurrency cap: `spawn_bounds`

```yaml
    spawn_bounds:
      type: function
      function:
        path: omnigent.policies.builtins.orchestration.spawn_bounds
        arguments:
          max_dispatches_per_turn: 2
          dispatch_tools: [sys_session_send, sys_session_create]
```

- **What it caps:** how many workers an **orchestrator** starts in one turn. When polly tried to start a third, she got: `Denied by policy: Exceeded 2 worker dispatches this turn; fan out in waves (collect the running batch before dispatching more).`
- **What it doesn't cap:** separate `omnigent run` sessions you start yourself. Nothing in Omnigent 0.24.0 limits those. A sub-agent's `max_sessions` setting is only a hint in the tool description the lead agent reads; nothing enforces it. **So "limit how many agents run at once" means: put the agents under one orchestrator and cap its waves.** That's what the demo shows.

### Push approval: `blast_radius`

```yaml
    blast_radius:
      type: function
      function:
        path: omnigent.policies.builtins.orchestration.blast_radius
        arguments:
          gate_pushes: true
```

What it decides, called directly (Module 2 Lab 5 shows how):

| Command | `gate_pushes: false` (polly's default) | `gate_pushes: true` |
| --- | --- | --- |
| `git push origin <branch>` | ALLOW | **ASK** |
| `gh pr merge 3 --squash` | ALLOW | **ASK** |
| `git push --force origin main` | DENY | DENY |
| `git commit …`, `python3 -m pytest` | ALLOW | ALLOW |

What we saw live, in an interactive session pushing to a local `origin`:
- The push waited for approval, with **nothing pushed**.
- **Approve:** the push went through. **Refuse** (`n`, then Enter): the terminal shows `› refused`, and nothing was pushed.
- **The gate checks the whole command string.** The agent chained `edit && commit && push` into one command, so nothing in it ran until the push was approved. The workshop agent's instructions ask for one command per call, so the commit isn't held up with the push.

## 5. Live demo and lab

| | What | Who |
| --- | --- | --- |
| **Demo: fan-out with a dispatch cap** | polly on all three issues, capped at 2 workers per wave: the third waits for the next wave | you, on screen (see the [facilitator guide](../docs/facilitator-guide.md#module-3-demo-fan-out-with-a-cap)) |
| **[Lab 3: Guardrails, live](labs/01-guardrails-live.md)** | one guarded agent on Issue 3: trip the spend warning, then approve (or refuse) its push | every attendee, ~8 min, an estimated $0.10–0.30 each |
| **Demo: shared session** | open the lab session from a second browser so a "product" or "security" reviewer can follow along | you, on screen (rehearse first) |

## 6. Current limits: read before you promise anything

| Limit | What happens | Do this instead |
| --- | --- | --- |
| **Headless runs can't be approved.** | In `omnigent run … -p "…" < /dev/null`, a gated `git push` was answered within a second, without waiting for `ask_timeout`. The harness then failed the turn, and the run exited without printing a reply. Nothing was pushed. (In 0.23.0 the same ASK resolved as **deny** about 30 seconds in.) | Run guarded agents interactively (the REPL or a native TUI) with the web UI open. In CI, use only **deny** rules, not **ask**. |
| **ASKs on native workers don't let the worker carry on.** | Under polly with a spend warning, the Claude Code workers' `Bash` calls raised approval cards in polly's terminal. After one was approved (`a`), one worker ended as *cancelled*, neither worker changed a file, and polly reported she could no longer run tools. (In 0.23.0 each worker got `PreToolUse:Bash hook error: budget: … Continue?`, then `[Request interrupted by user]`, and stopped.) | Don't put **ask** rules on native workers (or tree-wide on a native fan-out) until you've verified them on your release. Use **deny** rules, or gate at the lead. The push gate on native workers goes through the same hook, and wasn't verified. |
| **Single-file agents: policies load, but enforcement wasn't verified.** | `policies:` in a single `agent.yaml` parses. A single file also gets a **24-hour** default `ask_timeout`. | Use the bundle format (`config.yaml` with `guardrails:`) for anything you rely on, as this module's agent does. |
| **Nothing caps separate sessions.** | Only `spawn_bounds` inside an orchestrator is enforced. | Run parallel agents under one orchestrator. |
| **`ask_timeout` didn't end an interactive wait.** | With `ask_timeout: 600`, an unanswered push approval in an interactive session was still waiting after 13 minutes. On 0.24.0, with `ask_timeout: 60`, one was still waiting after 4 minutes. The action didn't run, which is safe, but the agent sat there. | Answer every approval. Don't rely on the timeout to tidy up. |
| **Dollar amounts round to cents** in the warning text. | A $0.001 threshold reads "$0.00 passed the $0.00 warning threshold". | Use thresholds of at least a few cents. |

Policies are evaluated by Omnigent, not by the harness, so the same YAML applies to Claude Code, Codex, or your own agent. `blast_radius` recognizes many harnesses' shell tools by name (`Bash`, `Shell`, `sys_os_shell`, `shell`, `terminal`, `developer__shell`). But everything in this module was observed on `claude-sdk` and `claude-native` only. See [Bring your own harness §5](../omnigent/bring-your-own-harness.md#5-what-has-been-verified).

## 7. Other policies worth knowing

All ship with Omnigent. None were exercised for this module.

| Policy | Does |
| --- | --- |
| `orchestration.worktree_guard` | confines a worker's file writes to its worktree |
| `working_dir.block_working_dir_changes` | stops an agent `cd`-ing out of its directory or running `git worktree` commands |
| `github.github_policy` | which repos and branches an agent may read or push (for example only `agent/*`), with force-push and tag-push denied |
| `orchestration.read_only_os` | report-only agents: no file writes at all |
| `safety.detect_loop` | catches an agent repeating the same tool call |
| `safety.ask_on_os_tools` | ask before every file or shell action |
| `cost.user_daily_cost_budget` | one person's spend, across all their sessions, per day |

Run `omnigent` in a session and ask it to list the policy registry, or see the [upstream policy guide](https://github.com/omnigent-ai/omnigent/blob/main/docs/POLICIES.md).

---

**Next:** [Module 4: Review and next steps](../review/README.md): one branch per agent, cross-review, a human merges, then cleanup.
