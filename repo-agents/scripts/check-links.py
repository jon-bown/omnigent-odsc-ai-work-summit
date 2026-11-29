#!/usr/bin/env python3
"""check-links.py — find broken relative links and #anchors in Markdown files.

Usage:
    python3 repo-agents/scripts/check-links.py [ROOT]     (default: current directory)

Checks every *.md under ROOT (skipping dot-directories such as .git,
.worktrees, .polly): each relative link must point at an existing file or
directory, and each #anchor into a Markdown file must match a heading there
(GitHub's slug rules). External links (http, https, mailto) are not fetched.
Exits 1 if anything is broken.
"""
import re
import sys
from pathlib import Path

LINK = re.compile(r"\]\(([^)#\s]*)(?:#([^)\s]*))?\)")
HEADING = re.compile(r"^#{1,6} (.+)$", re.M)
FENCE = re.compile(r"^```.*?^```", re.M | re.S)


def slug(heading: str) -> str:
    return re.sub(r"[^a-z0-9_ -]", "", heading.strip().lower()).replace(" ", "-")   # GitHub keeps _ and -


def markdown_files(root: Path):
    for path in sorted(root.rglob("*.md")):
        if any(part.startswith(".") for part in path.relative_to(root).parts[:-1]):
            continue
        yield path


def main() -> int:
    root = Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
    broken = checked = 0
    for md in markdown_files(root):
        text = FENCE.sub("", md.read_text(encoding="utf-8"))  # ignore links inside code blocks
        for target, anchor in LINK.findall(text):
            if target.startswith(("http://", "https://", "mailto:")):
                continue
            checked += 1
            dest = (md.parent / target) if target else md
            rel = md.relative_to(root)
            if not dest.exists():
                broken += 1
                print(f"BROKEN  {rel}: {target}")
                continue
            if anchor and dest.is_file() and dest.suffix == ".md":
                heads = {slug(h) for h in HEADING.findall(FENCE.sub("", dest.read_text(encoding="utf-8")))}
                if anchor not in heads:
                    broken += 1
                    print(f"ANCHOR  {rel}: {target}#{anchor}")
    print(f"{checked} relative links checked, {broken} broken")
    return 1 if broken else 0


if __name__ == "__main__":
    sys.exit(main())
