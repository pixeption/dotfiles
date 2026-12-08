#!/usr/bin/env bash
# Offline test for bees-land on real lane worktrees: it rebases a lane onto main and squashes it into
# one commit there, keeps the checkout's staged and unstaged edits, detaches the lane at the squash,
# and on a conflict, a refused update or a concurrent switch changes nothing it should not.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$here/../scripts/bees-land"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

repo="$TMP/repo"
git init -q -b main "$repo"
g() { git -C "$repo" "$@"; }
commit() { echo "$3" > "$1/$2"; git -C "$1" add "$2"; git -C "$1" commit -q -m "$2"; }
lane() { git -C "$repo" worktree add -q -b "$1" "$TMP/$1" main; }
commit "$repo" base.txt base; commit "$repo" dirty.txt clean; mkdir "$repo/a"; commit "$repo" a/b b
src="$TMP/sub.git"; git init -q --bare "$src"; rev() { git -C "$src" commit-tree "$(git -C "$src" mktree </dev/null)" -m "$1"; }
rev1=$(rev 1); rev2=$(rev 2); mkdir "$repo/sub"; g config -f .gitmodules submodule.sub.path sub; g config -f .gitmodules submodule.sub.url "$src"
g update-index --add --cacheinfo "160000,$rev1,sub"; g add .gitmodules; g commit -q -m sub
git init -q --bare "$TMP/origin.git"; g remote add origin "$TMP/origin.git"; g push -q origin main
lane fix; commit "$TMP/fix" a.txt a; commit "$TMP/fix" b.txt b
lane one; commit "$TMP/one" c.txt c
lane clash; commit "$TMP/clash" base.txt theirs; clash=$(git -C "$TMP/clash" rev-parse HEAD)
lane refused; commit "$TMP/refused" d.txt d; refused=$(git -C "$TMP/refused" rev-parse HEAD)
lane switch; commit "$TMP/switch" e.txt e
lane flat; git -C "$TMP/flat" rm -q a/b; commit "$TMP/flat" a a
lane bump; git -C "$TMP/bump" update-index --cacheinfo "160000,$rev2,sub"; git -C "$TMP/bump" commit -q -m bump
commit "$repo" base.txt ours
echo staged > "$repo/dirty.txt"; g add dirty.txt; echo unstaged > "$repo/dirty.txt"
edits_kept() { [ "$(g show HEAD:dirty.txt)" = clean ] && [ "$(g show :dirty.txt)" = staged ] && [ "$(cat "$repo/dirty.txt")" = unstaged ]; }
detached_at() { ! git -C "$1" symbolic-ref -q HEAD >/dev/null && [ "$(git -C "$1" rev-parse HEAD)" = "$(g rev-parse HEAD)" ]; }
origin_main() { git -C "$TMP/origin.git" rev-parse main; }

head=$(g rev-parse HEAD)
"$SCRIPT" "$repo" "$TMP/fix" --push "land fix" >/dev/null 2>"$TMP/fix.err" && [ "$(g rev-parse HEAD^)" = "$head" ] &&
  [ "$(g show HEAD:a.txt)" = a ] && [ "$(g show HEAD:b.txt)" = b ] && [ "$(g log -1 --format=%s)" = "land fix" ] &&
  edits_kept && [ "$(origin_main)" = "$(g rev-parse HEAD)" ] &&
  ok "squashes a two-commit lane onto main, keeps staged and unstaged edits, pushes" || bad "two-commit: $(cat "$TMP/fix.err")"
"$SCRIPT" "$repo" "$TMP/one" >/dev/null 2>"$TMP/one.err" && [ "$(g show HEAD:c.txt)" = c ] && [ "$(g log -1 --format=%s)" = c.txt ] &&
  edits_kept && ok "lands a single-commit lane with its own message" || bad "single-commit: $(cat "$TMP/one.err")"
detached_at "$TMP/one" && ok "the landed lane is detached at the squash" || bad "lane not detached at the squash"
"$SCRIPT" "$repo" "$TMP/flat" >/dev/null 2>"$TMP/flat.err" && [ "$(g show HEAD:a)" = a ] && [ "$(cat "$repo/a")" = a ] && edits_kept &&
  ok "lands a lane that replaces a tracked directory with a file" || bad "dir to file: $(cat "$TMP/flat.err")"
