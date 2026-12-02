# Module 2, Lab 6: Web UI tour

**Goal:** see five things the web UI gives a team, using sessions you start yourself: a session grid, cloning a session onto another harness, the usage page, importing existing chats, and automations with a spend cap.
**Time:** ~20 minutes. **Cost:** about $0.32 to seed four sessions on Sonnet (measured), plus about $0.05 per automation run (measured). Claude Code's default model, Opus, cost $0.66 for the same four sessions.

This lab is optional and take-home. The presenter demos it live. Lab 2 covers the same ground from the CLI (`omnigent usage`, `session export`), so this lab only covers what the web UI adds.

> Tested on **Omnigent 0.24.0** on macOS, with Claude Code as the seeded agent. Each section says what was checked and what wasn't. The [verification log](../../docs/verification-log.md#web-ui-tour-omnigent-0240-2026-12-02) has the details.

From the repo root:

```bash
export PATH="$PWD/worktrees/scripts:$PWD/omnigent/scripts:$PATH"
REPO="$PWD"
setup-sandbox.sh                # builds ~/odsc-worktrees-sandbox if you don't have it
```

If you already have a sandbox from earlier labs, it's left alone: the tour uses its own `tour/*` branches. `setup-sandbox.sh --force` is the reset; it deletes and rebuilds the whole sandbox.

Open the web UI at http://127.0.0.1:6767.

> **Your harness, not ours.** The examples use Claude Code because the presenter does. Wherever a step names Claude Code or Codex, use any harness you have installed and signed in: [Bring your own harness](../bring-your-own-harness.md).

## 0. Seed four sessions, one per worktree

```bash
seed-web-tour.sh --tag demo --model claude-sonnet-5-5
```

`--model` is optional and harness-specific: `claude-sonnet-5-5` is a Claude model, picked to halve the cost. On another harness, leave it out (see the note below).

It makes four worktrees in `~/odsc-worktrees-sandbox/shop-api-worktrees/` (`tour-demo-issue-1`, `-issue-2`, `-issue-3`, `-review`) and starts a session in each with `omnigent session create`. The prompts are **read-only**: each agent says which branch it's on, then plans a fix (issue lanes) or predicts which fixes would conflict (review lane). Nothing is edited. `--fix` has the issue lanes fix and commit instead (not run for this lab).

```
LANE     BRANCH                   SESSION
issue-1  tour/demo/issue-1        f675b2f9…
issue-2  tour/demo/issue-2        17c053db…
issue-3  tour/demo/issue-3        da404df0…
review   tour/demo/review         92e7dce4…
```

The sessions appear in the sidebar as **tour demo · issue-1** and so on. Each one opens with its own branch, which proves it's working in its own worktree.

> **Not using Claude?** `--agent codex` (or any `omnigent <agent>` name) starts the four sessions on that agent instead; `--agent-id <id>` runs an installed agent (`omnigent agent list`). Leave out `--model` to use the agent's default. Only `--agent claude` was run for this lab.

The prompts ask each agent to stay read-only, but that's an instruction, not a rule anything enforces. In our runs none of them changed a file. If one stops to ask before running a command, answer it in that session.

## 1. Session grid: four live chats side by side

Drag the four **tour demo** sessions from the sidebar into the open conversation. The grid holds up to four chats ("Drag sessions into a conversation to see up to four live chats at once," in the UI). Send a follow-up in one pane, for example:

> Now say which other lane's fix would conflict with yours.

Watch it answer in its pane while the others stay put.

*Checked:* the grid is enabled in 0.24.0 (`grid_sessions_display_ui`), and the UI text above is from the app. *Not rehearsed:* dragging into the grid and typing into a pane, on a projector-sized screen.

## 2. Clone a session onto another harness

Open **tour demo · issue-1**. In its header menu (the **Conversation actions** button), choose **Fork**. The **Clone session** dialog opens.

1. **Agent:** pick another harness you have installed and signed in, for example **Codex** (the list shows every harness and installed agent).
2. Open **Advanced settings**. Under **Git worktree**, type a new branch name, for example `tour/demo/issue-1-codex`.
3. Click **Clone & start**.

Step 2 matters. By default the clone **reuses the original session's working directory**, and the dialog warns: "1 other agent is working in this directory, so writes may conflict. Name a different git branch under Advanced settings to work in an isolated copy." The new branch gives the clone its own worktree. The original session stays where it was, untouched, so you can put both in the grid and compare.

To branch from an earlier point instead of the end, use **Fork from here** on a message.

*Checked:* the menu, the dialog, its fields, the **Clone & start** button, the warning above, and **Fork from here** on a message. *Not checked:* that a Claude Code → Codex clone **remembers the conversation**. Omnigent's API docs only promise that within the same model family ("a same-family native target also carries conversation history"). Before claiming it, rehearse it by asking the clone "What did you propose earlier?" If you seed somewhere other than the usual `<repo>-worktrees/` folder, the dialog may guess the wrong working directory; `seed-web-tour.sh` uses the usual folder for that reason.

## 3. Usage page: spend by session and model

