# Lab 5: Many agents, one problem

**Goal:** Put several agents on one problem. Get two answers side by side with debby, let polly plan, delegate, and verify a multi-issue fix in worktrees, build a small side-by-side agent of your own, and copy polly to change her guardrails.
**Time:** ~20 minutes, plus waiting on agents.

From the repo root:

```bash
export PATH="$PWD/worktrees/scripts:$PWD/omnigent/scripts:$PATH"
REPO="$PWD"
```

## 0. Check your roster

Both agents in this lab get more useful with more vendors:

```bash
omnigent config list
```

| You have | debby | polly |
| --- | --- | --- |
| Claude only | Claude's answer only; the GPT head reports it can't start | Implements in parallel, but **no cross-vendor review** |
| Claude + Codex (OpenAI) | Both heads, side by side, `/debate` | Implements and has the *other* vendor review each diff |

Claude only is fine for this lab, since every step still works. You'll just see the gaps for yourself.

## 1. debby: two heads

```bash
omni debby
```

Ask her a design question you actually care about, for example:

> Should our team standardize on one coding agent, or let each team pick and govern them centrally?

She sends it to both heads in parallel and shows **🟠 Claude**, **🔵 GPT**, and **where they agree and differ**. Then type:

```
/debate
```

Now each head critiques the other's answer before she writes a synthesis. Ask for more rounds by saying so ("debate this for 3 rounds").

**Claude only?** You'll see something like this. It's the right behavior, since she says what's missing instead of pretending:

```
The GPT partner couldn't start: the codex harness isn't installed or configured on this host
…
## 🔵 GPT
No answer: the Codex harness binary is missing on this host.
```

Exit with `/quit`.

## 2. polly: the workshop, automated

Start from a clean sandbox. It has **no git remote**, so nothing polly does here can be pushed anywhere. That makes it a safe place to try her out:

```bash
setup-sandbox.sh --force
cd ~/odsc-worktrees-sandbox/shop-api
omni polly
```

> `setup-sandbox.sh --force` **deletes and rebuilds** `~/odsc-worktrees-sandbox`, including any worktrees and branches you still have there from an earlier lab. It only ever touches that one folder.

Give her issues 1 and 3. They touch different files, so they can run in parallel:

> Fix issues/001-negative-quantity.md and issues/003-money-formatting.md in parallel, one worktree and one implementer each. This repo has no git remote: each implementer commits on its own branch and must not push or open a PR. Get each diff reviewed by a different vendor than the one that wrote it if one is available; if not, say so. Finish with a short summary: branch per issue, test result, and who reviewed it.

