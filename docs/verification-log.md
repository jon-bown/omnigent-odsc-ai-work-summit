# Verification log: Modules 3 and 4

*What was tested before Modules 3 and 4 were written, how, and what we saw. Omnigent 0.23.0, macOS, Claude provider only (no Codex), 2026-11-28. Re-checked on **Omnigent 0.24.0** on 2026-12-01: see [the 0.24.0 re-check](#re-check-on-omnigent-0240-2026-12-01) at the end. The tables below are the original 0.23.0 runs.*

Every claim in [Module 3](../guardrails/README.md) and [Module 4](../review/README.md) traces to a row here. **✅** means we ran it and saw the result. **🟡** means part of it was verified (the table says which part). **❌** means it doesn't work as you'd expect, and the docs say so. **⬜** means not tested.

Total cost of these tests: about **$3.10** across 16 sessions (the spike, polly's stopped run, the guarded-agent run, and the branch reviews).

## Spend cap (`cost_budget`)

| Claim | Status | Evidence |
| --- | --- | --- |
| A spend warning (`ask_thresholds_usd`) raises an approval | ✅ | Bundle agent, 2nd turn: `budget: Session cost $0.00 passed the $0.00 warning threshold (limit $0.00). Continue?` with `phase: request` |
| It's checked when a message arrives | ✅ | The same: it fired at the start of turn 2, using turn 1's cost |
| It's also checked between tool calls in a long turn | ✅ | polly: fired 16s in, `phase: tool_call`, at `$0.59 passed the $0.50 warning threshold (limit $3.00)` |
| A short one-turn run can finish past the threshold without being checked | ✅ | Haiku, 6 tool calls in one turn, $0.0016–0.0027 against a $0.001 threshold: no warning, in both formats |
| On an orchestrator it counts the whole session tree, workers included | ✅ | polly's budget gated her Claude Code workers' `Bash` calls |
| The warning text rounds to cents | ✅ | a $0.001 threshold read "$0.00" |
| The hard cap (`max_cost_usd`) denies, and suggests `/model` | ⬜ | from the policy's docstring; no run reached a hard cap |
| `subagent_cost_budget`, `user_daily_cost_budget` | ⬜ | exist in 0.23.0; not run |

## Concurrency (`spawn_bounds`, `max_sessions`)

| Claim | Status | Evidence |
| --- | --- | --- |
| `spawn_bounds` denies dispatches past N per turn | ✅ | polly with `max_dispatches_per_turn: 2`: the 3rd `sys_session_send` got `Denied by policy: Exceeded 2 worker dispatches this turn; fan out in waves (collect the running batch before dispatching more).` |
| polly then sends the third task in a later wave | ⬜ | the run stopped before a second wave (see "native workers" below) |
| A sub-agent's `max_sessions` limits concurrent sessions | ❌ | parsed and validated, but only used to add `Max concurrent sessions: N` to the tool description the lead reads; no code enforces it |
| Anything caps separate `omnigent run` sessions | ❌ | no such policy or setting found in 0.23.0 |

## Push gate (`blast_radius`)

| Claim | Status | Evidence |
| --- | --- | --- |
| Decisions: push/merge ALLOW→ASK with `gate_pushes: true`; force-push DENY either way; commit and tests ALLOW | ✅ | the policy function called directly (the snippet in Module 2 Lab 5) |
| In an interactive session, a push waits for approval and nothing is pushed | ✅ | claude-sdk bundle agent against a local bare `origin`: ASK, `origin` had only `main` |
| Approving lets the push through | ✅ | approved through `POST /v1/sessions/{id}/events` (the call the web UI's button makes); `origin` then had `c6f2ad4 Spike: push gate` |
| Refusing in the terminal blocks it | ✅ | `n` then Enter: `› refused`; `origin` and the local branch unchanged |
| A key alone doesn't answer; it needs Enter | ✅ | `n` without Enter just typed into the input box |
| The gate checks the whole command string | ✅ | the agent chained `echo … && git commit … && git push …`; nothing in it ran until approved |
| The Lab 3 agent pushes as its own command | ✅ | `homegrown-guarded` ran `git push -u origin agent/issue-3-money` alone, and it was gated |
| An unanswered approval is refused after `ask_timeout` | ❌ | interactive `homegrown-guarded` with `ask_timeout: 600`: the push approval was still pending after 782s (13 min), `origin` unchanged. (Headless runs are different: there the pending action was denied after about 30s.) |
| Force-push is denied in a live session | 🟡 | the decision is verified by calling the function; not tried live |
| The approval card renders in the web UI | ⬜ | we answered through the same API the UI uses, and in the terminal, but didn't look at the browser |

## Limits

| Claim | Status | Evidence |
| --- | --- | --- |
| Approvals don't work in headless `-p` runs | ❌ | a pending spend warning resolved as `[Denied by policy: …]` 31s after the turn started, well before its 90s `ask_timeout`; an approval sent afterwards did nothing, and the CLI exited with `httpx.ReadTimeout` |
| On native Claude Code workers, an ASK stops the worker | ❌ | under polly, both workers got `PreToolUse:Bash hook error: budget: … Continue?` then `[Request interrupted by user]`, and went idle |
| Single-file `policies:` parse | ✅ | `check-agent.sh` and the loader both show them |
| Single-file `policies:` are enforced | ⬜ | no single-file run reached a threshold or a gated command; the modules use bundles instead |
| A single file's default `ask_timeout` is 86400s (24h) | ✅ | the loader reports `ask_timeout= 86400` |
| On the `claude-sdk` harness, `Bash` is disabled; the shell tool is `sys_os_shell` | ✅ | `Error: No such tool available: Bash. Bash is disabled for this session`; Haiku gave up there, so the workshop prompts name the tool |
| The first interactive `omnigent run` asks for a terminal theme | ✅ | "Choose your theme", answered with Enter |

## Policy levels

| Claim | Status | Evidence |
| --- | --- | --- |
| Agent level (`guardrails:` in a bundle) | ✅ | everything above |
| Session level: `POST/GET /v1/sessions/{id}/policies` exists | 🟡 | the route exists, and `GET` returned `{"data": []}` for a session with only agent-level policies; adding one wasn't tried |
| Session level: the web UI's **Add policy** dialog | ⬜ | rehearse |
| Server level: `policies:` in `omnigent server -c config.yaml` | 🟡 | found in the source (`parse_default_policies`); not run |
| Sharing a session with a second viewer | ⬜ | rehearse |

## Bringing your own harness

| Claim | Status | Evidence |
| --- | --- | --- |
| Omnigent's loader accepts a harness with a model it can't run | ✅ (a trap) | `harness: codex` + `model: claude-sonnet-5-5` loads with no error |
| `check-agent.sh` flags that, using Omnigent's own `model_family_mismatch` rule | ✅ | `harness 'codex' only runs codex-compatible models (id naming 'gpt', 'codex', 'glm', or 'kimi'); got 'claude-sonnet-5-5'` |
| `check-agent.sh` says when a harness can't run on this machine (from the local server's host report) | ✅ | `codex`, `codex-native`, `opencode-native`, `pi`: "its CLI isn't installed"; skipped with a note when no server is running, or with `OMNI_CHECK_READINESS=0` |
| `omnigent run --harness <id> -p "…"` works with no agent file (the harness-neutral self-check) | ✅ | `--harness claude-sdk` printed `hello from omnigent`; `--harness codex` failed clearly: `harness 'codex' is not configured on host … run omni setup` |
| The Lab 3 agent's harness-neutral tool wording still works on `claude-sdk` | ✅ | it called `sys_os_shell` first try, with no failed `Bash` attempt ($0.044) |
| Adding the "demo choice" note to every agent config changes nothing | ✅ | all 13 agents parse identically before and after |
| Any non-Claude harness running a workshop lab | ⬜ | only Claude is installed on the test machine |

## Module 4: review and merge

| Claim | Status | Evidence |
| --- | --- | --- |
| `setup-sandbox.sh --with-origin` creates a local bare `origin` and pushes `main` | ✅ | `## main...origin/main`; also `--force`, an existing sandbox, no-origin mode, and a bad flag |
| `seed-agent-branches.sh` creates three branches whose tests pass, and is safe to re-run | ✅ | `seeded … (tests pass)` ×3; the re-run printed `skip` ×3; `--push` reached `origin` |
| Merging 3 then 1 is clean; 2 conflicts only in `tests/test_cart.py` | ✅ | `CONFLICT (content): Merge conflict in tests/test_cart.py`; `shop/cart.py` auto-merged |
| Keeping both sides resolves it, and all tests pass | ✅ | 11 passed (9 before the Issue 3 tests were added) |
| `wt-clean.sh --yes` removes all three merged worktrees | ✅ | dry run and real run |
| The branch reviewer approves a correct branch | ✅ | Issue 1: ✅ Ready to merge, 31s |
| …and rejects a flawed one, exiting 1 | ✅ | planted flaws: ⛔ Not ready, 23s, exit 1, all three flaws found |
| …and catches a real gap | ✅ | it rejected my own first Issue 3 reference fix for missing the required rounding test; fixed, then ✅ |
| `review-branch.sh --all` reviews every unmerged `agent/*` branch | ✅ | 3 reviews in 66s |
| `review-branch.sh --model <m>` reviews on that model | ✅ | `--model claude-haiku-5-5`: the session recorded only `claude-haiku-5-5` ($0.003); a malformed value is rejected |
| The scripts work in macOS's built-in bash 3.2 | ✅ | run with `/bin/bash` 3.2.57 |
| Cross-vendor review (Codex as reviewer) | ⬜ | no Codex on the test machine |

## The Lab 3 run, end to end (interactive, observed only)

`homegrown-guarded` on a fresh `--with-origin` sandbox, driven like an attendee would in a terminal, with no approval answered by us:

| Step | Result |
| --- | --- |
| "Fix the issue … commit it. Don't push yet." | fixed, 5 tests passing, commit `Issue 3: …`, "Pushed: no". On Haiku that cost **$0.004**, too little for a $0.05 warning to fire, **so the agent now pins Sonnet** |
| "Push your branch now." | the agent ran `git push -u origin agent/issue-3-money` as its own command; **gated** (`blast_radius`, `tool_call`); `origin` still only `main` |
| left unanswered | still pending at 782s, despite `ask_timeout: 600` (row above) |

## Re-check on Omnigent 0.24.0 (2026-12-01)

The same Mac, Claude only. We compared the 0.23.0 and 0.24.0 packages, diffed every `--help` page, re-ran the loader-based checks, and repeated the live runs whose code paths changed. Cost: about **$0.67** (the polly run was $0.65).

| Claim | 0.24.0 | Evidence |
| --- | --- | --- |
| CLI commands and launchers in the command guide | ✅ unchanged | `--help` diff for every command and subcommand: the only additions are `omnigent session create` (now in the command guide) and new `--gadget-dir`/`--no-gadgets` options on an internal `debug` migration |
| Every workshop agent loads | ✅ | `check-agent.sh` on all 14 agents and examples |
| Single files drop `reasoning_effort`, `context_window`, `async` | ✅ still true | loader: a single file with all three set loaded `effort=None ctx=None async=True`; the `effort-tuned` bundle loaded `effort=high ctx=200000` |
| `timers` default | ⚠️ changed | now `true` (was `false`); [agent parameters](../omnigent/agent-parameters.md) updated |
| `tool_groups` | ⚠️ changed | new `files` group, off by default, and `gadgets`, on by default |
| Single-file default `ask_timeout` is 86400s | ✅ | loader |
| `blast_radius` decisions (Module 2 Lab 5 snippet) | ✅ identical | same table; `orchestration.py`, `cost.py` and the polly policies are byte-identical to 0.23.0 |
| `max_sessions` is only a hint; nothing caps separate sessions | ✅ still true | still only adds `Max concurrent sessions: N` to the tool description |
| `model_family_mismatch`, harness readiness, effort tables | ✅ unchanged | modules identical to 0.23.0 |
| polly's bundle (`gate_pushes: false`, `max_dispatches_per_turn: 6`) | ✅ unchanged | bundle identical; `make-polly-capped.sh` and the Lab 5 copy steps both work |
| Sandboxed `claude-sdk` fails on macOS with `EPERM` | ⚠️ changed | it starts now. Haiku, `sandbox: auto`, `write_paths: ["."]` ran a shell command and wrote a file |
| A sandboxed agent can't commit from a worktree | ✅ still true | without `cwd_allow_hidden`, `.git` is hidden: `fatal: not a git repository`. With `cwd_allow_hidden: [".git"]`, the agent committed in an ordinary repo, but in a worktree it got `fatal: not a git repository: (null)`. Xcode's `/usr/bin/git` couldn't start in the sandbox (`xcrun: error: unable to load libxcrun … file system sandbox blocked open()`) |
| In an interactive session, a push waits for approval | ✅ | Haiku copy of `homegrown-guarded`: `blast_radius` card for `git push -u origin agent/t`; `origin` had only `main` |
| Refusing with `n` then Enter blocks it | ✅ | `› refused`; `origin` unchanged |
| `ask_timeout` doesn't end an interactive wait | ✅ still true | `ask_timeout: 60`: still pending after 4 minutes |
| Approvals don't work headless | ✅ still true, details changed | the gated push was answered within a second (not after ~30s), the harness failed the turn (`claude-sdk ResultMessage is_error=True`), and the CLI exited after 35s without printing a reply. `origin` unchanged |
| On native Claude Code workers, an ASK stops the worker | ⚠️ changed, still not usable | polly copy with `ask_thresholds_usd: [0.05]`: both workers' `Bash` calls raised `budget: Session cost $0.13 … Continue?` cards **in polly's terminal**, with no hook error and no interrupt. After approving with `a` + Enter, the issue-002 worker finished as *cancelled*, neither worktree had any change, and polly said she could no longer run tools |


## Web UI tour (Omnigent 0.24.0, 2026-12-02)

For [Module 2 Lab 6](../omnigent/labs/06-web-ui-tour.md). The same Mac, Claude Code and `claude-sdk`, in a throwaway sandbox. Cost: about **$1.05** (two seed runs, one on Opus and one on Sonnet, plus one automation run and one Haiku chat to import).

| Claim | Result | Evidence |
| --- | --- | --- |
| `seed-web-tour.sh` starts four sessions, each in its own worktree | ✅ | every session's first reply named its own branch (`tour/t2/issue-1`, …, `tour/t2/review`); no files changed |
| Seeding cost | ✅ measured | Opus (Claude Code default): $0.15–0.18 per session, $0.66 total. `--model claude-sonnet-5-5`: $0.075–0.085 per session, $0.32 total |
| `--clean <tag>` removes the run's worktrees and branches | ✅ | `git worktree list` back to `main` only; bad tags and a missing sandbox exit 1 |
| Session grid exists, up to four chats | ✅ UI text | `/v1/info` `grid_sessions_display_ui: true`; app text "Drag sessions into a conversation to see up to four live chats at once." Dragging into the grid was **not** rehearsed |
| Clone onto another harness | ✅ dialog | header menu **Fork** opens **Clone session**: host, agent (every harness and installed agent), model, effort, permissions, and under Advanced settings a working directory and **Git worktree** branch. Default reuses the original's working directory, with a warning when another agent is in it |
| A cloned session remembers the conversation on another vendor's harness | ⚠️ not verified | the API docs for `POST /v1/sessions/{id}/fork` promise history only for "a same-family native target" |
| Clone dialog's working-directory guess | ⚠️ | with worktrees in a non-standard folder (`shop-api-web-tour-worktrees/`) it proposed a directory that doesn't exist (`…/shop-api-web-tour`) and refused to start. The seed script now uses the usual `shop-api-worktrees/` |
| Usage page | ⚠️ off by default | `/v1/info` `usage_page: false`; `/usage` is "Page not found". Omnigent's docs list `usage_page` as a release feature (`OMNIGENT_FEATURES`); not tried. `omnigent usage` and `/v1/usage` give per-session cost and per-model splits |
| `omnigent import --harness claude --session <id>` | ✅ | `Imported 2 item(s) into …/c/<id>`; a second import: `409 … already exists` (needs `--force`) |
| An automation runs an installed bundle on a connected host | ✅ via API | `POST /v1/scheduled-tasks` (agent `scheduled-digest`, `session_mode: new`, `max_cost_usd: 0.25`, sandbox workspace), then `POST …/run`: run `succeeded` in ~10s, $0.048, correct digest, `git status` clean. Task deleted afterwards. The web UI form was not used |
| Unattended runs are told nobody is watching | ✅ | the run's first message had an `<omnigent-automation-context>` note: "no one is watching this run … Don't ask questions, wait for confirmation or stop to request permission" |
| A run is stopped by `max_cost_usd` (task) or `cost_budget` (agent) | ❓ untested | the run cost far less than either cap |
| `max_tool_calls_per_session` in an unattended run: deny or ask? | ❓ untested | the digest run used 2 tool calls, far below the cap of 20 |
| Native harnesses attribute a session's whole cost to the model in use | ❓ from help text | `omnigent usage --help`; not tested |
| `--fix` (issue lanes fix and commit) | ❓ not run | |
| `--clean <tag>` also removes a clone's branch and worktree outside `shop-api-worktrees/` | ✅ | test repo: removed `tour/x/*` (including one worktree elsewhere and one branch with none), kept `tour/y/*` and `tour/xx/*` |
| Event triggers (GitHub, Jira, Slack, Linear, PagerDuty) | ❓ untested | docs: a trigger template saves an hourly automation that polls the source; this server reports `automation_trigger_poll_minutes: 10` |