"$SCRIPT" "$repo" "$TMP/bump" >/dev/null 2>"$TMP/bump.err" && [ "$(g rev-parse HEAD:sub)" = "$rev2" ] && [ "$(g rev-parse :sub)" = "$rev2" ] &&
  edits_kept && ok "lands a revision bump of an uninitialized submodule" || bad "submodule bump: $(cat "$TMP/bump.err")"

head=$(g rev-parse HEAD)
"$SCRIPT" "$repo" "$TMP/clash" >/dev/null 2>"$TMP/clash.err"; code=$?
[ "$code" = 2 ] && grep -q "base.txt" "$TMP/clash.err" && [ "$(g rev-parse HEAD)" = "$head" ] &&
  [ "$(git -C "$TMP/clash" rev-parse HEAD)" = "$clash" ] && [ -z "$(git -C "$TMP/clash" status --porcelain)" ] &&
  ok "a conflict names the path and leaves both tips unchanged" || bad "conflict: code $code $(cat "$TMP/clash.err")"

hooks="$repo/.git/hooks"
cat > "$hooks/reference-transaction" <<EOF
#!/bin/sh
wait_for() { i=0; while [ ! -e "\$1" ] && [ \$i -lt 100 ]; do sleep 0.1; i=\$((i+1)); done; }
mode=\$(cat "$TMP/mode" 2>/dev/null) || exit 0
input=\$(cat)
case "\$1:\$mode" in
  prepared:refuse) echo "\$input" | grep -q ' refs/heads/main\$' && { rm "$TMP/mode"; exit 1; } ;;
  preparing:pause) echo "\$input" | grep -q ' HEAD\$' && { echo release > "$TMP/mode"; touch "$TMP/paused"; wait_for "$TMP/go"; } ;;
  preparing:release) echo "\$input" | grep -q ' refs/heads/main\$' && { rm "$TMP/mode"; touch "$TMP/go"; wait_for "$TMP/switch.done"; } ;;
esac
exit 0
EOF
printf '#!/bin/sh\ntouch "%s/push-attempted"\n' "$TMP" > "$hooks/pre-push"
chmod +x "$hooks/reference-transaction" "$hooks/pre-push"

echo refuse > "$TMP/mode"; pushed=$(origin_main)
"$SCRIPT" "$repo" "$TMP/refused" --push >/dev/null 2>"$TMP/refused.err"; code=$?
[ "$code" = 2 ] && [ "$(g rev-parse HEAD)" = "$head" ] && edits_kept && [ "$(g status --porcelain)" = "MM dirty.txt" ] &&
  [ "$(git -C "$TMP/refused" rev-parse HEAD)" = "$refused" ] && [ "$(origin_main)" = "$pushed" ] && [ ! -e "$TMP/push-attempted" ] &&
  ok "a refused update changes no ref, edit or lane tip and does not push" || bad "refused: code $code $(cat "$TMP/refused.err")"

g branch other; echo pause > "$TMP/mode"
{ g switch -q other >"$TMP/switch.out" 2>&1 || echo refused >>"$TMP/switch.out"; touch "$TMP/switch.done"; } &
i=0; while [ ! -e "$TMP/paused" ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i+1)); done
"$SCRIPT" "$repo" "$TMP/switch" >/dev/null 2>"$TMP/switch.err"; code=$?; wait
[ "$code" = 0 ] && grep -q refused "$TMP/switch.out" &&
  [ "$(g symbolic-ref --short HEAD)" = main ] && [ "$(g rev-parse other)" = "$head" ] && [ "$(g show HEAD:e.txt)" = e ] &&
  edits_kept && detached_at "$TMP/switch" &&
  ok "a switch paused before it moves HEAD is refused while landing holds the checkout" || bad "switch: code $code $(cat "$TMP/switch.err" "$TMP/switch.out" 2>/dev/null)"
exit $fail
