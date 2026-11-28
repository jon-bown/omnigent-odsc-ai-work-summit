#!/usr/bin/env bash
# omni-python.sh — print the path of the Python interpreter Omnigent is installed in.
#
# The workshop's helper scripts import Omnigent's own loader and policies, so
# they need the Python inside Omnigent's install (uv tool, pipx, Homebrew, or a
# virtualenv), which is usually not the `python3` on your PATH. This finds it
# from the `omnigent` command itself, wherever that was installed:
#
#   - follows symlinks without `realpath` (missing on macOS before 13)
#   - reads the entry point's first line: `#!/abs/python`,
#     `#!/usr/bin/env python3`, or the `#!/bin/sh` wrapper installers write
#     when the path contains spaces
#   - checks that the interpreter can actually `import omnigent`
#
# Usage:
#   OMNI_PY="$(omni-python.sh)" && "$OMNI_PY" -I -c 'import omnigent; print(omnigent.__file__)'

set -euo pipefail

fail() { echo "error: $*" >&2; exit 2; }

bin="$(command -v omnigent || true)"
[[ -n "$bin" ]] || fail "omnigent is not on PATH. See omnigent/labs/01-install-and-setup.md"

# Resolve symlinks, one hop at a time (portable: plain `readlink`, no -f).
hops=0
while [[ -L "$bin" ]]; do
  target="$(readlink "$bin")"
  [[ "$target" == /* ]] || target="$(cd "$(dirname "$bin")" && pwd)/$target"
  bin="$target"
  (( ++hops < 40 )) || fail "too many symlinks resolving $(command -v omnigent)"
done

first="$(head -n 1 "$bin")"
py=""
case "$first" in
  "#!/bin/sh"*|"#!/usr/bin/env sh"*)
    # pip/uv style for paths with spaces:   '''exec' '/path with spaces/python' "$0" "$@"
    py="$(sed -n "s/^'''exec' '\\(.*\\)' \"\$0\" \"\$@\".*/\\1/p" "$bin" | head -n 1)" ;;
  "#!/usr/bin/env "*)
    py="$(command -v "$(awk '{print $2}' <<<"$first")" || true)" ;;
  "#!"*)
    py="${first#\#!}"; py="${py%% *}" ;;
esac
[[ -n "$py" && -x "$py" ]] || fail "couldn't find the Python interpreter for $bin (first line: $first)"

"$py" -I -c 'import omnigent' 2>/dev/null \
  || fail "$py can't import omnigent; is this the right install? Try: omnigent --version"
echo "$py"
