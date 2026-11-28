#!/usr/bin/env python3
"""post-review.py — turn a pr-reviewer review into a GitHub review with inline comments.

The pr-reviewer agent ends its review with a fenced ```json block:

    {"comments": [{"path": "...", "line": 53, "severity": "blocking", "body": "..."}]}

This script:
  1. checks each comment's (path, line) against the PR diff, because GitHub only
     accepts inline comments on lines that appear in the diff (right-hand side);
  2. posts ONE review (event COMMENT) with the mappable comments inline and a short
     summary body, and lists any comment it couldn't place in that body;
  3. never approves or requests changes. A human makes that call.

Usage:
    post-review.py REVIEW.md PR.diff --pr N --sha HEAD_SHA [--repo owner/name] [--dry-run]

--dry-run prints the payload instead of posting it.
"""
import argparse
import json
import re
import subprocess
import sys

SEVERITY = {"blocking": "⛔ **Blocking**", "suggestion": "💬 **Suggestion**"}


def diff_lines(diff_text: str) -> dict[str, set[int]]:
    """Map each file to the set of new-file line numbers visible in the diff."""
    lines: dict[str, set[int]] = {}
    path, new_line = None, 0
    for raw in diff_text.splitlines():
        if raw.startswith("+++ "):
            target = raw[4:].strip()
            path = None if target == "/dev/null" else re.sub(r"^b/", "", target)
            if path:
                lines.setdefault(path, set())
            continue
        m = re.match(r"^@@ -\d+(?:,\d+)? \+(\d+)(?:,\d+)? @@", raw)
        if m:
            new_line = int(m.group(1))
            continue
        if path is None or raw.startswith(("diff --git", "index ", "--- ", "\\")):
            continue
        if raw.startswith("+") or raw.startswith(" "):
            lines[path].add(new_line)
            new_line += 1
        # "-" lines exist only on the old side: no new-file line number
    return lines


def split_review(text: str) -> tuple[str, list[dict]]:
    """Return (markdown without the JSON block, comments)."""
    blocks = list(re.finditer(r"```json\s*\n(.*?)\n```", text, re.S))
    if not blocks:
        return text.strip(), []
    last = blocks[-1]
    try:
        comments = json.loads(last.group(1)).get("comments", [])
    except json.JSONDecodeError as exc:
        print(f"warning: couldn't parse the comments JSON ({exc}); posting the summary only", file=sys.stderr)
        comments = []
    markdown = (text[: last.start()] + text[last.end():]).strip()
    return markdown, [c for c in comments if isinstance(c, dict)]


def summary_body(markdown: str, unplaced: list[dict], placed: int, model: str, sha: str) -> str:
    """Keep the header, verdict, summary, Verified and Not verified; inline comments carry the rest."""
    sections = re.split(r"(?m)^### ", markdown)
    head, rest = sections[0].strip(), {s.split("\n", 1)[0].strip(): s for s in sections[1:]}
    parts = [head, ""]
    parts.append(f"_{placed} comment(s) inline below._" if placed else "_No inline comments._")
    if unplaced:
        parts += ["", "### Comments on lines outside the diff"]
        for c in unplaced:
            tag = SEVERITY.get(c.get("severity", ""), "💬 **Suggestion**")
            parts.append(f"- {tag} `{c.get('path')}:{c.get('line')}`: {c.get('body', '').strip()}")
    for name in ("Verified", "Not verified"):
        if name in rest:
            parts += ["", "### " + rest[name].strip()]
    parts += ["", "---", f"_🤖 Automated review by the `pr-reviewer` Omnigent agent ({model}) at `{sha[:7]}`. "
              "It comments only; a human decides whether to merge._"]
    return "\n".join(parts)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("review"); ap.add_argument("diff")
    ap.add_argument("--pr", required=True); ap.add_argument("--sha", required=True)
    ap.add_argument("--repo", default=None); ap.add_argument("--model", default="pr-reviewer")
    ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args()

    markdown, comments = split_review(open(a.review, encoding="utf-8").read())
    visible = diff_lines(open(a.diff, encoding="utf-8").read())

    inline, unplaced = [], []
    for c in comments:
        path, line = str(c.get("path", "")).lstrip("./"), c.get("line")
        if isinstance(line, int) and line in visible.get(path, set()):
            tag = SEVERITY.get(c.get("severity", ""), "💬 **Suggestion**")
            inline.append({"path": path, "line": line, "side": "RIGHT", "body": f"{tag}: {c.get('body', '').strip()}"})
        else:
            unplaced.append(c)

    payload = {"commit_id": a.sha, "event": "COMMENT",
               "body": summary_body(markdown, unplaced, len(inline), a.model, a.sha), "comments": inline}

    print(f"→ {len(inline)} inline comment(s), {len(unplaced)} on lines outside the diff (moved to the summary)", file=sys.stderr)
    if a.dry_run:
        print(json.dumps(payload, indent=2, ensure_ascii=False))
        return 0
    repo = a.repo or subprocess.run(["gh", "repo", "view", "--json", "nameWithOwner", "-q", ".nameWithOwner"],
                                    check=True, capture_output=True, text=True).stdout.strip()
    res = subprocess.run(["gh", "api", f"repos/{repo}/pulls/{a.pr}/reviews", "--method", "POST", "--input", "-",
                          "-q", ".html_url"], input=json.dumps(payload), capture_output=True, text=True)
    if res.returncode != 0:
        print(f"error: GitHub rejected the review:\n{res.stderr or res.stdout}", file=sys.stderr)
        return 1
    print(f"→ posted: {res.stdout.strip()}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