**The usage page is off by default in 0.24.0** (`usage_page: false` in the server's `/v1/info`). Per Omnigent's docs, it's a release feature that a server shows when started with `OMNIGENT_FEATURES=usage_page`, at `/usage` in the web UI. We haven't restarted a server with it on, so we haven't seen the page or confirmed how to set the variable for a local server.

Without it, the same numbers are one command away ([Lab 2](02-cli-tour.md) covers it):

```bash
omnigent usage
```

For the four sessions above on Sonnet, it listed each session at **$0.075–0.085**, all on `claude-sonnet-5-5`. One caveat, from `omnigent usage --help` (we didn't test it): native harnesses report one running total per session and attribute it to the model in use, so a session that switched models mid-run shows a snapshot per model, not each model's own spend.

## 4. Import chats a team already has

Make a throwaway Claude Code chat in the sandbox, then import **only that chat**:

```bash
cd ~/odsc-worktrees-sandbox/shop-api
claude -p --model haiku "Reply with exactly: import-demo-42"
ID=$(basename "$(ls -t ~/.claude/projects/*odsc-worktrees-sandbox-shop-api/*.jsonl | head -1)" .jsonl)
echo "$ID"                                  # the chat's session id: its file name without .jsonl
omnigent import --harness claude --session "$ID"
```

That's Claude Code's layout. For another harness, find its session id the way its own docs describe, and pass `--harness codex`, `opencode`, `pi`, … (only `claude` was run here).

```
Imported 2 item(s) into http://127.0.0.1:6767/c/1693fb87…
```

Open the link: the chat is now an ordinary Omnigent session, with its history. You could fork it onto another harness (§2).

- Importing the same chat again is refused (`409: This claude session already exists`) unless you add `--force`, which replaces the earlier import.
- **Use `--session`, not `--last N`, on a work laptop.** `--last` takes your N most recent chats from *any* project, and would put them on the server.

*Checked:* the commands and output above, on Claude Code.

## 5. Automations: an agent on a schedule, with a spend cap per run

The agent: [`../agents/examples/scheduled-digest/`](../agents/examples/scheduled-digest/). It reads the repo and replies with a short digest of the branch, the latest commit and the open issues. Its instructions tell it not to change anything. That's a request, not a rule: it has an unrestricted shell (`sandbox: none`), and its policies limit spend and tool calls, not writes. Its `config.yaml` has a hard cap (`max_cost_usd: 0.25`) and a tool-call cap, and **no** `ask` thresholds: nobody is watching an automation, so an approval would never be answered.

Install it, so the Automations page can pick it:

```bash
omnigent agent add "$REPO/omnigent/agents/examples/scheduled-digest"
```

In the web UI, open **Automations** in the sidebar and create one. *We created ours through the API this form calls, so the field labels below come from Omnigent's docs and API, not from the form itself. Check them against the form before demoing.*

| Field | Value |
| --- | --- |
| Agent | **scheduled-digest** |
| Prompt | `Write today's digest.` |
| Host and working directory | this machine, and the sandbox's full path (print it with `echo ~/odsc-worktrees-sandbox/shop-api`; don't type the `~`) |
| Session | a new session each run |
| Spend limit | `0.25` (USD, per run) |
| Schedule | daily at 9:00 (or any time) |

Then use **Run now** instead of waiting, open the run, and read the digest. Afterwards, **pause** or **delete** the automation so it doesn't keep firing.

What we saw when we created the same task through the server's `/v1/scheduled-tasks` API and ran it once: the run **succeeded** in about 10 seconds, cost **$0.048**, ran in the sandbox, and changed no files. Omnigent adds a note to the prompt telling the agent that nobody is watching and it shouldn't wait for approval.

There are two spend caps here, set independently:
- the automation's own **spend limit** (`max_cost_usd` on the task), which applies to every run of that automation, whatever agent it uses
- the agent's `cost_budget` policy, which applies wherever the agent runs. It's per session, so with "a new session each run" it's per run.

Both should stop a run at the next check after crossing the limit, not at the exact cent. That check happens when a message arrives and between tool calls, so a short run can finish past the limit before anything checks it ([verification log](../../docs/verification-log.md#spend-cap-cost_budget)). Treat the number as a guide, not a guarantee. Neither was pushed past its limit in this test, and neither was the tool-call cap (20; our run used 2), so we don't know yet whether hitting it denies the call or asks. An ask would stall an unattended run.

**Event triggers** (a new GitHub issue, Jira ticket, Slack message, Linear issue, PagerDuty incident) are trigger templates in the same Automations page. Each one saves an ordinary automation that polls the source (every 10 minutes on this server) and needs that service connected first, usually through an MCP server. **None were tried for this lab.**

*Checked:* the run, cost, and cleanup above. *Not checked:* the Automations form itself (we used the API it calls), a run being stopped by either cap, and event triggers.

## 6. Clean up

```bash
seed-web-tour.sh --clean demo     # removes every tour/demo/* branch and its worktree, including §2's clone
```

The sessions stay in the web UI; archive them from the sidebar. Remove the automation if you didn't already, and `omnigent agent remove scheduled-digest` if you're done with the agent.

## Discuss

1. Which of these five would your team use first, and which needs a platform owner (the shared usage page, automations that run as someone)?
2. A clone in the same worktree as its original is two agents editing one folder: Module 1's problem again. Where else could that sneak back in?
3. An automation runs with nobody watching. What's the most it should be allowed to spend, and should that number live in the agent or in the automation?

**Next:** [Module 3: Putting them together, with guardrails](../../guardrails/README.md).
