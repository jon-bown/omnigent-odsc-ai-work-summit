#!/usr/bin/env python3
"""review-threads.py — the GitHub side of the issue-resolution agent.

The agent never talks to GitHub. This script does, and it can only do three things:

  collect  list the OPEN comment threads that pr-reviewer started on a PR, and the
           security-scanner findings on the PR's commits, as JSON for the agent;
  post     reply in those threads (and post one comment for the security findings);
  check    report any thread that became resolved since `collect` ran.

It has NO code that resolves or unresolves a thread, on purpose: the PR author is
the only one who resolves comments. Each reply is labeled as automated and says so.

Usage:
    review-threads.py collect --pr N [--repo owner/name] [--store DIR] > items.json
    review-threads.py post    ITEMS.json RESULT.md --pr N [--repo R] [--model M] [--range BASE..HEAD] [--dry-run]
    review-threads.py check   ITEMS.json --pr N [--repo R]
"""
import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

REVIEWER_FOOTER = "Automated review by the `pr-reviewer`"
REVIEWER_TAGS = ("⛔ **Blocking**", "💬 **Suggestion**")
REPLY_MARKER = "<!-- issue-resolution -->"
SECURITY_MARKER = "<!-- issue-resolution:security {sha} -->"
STATUSES = {
    "fixed": "✅ Fixed",
    "already-fixed": "✅ Already fixed",
    "declined": "🚫 Not changed",
    "needs-author": "🙋 Needs your call",
}
FINDING = re.compile(r"^- \[(low|medium|high|critical)\]\s+(.*)$")

THREADS_QUERY = """
query($owner: String!, $name: String!, $pr: Int!, $after: String) {
  repository(owner: $owner, name: $name) {
    pullRequest(number: $pr) {
      reviewThreads(first: 100, after: $after) {
        pageInfo { hasNextPage endCursor }
        nodes {
          id isResolved isOutdated path line originalLine
          comments(first: 50) {
            nodes { author { login } body createdAt url pullRequestReview { body } }
          }
        }
      }
    }
  }
}"""

REPLY_MUTATION = """
mutation($thread: ID!, $body: String!) {
  addPullRequestReviewThreadReply(input: {pullRequestReviewThreadId: $thread, body: $body}) {
    comment { url }
  }
}"""


def gh(*args: str, stdin: str | None = None) -> str:
    res = subprocess.run(["gh", *args], input=stdin, capture_output=True, text=True)
    if res.returncode != 0:
        raise SystemExit(f"error: gh {' '.join(args[:2])} failed:\n{res.stderr or res.stdout}")
    return res.stdout


def repo_name(repo: str | None) -> str:
    return repo or gh("repo", "view", "--json", "nameWithOwner", "-q", ".nameWithOwner").strip()


def all_threads(repo: str, pr: int) -> list[dict]:
    owner, name = repo.split("/", 1)
    threads, after = [], None
    while True:
        args = ["api", "graphql", "-f", f"query={THREADS_QUERY}", "-f", f"owner={owner}",
                "-f", f"name={name}", "-F", f"pr={pr}"]
        if after:
            args += ["-f", f"after={after}"]
        page = json.loads(gh(*args))["data"]["repository"]["pullRequest"]["reviewThreads"]
        threads += page["nodes"]
        if not page["pageInfo"]["hasNextPage"]:
            return threads
        after = page["pageInfo"]["endCursor"]


def is_reviewer_thread(t: dict) -> bool:
    comments = t["comments"]["nodes"]
    if not comments:
        return False
    first = comments[0]
    review_body = (first.get("pullRequestReview") or {}).get("body") or ""
    return REVIEWER_FOOTER in review_body and first["body"].startswith(REVIEWER_TAGS)


def collect(a) -> int:
    repo = repo_name(a.repo)
    threads = all_threads(repo, a.pr)
    resolved = {t["id"]: t["isResolved"] for t in threads}

    picked, skipped_answered = [], 0
    for t in threads:
        if t["isResolved"] or not is_reviewer_thread(t):
            continue
        comments = t["comments"]["nodes"]
        if REPLY_MARKER in comments[-1]["body"]:
            skipped_answered += 1            # already answered; waiting on the author
            continue
        picked.append({
            "id": t["id"], "path": t["path"], "line": t["line"] or t["originalLine"],
            "outdated": t["isOutdated"], "url": comments[0]["url"],
            "conversation": [{"author": c["author"]["login"] if c["author"] else "ghost",
                              "automated": REPLY_MARKER in c["body"] or i == 0,
                              "body": c["body"]} for i, c in enumerate(comments)],
        })

    # Security findings: per-commit reports written by scan-commit.sh.
    store = Path(a.store) if a.store else None
    pr_info = json.loads(gh("pr", "view", str(a.pr), "--repo", repo, "--json", "commits"))
    shas = [c["oid"] for c in pr_info["commits"]]
    covered = set()
    for page in json.loads(gh("api", "--paginate", "--slurp", f"repos/{repo}/issues/{a.pr}/comments")):
        for c in page:
            covered |= set(re.findall(r"<!-- issue-resolution:security ([0-9a-f]{40}) -->", c["body"] or ""))
    findings, unscanned = [], []
    for sha in shas:
        if sha in covered:
            continue
        verdict = store / f"{sha}.verdict" if store else None
        if not verdict or not verdict.exists():
            unscanned.append(sha)
            continue
        if verdict.read_text().strip() in ("none", "unknown"):
            continue
        for line in (store / f"{sha}.md").read_text(encoding="utf-8").splitlines():
            m = FINDING.match(line.strip())
            if m:
                findings.append({"commit": sha, "severity": m.group(1), "text": m.group(2)})

    json.dump({"repo": repo, "pr": a.pr, "threads": picked, "security": findings,
               "unscanned_commits": unscanned, "already_answered": skipped_answered,
               "resolved_snapshot": resolved}, sys.stdout, indent=2, ensure_ascii=False)
    print()
    return 0


