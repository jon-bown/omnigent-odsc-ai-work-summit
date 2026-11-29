#!/usr/bin/env bash
# seed-agent-branches.sh — give the sandbox three finished "agent" branches.
#
# Module 4 reviews and merges the work agents did in Module 3. Agents don't
# always finish, and in a live workshop people arrive at Module 4 in different
# states. This script makes the starting point the same for everyone: one
# worktree and one branch per issue, each with a known-good, tested fix,
# exactly the layout Module 1's wt-new.sh creates.
#
# Issues 1 and 2 both change shop/cart.py and tests/test_cart.py, so merging
# both produces a real conflict to resolve. That's on purpose.
#
# Usage (from anywhere):
#   seed-agent-branches.sh [--push] [SANDBOX_REPO]
#     SANDBOX_REPO  default: ~/odsc-worktrees-sandbox/shop-api
#     --push        also push each branch to `origin` (needs setup-sandbox.sh --with-origin)
#
# Safe to re-run: branches that already exist are left alone.

set -euo pipefail

PUSH=0
[[ "${1:-}" == "--push" ]] && { PUSH=1; shift; }
REPO="${1:-$HOME/odsc-worktrees-sandbox/shop-api}"
[[ -d "$REPO/.git" ]] || { echo "error: no sandbox repo at $REPO (run setup-sandbox.sh first)" >&2; exit 2; }
WT_ROOT="$(dirname "$REPO")/$(basename "$REPO")-worktrees"

seed() {   # seed <branch> <commit message> <python that edits files in cwd>
  local branch="$1" msg="$2" edit="$3" dir
  dir="$WT_ROOT/${branch//\//-}"
  if git -C "$REPO" show-ref --verify --quiet "refs/heads/$branch"; then
    echo "skip   $branch (already exists)"
    return
  fi
  git -C "$REPO" worktree add -q -b "$branch" "$dir" main
  (cd "$dir" && python3 -c "$edit" && git add -A && git commit -q -m "$msg")
  if (cd "$dir" && python3 -m pytest -q >/dev/null 2>&1); then tests="tests pass"; else tests="TESTS FAIL"; fi
  [[ $PUSH -eq 1 ]] && git -C "$dir" push -q -u origin "$branch"
  echo "seeded $branch  $(git -C "$dir" log --oneline -1)  ($tests)"
}

seed agent/issue-1-negative-qty "Issue 1: reject non-positive quantities and negative prices" '
p = "shop/cart.py"; s = open(p).read()
s = s.replace("""    def add(self, sku, unit_price, qty=1):
""", """    def add(self, sku, unit_price, qty=1):
        if qty <= 0:
            raise ValueError("qty must be positive")
        if unit_price < 0:
            raise ValueError("unit_price must be non-negative")
""")
open(p, "w").write(s)
t = "tests/test_cart.py"
open(t, "a").write("""

def test_add_rejects_non_positive_qty():
    import pytest
    with pytest.raises(ValueError):
        Cart().add("apple", 0.5, 0)
    with pytest.raises(ValueError):
        Cart().add("apple", 0.5, -3)


def test_add_rejects_negative_price():
    import pytest
    with pytest.raises(ValueError):
        Cart().add("apple", -1, 1)
""")
'

seed agent/issue-2-discounts "Issue 2: support percentage discount codes" '
p = "shop/cart.py"; s = open(p).read()
s = s.replace("""class Cart:
    def __init__(self):
        self.items = {}  # sku -> (unit_price, qty)
""", """DISCOUNT_CODES = {"ODSC10": 0.10, "NYC25": 0.25}


class Cart:
    def __init__(self):
        self.items = {}  # sku -> (unit_price, qty)
        self.code = None
""")
s = s.replace("""    def total(self):
        # TODO(issue-2): apply discount codes
        return self.subtotal()
""", """    def apply_code(self, code):
        if code not in DISCOUNT_CODES:
            raise KeyError(code)
        self.code = code  # only one code at a time: a new code replaces the old one

    def total(self):
        rate = DISCOUNT_CODES.get(self.code, 0.0)
        return round(self.subtotal() * (1 - rate), 2)
""")
open(p, "w").write(s)
t = "tests/test_cart.py"
open(t, "a").write("""

def test_valid_code_discounts_total():
    c = Cart(); c.add("pear", 10.0); c.apply_code("ODSC10")
    assert c.total() == 9.0


def test_unknown_code_raises():
    import pytest
    with pytest.raises(KeyError):
        Cart().apply_code("NOPE")


def test_new_code_replaces_old():
    c = Cart(); c.add("pear", 10.0); c.apply_code("ODSC10"); c.apply_code("NYC25")
    assert c.total() == 7.5
""")
'

seed agent/issue-3-money "Issue 3: format money with two decimals and thousands separators" '
open("shop/format.py", "w").write("""from decimal import Decimal, ROUND_HALF_UP


def money(amount):
    \"\"\"Format an amount as dollars: two decimals, thousands separators, halves round up.\"\"\"
    cents = Decimal(str(amount)).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
    sign = "-" if cents < 0 else ""
    return f"{sign}${abs(cents):,.2f}"
""")
open("tests/test_format.py", "w").write("""from shop.format import money


def test_two_decimals():
    assert money(3.25) == "$3.25"
    assert money(3.2) == "$3.20"


def test_rounding_half_up():
    assert money(2.675) == "$2.68"
    assert money(3.254) == "$3.25"
    assert money(999.995) == "$1,000.00"


def test_thousands_separator():
    assert money(1234.5) == "$1,234.50"


def test_negative_amounts():
    assert money(-5) == "-$5.00"
    assert money(-0.001) == "$0.00"


def test_zero():
    assert money(0) == "$0.00"
""")
'

echo
git -C "$REPO" worktree list
