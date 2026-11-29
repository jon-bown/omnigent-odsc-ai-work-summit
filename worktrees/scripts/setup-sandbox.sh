#!/usr/bin/env bash
# setup-sandbox.sh — build a throwaway practice repo for the worktrees labs.
#
# Creates a tiny Python project with three open "issues" so you can practice
# giving each issue its own worktree without touching a real codebase.
#
# Usage:
#   ./setup-sandbox.sh [--force] [--with-origin] [TARGET_DIR]
#
# Default TARGET_DIR is ~/odsc-worktrees-sandbox. Re-running with --force
# deletes and rebuilds it.
#
# --with-origin also creates TARGET_DIR/origin.git, a bare repository on your
# own disk, and sets it as the sandbox's `origin`. Pushes are then real (so
# push-approval policies have something to gate) but can never reach GitHub
# or any other machine. Modules 3 and 4 use it.

set -euo pipefail

FORCE=0; ORIGIN=0
while [[ "${1:-}" == --* ]]; do
  case "$1" in
    --force)       FORCE=1 ;;
    --with-origin) ORIGIN=1 ;;
    *) echo "unknown option: $1 (expected --force or --with-origin)" >&2; exit 2 ;;
  esac
  shift
done
TARGET="${1:-$HOME/odsc-worktrees-sandbox}"
REPO="$TARGET/shop-api"

if [[ -e "$TARGET" ]]; then
  if [[ $FORCE -eq 1 ]]; then
    echo "Removing existing sandbox at $TARGET"
    rm -rf "$TARGET"
  else
    echo "Sandbox already exists at $TARGET"
    echo "Re-run with --force to rebuild it:  $0 --force${ORIGIN:+ }$([[ $ORIGIN -eq 1 ]] && echo --with-origin) ${1:-}"
    exit 1
  fi
fi

mkdir -p "$REPO"
cd "$REPO"

git init -q -b main
# Local identity so the sandbox works even on machines without global git config.
git config user.name  "${GIT_AUTHOR_NAME:-Workshop Attendee}"
git config user.email "${GIT_AUTHOR_EMAIL:-attendee@example.com}"

mkdir -p shop tests issues

cat > shop/__init__.py <<'EOF'
EOF

cat > shop/cart.py <<'EOF'
"""A deliberately small shopping cart used in the ODSC worktrees labs."""


class Cart:
    def __init__(self):
        self.items = {}  # sku -> (unit_price, qty)

    def add(self, sku, unit_price, qty=1):
        price, current = self.items.get(sku, (unit_price, 0))
        self.items[sku] = (price, current + qty)

    def remove(self, sku):
        self.items.pop(sku, None)

    def subtotal(self):
        return sum(price * qty for price, qty in self.items.values())

    def total(self):
        # TODO(issue-2): apply discount codes
        return self.subtotal()
EOF

cat > shop/format.py <<'EOF'
def money(amount):
    # TODO(issue-3): this rounds incorrectly and ignores currency
    return "$" + str(round(amount, 1))
EOF

cat > tests/test_cart.py <<'EOF'
from shop.cart import Cart


def test_add_and_subtotal():
    c = Cart()
    c.add("apple", 0.5, 4)
    c.add("pear", 1.25)
    assert c.subtotal() == 3.25
EOF

cat > issues/001-negative-quantity.md <<'EOF'
# Issue 1: Cart accepts negative and zero quantities

`Cart.add("apple", 0.5, -3)` silently reduces the quantity and can drive it
below zero.

**Acceptance criteria**
- `add()` raises `ValueError` for `qty <= 0` or `unit_price < 0`.
- Tests cover both cases.

Files likely touched: `shop/cart.py`, `tests/test_cart.py`
EOF

cat > issues/002-discount-codes.md <<'EOF'
# Issue 2: Support percentage discount codes

Add `Cart.apply_code(code)` with a small in-memory table, e.g.
`{"ODSC10": 0.10, "NYC25": 0.25}`. `total()` should reflect the discount.

**Acceptance criteria**
- Unknown codes raise `KeyError`.
- Only one code may be active at a time.
- Tests cover a valid code, an invalid code, and replacing a code.

Files likely touched: `shop/cart.py`, `tests/test_cart.py`
EOF

cat > issues/003-money-formatting.md <<'EOF'
# Issue 3: Fix money formatting

`money(3.25)` returns `"$3.2"`. It should return `"$3.25"`, always show two
decimals, and use thousands separators (`"$1,234.50"`).

**Acceptance criteria**
- New `tests/test_format.py` covering rounding, separators, and zero.

Files likely touched: `shop/format.py`, `tests/test_format.py`
EOF

cat > README.md <<'EOF'
# shop-api (ODSC worktrees sandbox)

A throwaway repo for practicing git worktrees with parallel coding agents.
Open issues live in `issues/`. Run tests with `python3 -m pytest -q`.
EOF

cat > .gitignore <<'EOF'
__pycache__/
.pytest_cache/
.venv/
.env
EOF

# An untracked, git-ignored file that real projects always have.
# Lab 2 shows that new worktrees do NOT get a copy of this.
echo "API_KEY=sandbox-not-a-real-key" > .env

git add -A
git commit -q -m "Initial shop-api skeleton with three open issues"

if [[ $ORIGIN -eq 1 ]]; then
  git init -q --bare -b main "$TARGET/origin.git"
  git remote add origin "$TARGET/origin.git"
  git push -q -u origin main
  echo "origin: $TARGET/origin.git (a local bare repo: pushes stay on this machine)"
fi

echo
echo "✅ Sandbox ready at: $REPO"
echo
git -C "$REPO" log --oneline
echo
git -C "$REPO" worktree list
echo
echo "Next: open worktrees/labs/01-first-worktree.md"
