#!/usr/bin/env bash
# Offline test for bees-review-worktree: a failing command over the worktree still removes it and
# passes its exit code through.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$here/../scripts/bees-review-worktree"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }

repo="$TMP/repo"
git init -q "$repo" && git -C "$repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
"$SCRIPT" "$repo" HEAD sh -c 'echo "$1" > "$2"; test -d "$1/.git" || test -f "$1/.git"; exit 3' _ {} "$TMP/seen"
code=$?
seen=$(cat "$TMP/seen")
[ "$code" = 3 ] && ok "passes the command's exit code" || bad "exit code: want 3 got $code"
[ ! -e "$seen" ] && ok "removes the worktree dir" || bad "worktree dir left: $seen"
[ "$(git -C "$repo" worktree list | wc -l | tr -d ' ')" = 1 ] && ok "prunes the worktree" || bad "worktree still listed"

"$SCRIPT" --key u1 "$repo" HEAD sh -c 'echo "$1" > "$2"' _ {} "$TMP/k1"
"$SCRIPT" --key u1 "$repo" HEAD sh -c 'echo "$1" > "$2"' _ {} "$TMP/k2"
[ -s "$TMP/k1" ] && [ "$(cat "$TMP/k1")" = "$(cat "$TMP/k2")" ] && [ ! -e "$(cat "$TMP/k1")" ] &&
  ok "--key reuses one path across rounds" || bad "--key paths: $(cat "$TMP/k1" "$TMP/k2")"
exit $fail
