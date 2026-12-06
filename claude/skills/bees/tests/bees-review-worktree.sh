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
nested() { "$SCRIPT" --key tb3/STEP-03 "$repo" HEAD "$SCRIPT" --key "$1" "$repo" HEAD true 2>/dev/null; }
nested tb2/STEP-03 && ok "two plans' same item review at once" || bad "tb2/STEP-03 collided with tb3/STEP-03"
nested tb3/STEP-03; [ $? = 2 ] && ok "one plan's item stays exclusive" || bad "a second tb3/STEP-03 review ran"
pids=()
for i in $(seq 16); do "$SCRIPT" "$repo" HEAD sleep "0.$i" 2>"$TMP/par$i.err" & pids+=($!); done
par=0; for p in "${pids[@]}"; do wait "$p" || par=1; done
[ "$par" = 0 ] && [ "$(git -C "$repo" worktree list | wc -l | tr -d ' ')" = 1 ] &&
  ok "parallel launches into one repo" || bad "parallel launch: $(cat "$TMP"/par*.err)"

lock="$repo/.git/bees-review.lock"
sh -c 'exit 0' & dead=$!; wait "$dead"
mkdir "$lock" && echo "$dead" > "$lock/pid"
"$SCRIPT" "$repo" HEAD true 2>"$TMP/dead.err" && [ ! -e "$lock" ] &&
  ok "reclaims a dead holder's lock" || bad "dead holder: $(cat "$TMP/dead.err")"
BEES_REVIEW_LOCK_WAIT=1 "$SCRIPT" "$repo" HEAD sh -c 'mkdir "$1" && echo "$2" > "$1/pid"' _ "$lock" $$ 2>"$TMP/live.err"
code=$?
[ "$code" = 1 ] && [ "$(wc -l < "$TMP/live.err" | tr -d ' ')" = 1 ] && grep -q "bees-review.lock within 1s; held by pid $$" "$TMP/live.err" &&
  ok "cleanup gives up on a live holder with one line" || bad "live holder: $(cat "$TMP/live.err")"
rm -rf "$lock"
exit $fail
