#!/usr/bin/env bash
# Offline test for bees-land-dirty: it lands every commit of a branch not yet on main, keeps the
# checkout's uncommitted edits, and refuses a real conflict with the rebase hint.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$here/../scripts/bees-land-dirty"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

repo="$TMP/repo"
git init -q -b main "$repo"
g() { git -C "$repo" "$@"; }
commit() { echo "$2" > "$repo/$1"; g add "$1"; g commit -q -m "$1"; }
commit base.txt base; commit dirty.txt clean
g checkout -q -b fix; commit a.txt a; commit b.txt b; two=$(g rev-parse HEAD)
g checkout -q -b one main; commit c.txt c; one=$(g rev-parse HEAD)
g checkout -q -b clash main; commit base.txt theirs; clash=$(g rev-parse HEAD)
g checkout -q main; commit base.txt ours
echo edited > "$repo/dirty.txt"

"$SCRIPT" "$repo" "$two" >/dev/null 2>"$TMP/two.err" && [ "$(g show HEAD:a.txt)" = a ] && [ "$(g show HEAD:b.txt)" = b ] && [ "$(cat "$repo/dirty.txt")" = edited ] &&
  ok "lands both commits of a two-commit branch" || bad "two-commit: $(cat "$TMP/two.err")"
"$SCRIPT" "$repo" "$one" >/dev/null 2>"$TMP/one.err" && [ "$(g show HEAD:c.txt)" = c ] &&
  ok "lands a single-commit branch" || bad "single-commit: $(cat "$TMP/one.err")"
head=$(g rev-parse HEAD)
"$SCRIPT" "$repo" "$clash" >/dev/null 2>"$TMP/clash.err"; code=$?
[ "$code" = 2 ] && grep -q "rebase it first" "$TMP/clash.err" && [ "$(g rev-parse HEAD)" = "$head" ] &&
  ok "refuses a real conflict with the rebase hint" || bad "conflict: code $code $(cat "$TMP/clash.err")"

repo="$TMP/fold"
git init -q -b main "$repo"
mkdir -p "$repo/docs"; commit docs/p.md plan
commit dirty.txt clean
g checkout -q -b lane; commit x.txt x; lane=$(g rev-parse HEAD)
g checkout -q -b overlap main; commit docs/p.log.md lane-log; overlap=$(g rev-parse HEAD)
g checkout -q main
echo planned > "$repo/docs/p.md"; echo logged > "$repo/docs/p.log.md"
echo staged > "$repo/dirty.txt"; g add dirty.txt; echo unstaged > "$repo/dirty.txt"
head=$(g rev-parse HEAD)
"$SCRIPT" "$repo" "$overlap" --fold-plan docs/p.md >/dev/null 2>"$TMP/overlap.err"; code=$?
[ "$code" = 2 ] && grep -q "bookkeeping" "$TMP/overlap.err" && [ "$(g rev-parse HEAD)" = "$head" ] &&
  ok "fold refuses a lane edit to the plan's files before HEAD moves" || bad "fold overlap: code $code $(cat "$TMP/overlap.err")"
"$SCRIPT" "$repo" "$lane" --fold-plan "$repo/docs/p.md" >/dev/null 2>"$TMP/fold.err" &&
  [ "$(g show HEAD:x.txt)" = x ] && [ "$(g show HEAD:docs/p.md)" = planned ] && [ "$(g show HEAD:docs/p.log.md)" = logged ] &&
  [ "$(g show HEAD:dirty.txt)" = clean ] && [ "$(g show :dirty.txt)" = staged ] && [ "$(cat "$repo/dirty.txt")" = unstaged ] &&
  [ -z "$(g status --porcelain -- docs)" ] &&
  ok "fold commits the plan's files and keeps unrelated staged and unstaged edits" || bad "fold: $(cat "$TMP/fold.err")"
exit $fail