While she works, open the web UI (http://127.0.0.1:6767) and the session's **Subagents** panel. Each implementer appears as its own session, named for its task, not its vendor (`001-negative-quantity`, …). Native workers are real Claude Code or Codex TUIs, so you can watch one or take it over.

What you should see, condensed from our run on a Claude-only machine:

```
Two Claude Code workers are fixing the two issues in parallel. Each has its own worktree and branch:
- 001 (negative quantity): polly/001-negative-quantity, in .worktrees/001-negative-quantity
- 003 (money formatting): polly/003-money-formatting, in .worktrees/003-money-formatting

A different vendor can't review these diffs. Claude Code is the only worker that can run on this machine: …

| Issue                 | Branch                      | Tests (I re-ran them on the branch) | Reviewed by  |
| 001 negative quantity | polly/001-negative-quantity | 5 passed                            | Not reviewed |
| 003 money formatting  | polly/003-money-formatting  | 24 passed                           | Not reviewed |
```

The headless version, for scripts and CI, is the same prompt with `-p` (headless runs wait up to 30 minutes for the workers):

```bash
omni polly -p "Fix issues/001-… (same prompt as above)" < /dev/null
```

### Check her work yourself

Don't take the summary's word for it. From the main checkout:

```bash
git worktree list                         # main + two worktrees under .worktrees/
git status --short                        # empty: main is untouched
cat .git/info/exclude | tail -2           # .worktrees/ and .polly/: hidden from git status, this clone only
cat .polly/registry.json                  # one entry per task: worktree, branch, implementer, tests, review
wt-status.sh                              # Module 1's helper works on her worktrees too
for w in .worktrees/*/; do [ -d "$w" ] && (cd "$w" && echo "$w" && python3 -m pytest -q | tail -1); done
git log --format='%h %s%n%(trailers:only)' -1 polly/001-negative-quantity
omnigent usage --limit 3                  # our run: $0.86 for the whole session
```

Compare her layout with Module 1's:

| | Module 1 (by hand) | polly |
| --- | --- | --- |
| Worktree location | sibling `shop-api-worktrees/<branch>` | inside the repo, `.worktrees/<task>` |
| Hidden from `git status` by | living outside the repo | `.git/info/exclude` (your clone only) |
| Branch prefix | `agent/` | `polly/` |
| Who picks the harness | you, per issue | polly, from whatever can boot |
| Review | you | a different-vendor agent, then you |

`.git/info/exclude` is per clone, so a teammate's clone or a CI checkout won't hide those folders. If polly runs in shared checkouts, add `.worktrees/` and `.polly/` to the repo's `.gitignore`.

Clean up when you're done looking:

```bash
for w in .worktrees/*/; do [ -d "$w" ] && git worktree remove --force "$w"; done
git for-each-ref --format='%(refname:short)' 'refs/heads/polly/' | while read -r b; do git branch -D "$b"; done
rm -rf .polly
```

## 3. Build your own side-by-side agent

You don't need polly or debby's full machinery to put two agents on a question. Read [`../agents/examples/second-opinion/`](../agents/examples/second-opinion/):

```bash
check-agent.sh "$REPO"/omnigent/agents/examples/second-opinion
```

```
✓ …/second-opinion  [bundle] name=second-opinion  harness=claude-sdk  model=claude-sonnet-5-5  effort=medium  policies=none
    └ sub-agent careful: harness=claude-sdk  model=claude-sonnet-5-5  effort=high
    └ sub-agent quick: harness=claude-sdk  model=claude-haiku-5-5  effort=low
```

It's a lead agent with two folder sub-agents and an `AGENTS.md` that says "send every question to both, wait, then compare." Run it on the sandbox:

```bash
cd ~/odsc-worktrees-sandbox/shop-api
omnigent run "$REPO"/omnigent/agents/examples/second-opinion \
  -p "Should shop/cart.py store prices as floats or as integer cents? Keep each answer under 80 words." < /dev/null
```

In our run, both answerers read `shop/cart.py` before answering and agreed on integer cents. Each added a point the other missed: `quick` noticed `Cart` doesn't validate its input types, and `careful` suggested `Decimal` for multi-currency. The lead recommended combining both. The session cost **$0.11**, split between Sonnet and Haiku in `omnigent usage`.

Try changing it:

- **Cross-vendor:** in `agents/quick/config.yaml`, switch the harness to `codex` (instructions are in the comment). Now it's a two-vendor debby.
- **A third answerer:** copy `agents/quick/` to `agents/skeptic/`, give it a prompt that argues against the obvious answer, and add `skeptic` to `tools.agents` in the lead's `config.yaml`.

> Folder sub-agents must declare their own `os_env`. `os_env: inherit` only works for *inline* sub-agents in a single-file agent, and in a bundle it fails with `os_env must be a YAML mapping, got str`.

## 4. Copy polly and gate her pushes

Polly's bundled guardrails **don't ask before `git push` or `gh pr merge`** (`blast_radius` has `gate_pushes: false`). On a repo with a remote, her workers push and open PRs on their own. Make a copy that asks first.

> **This step changes the policy decision, which you'll confirm below. It doesn't yet give you a working gate on polly's workers.** In testing, an ask on polly's Claude Code workers never let them carry on. On 0.23.0 they *stopped* with `PreToolUse:Bash hook error`. On 0.24.0 the ask reached polly's terminal, but after it was approved one worker ended as cancelled and neither changed a file. We saw it with a spend warning, and the push gate goes through the same hook. Keep using the remote-less sandbox, and don't rely on this gate for a real repository. [Module 3](../../guardrails/README.md#6-current-limits-read-before-you-promise-anything) shows the push gate working on a single agent.

```bash
copy-bundled-agent.sh polly ~/odsc-agents/polly-gated
cd ~/odsc-agents/polly-gated

# 1. Ask before every push or merge: polly AND each worker set this.
find . -name config.yaml -exec perl -pi -e 's/^(\s+)gate_pushes: false$/$1gate_pushes: true/' {} +

# 2. Smaller waves: at most 2 workers dispatched per turn (default 6).
perl -pi -e 's/max_dispatches_per_turn: 6/max_dispatches_per_turn: 2/' config.yaml

# 3. A distinct name, so it's distinguishable from the original in the UI and in usage.
perl -pi -e 's/^name: polly$/name: polly-gated/' config.yaml

grep -rn 'gate_pushes:' . | grep -v '#'     # every line: gate_pushes: true
check-agent.sh ~/odsc-agents/polly-gated
```

```
✓ …/polly-gated  [bundle] name=polly-gated  harness=claude-sdk  model=default  effort=default  policies=['blast_radius', 'spawn_bounds', 'headless_subagent_purpose_guard']
    └ sub-agent agy: harness=antigravity-native  …
    └ sub-agent claude_code: harness=claude-native  …
    …
```

Run your copy exactly like the original:

```bash
cd ~/odsc-worktrees-sandbox/shop-api
omnigent run ~/odsc-agents/polly-gated
```

### Check the gate without starting a session

`blast_radius` is an ordinary Python function in Omnigent, so you can ask it directly what it would decide for the commands a worker might run. [`omni-python.sh`](../scripts/omni-python.sh) finds the Python that Omnigent is installed in, which is usually not the `python3` on your `PATH`:

```bash
OMNI_PY="$(omni-python.sh)"
"$OMNI_PY" -I - <<'EOF'
from omnigent.policies.builtins.orchestration import blast_radius
cmds = ["git push origin polly/001-negative-quantity", "gh pr merge 3 --squash",
        "git push --force origin main", "git commit -m 'Issue 1: fix'", "python3 -m pytest -q"]
print(f"{'command':48} gate_pushes=false  gate_pushes=true")
for c in cmds:
    event = {"type": "tool_call", "data": {"name": "Bash", "arguments": {"command": c}}}
    off, on = (blast_radius(gate_pushes=g)(event, {})["result"] for g in (False, True))
    print(f"{c:48} {off:18} {on}")
EOF
```

```
command                                          gate_pushes=false  gate_pushes=true
git push origin polly/001-negative-quantity      ALLOW              ASK
gh pr merge 3 --squash                           ALLOW              ASK
git push --force origin main                     DENY               DENY
git commit -m 'Issue 1: fix'                     ALLOW              ALLOW
python3 -m pytest -q                             ALLOW              ALLOW
```

Your edit turned the two outward-facing actions, pushing and merging, from **ALLOW** into **ASK**. Force-push is denied either way, and local work is never slowed down. In Omnigent's policy model an ASK parks the action until you approve it. We verified the decision above. On polly's native workers an ask policy doesn't let the worker carry on, even once it's approved (see the caution above), so Module 3 shows the push gate, the spend cap, and polly's dispatch cap separately, where each one works.

## Discuss

1. Polly re-runs every branch's tests herself instead of trusting the worker's report. Where in your team's process does a human do that today?
2. On a Claude-only machine polly fixed both issues and was honest that nothing was cross-vendor reviewed. Is same-vendor review worth having, or is it false comfort?
3. Polly's defaults let her workers push without asking. Who on your team should decide whether that's acceptable: the person running polly, the repo owner, or a platform team? Where should that decision live?
4. Debby and `second-opinion` cost more than a single agent per question. Which decisions in your work are worth paying for two answers?

**Next:** [Module 3: Putting them together, with guardrails](../../guardrails/README.md) turns the guardrails you just edited by hand into policies you trigger live, and shows where each one works today.
