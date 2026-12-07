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

"$SCRIPT" "$repo" "$two" >/dev/null 2>"$TMP/two.err" && [ -f "$repo/a.txt" ] && [ -f "$repo/b.txt" ] &&
  ok "lands both commits of a two-commit branch" || bad "two-commit: $(cat "$TMP/two.err")"
"$SCRIPT" "$repo" "$one" >/dev/null 2>"$TMP/one.err" && [ "$(g show HEAD:c.txt)" = c ] &&
  ok "lands a single-commit branch" || bad "single-commit: $(cat "$TMP/one.err")"
[ "$(cat "$repo/dirty.txt")" = edited ] && ok "keeps uncommitted edits" || bad "uncommitted edit lost"
head=$(g rev-parse HEAD)
"$SCRIPT" "$repo" "$clash" >/dev/null 2>"$TMP/clash.err"; code=$?
[ "$code" = 2 ] && grep -q "rebase it first" "$TMP/clash.err" && [ "$(g rev-parse HEAD)" = "$head" ] &&
  ok "refuses a real conflict with the rebase hint" || bad "conflict: code $code $(cat "$TMP/clash.err")"
exit $fail