def parse_result(path: str) -> tuple[str, dict]:
    text = open(path, encoding="utf-8").read()
    blocks = list(re.finditer(r"```json\s*\n(.*?)\n```", text, re.S))
    if not blocks:
        raise SystemExit("error: the agent's reply has no ```json block; nothing to post")
    try:
        data = json.loads(blocks[-1].group(1))
    except json.JSONDecodeError as exc:
        raise SystemExit(f"error: couldn't parse the agent's JSON ({exc}); nothing posted")
    return (text[: blocks[-1].start()]).strip(), data


def commits_in(rng: str | None) -> set[str]:
    if not rng:
        return set()
    out = subprocess.run(["git", "rev-list", rng], capture_output=True, text=True).stdout.split()
    return {s[:7] for s in out}


def label(model: str) -> str:
    return (f"<sub>🤖 Automated reply by the `issue-resolution` Omnigent agent ({model}). "
            "It never resolves threads; the PR author does.</sub>")


def post(a) -> int:
    items = json.load(open(a.items, encoding="utf-8"))
    _, result = parse_result(a.result)
    repo = items["repo"]
    known = {t["id"]: t for t in items["threads"]}
    new_commits = commits_in(a.range)

    def check_commit(sha, where):
        if sha and new_commits and str(sha)[:7] not in new_commits:
            print(f"warning: {where} cites commit {sha}, which isn't one of the new commits", file=sys.stderr)

    replies = []
    for r in result.get("threads", []):
        tid = r.get("id")
        if tid not in known:                 # the agent can only answer threads we gave it
            print(f"warning: skipping reply to unknown thread {tid!r}", file=sys.stderr)
            continue
        status = STATUSES.get(r.get("status"), "💬 Reply")
        check_commit(r.get("commit"), f"thread {known[tid]['path']}:{known[tid]['line']}")
        body = f"**{status}**\n\n{str(r.get('body', '')).strip()}\n\n{label(a.model)}\n{REPLY_MARKER}"
        replies.append((tid, known[tid], body))
    missing = set(known) - {t for t, _, _ in replies}
    for tid in missing:
        print(f"warning: the agent didn't answer {known[tid]['path']}:{known[tid]['line']} ({known[tid]['url']})",
              file=sys.stderr)

    sec = result.get("security", [])
    sec_body = None
    if sec:
        lines = ["### Security-scanner findings", ""]
        for s in sec:
            status = STATUSES.get(s.get("status"), "💬 Reply")
            check_commit(s.get("commit_fix"), f"security finding {s.get('finding')}")
            lines.append(f"- **{status}** · `{str(s.get('commit', ''))[:7]}` `{s.get('finding', '')}`: "
                         f"{str(s.get('body', '')).strip()}")
        covered = {f["commit"] for f in items["security"]}
        lines += ["", label(a.model), REPLY_MARKER] + [SECURITY_MARKER.format(sha=c) for c in sorted(covered)]
        sec_body = "\n".join(lines)

    print(f"→ {len(replies)} thread repl(ies), {len(sec)} security item(s)", file=sys.stderr)
    if a.dry_run:
        for _, t, body in replies:
            print(f"--- reply on {t['path']}:{t['line']}  ({t['url']})\n{body}\n")
        if sec_body:
            print(f"--- PR comment\n{sec_body}\n")
        return 0

    for tid, t, body in replies:
        out = json.loads(gh("api", "graphql", "-f", f"query={REPLY_MUTATION}", "-f", f"thread={tid}",
                            "-f", f"body={body}"))
        print(f"→ replied: {out['data']['addPullRequestReviewThreadReply']['comment']['url']}", file=sys.stderr)
    if sec_body:
        url = gh("api", f"repos/{repo}/issues/{items['pr']}/comments", "--method", "POST",
                 "-f", f"body={sec_body}", "-q", ".html_url").strip()
        print(f"→ commented: {url}", file=sys.stderr)
    return check(a)


def check(a) -> int:
    """Report threads that became resolved since collect. Never changes them."""
    items = json.load(open(a.items, encoding="utf-8"))
    before = items["resolved_snapshot"]
    now = {t["id"]: t for t in all_threads(items["repo"], items["pr"])}
    flipped = [now[i] for i, was in before.items() if not was and i in now and now[i]["isResolved"]]
    if flipped:
        print(f"⚠️  {len(flipped)} thread(s) were resolved during this run. issue-resolution never resolves "
              "threads, so check who did:", file=sys.stderr)
        for t in flipped:
            print(f"   {t['path']}:{t['line']}  {t['comments']['nodes'][0]['url']}", file=sys.stderr)
        return 1
    print("→ checked: no thread was resolved during this run; resolving is up to you", file=sys.stderr)
    return 0


def main() -> int:
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    c = sub.add_parser("collect")
    c.add_argument("--pr", type=int, required=True); c.add_argument("--repo"); c.add_argument("--store")
    p = sub.add_parser("post")
    p.add_argument("items"); p.add_argument("result")
    p.add_argument("--pr", type=int, required=True); p.add_argument("--repo")
    p.add_argument("--model", default="issue-resolution"); p.add_argument("--range")
    p.add_argument("--dry-run", action="store_true")
    k = sub.add_parser("check")
    k.add_argument("items"); k.add_argument("--pr", type=int, required=True); k.add_argument("--repo")
    a = ap.parse_args()
    return {"collect": collect, "post": post, "check": check}[a.cmd](a)


if __name__ == "__main__":
    sys.exit(main())
