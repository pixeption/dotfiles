#!/usr/bin/env bash
# bees-round over two fixture repos, each with a Markdown plan and clean lanes, and an entry context
# on the real work tool (fixtures/tool-home.sh): start under each repo's context uses that context's
# values and keeps the output contract, and a refused or failed start leaves the lane, branch and
# claim as the contract says; review and recheck over a stub codex-round brief and name the right
# rounds; a plan context never calls the tool. Everything lives in a throwaway directory.
# Run a subset by naming sections: bees-round.sh [start] [review] [entry]; none runs all three.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
ROUND="$here/../scripts/bees-round"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
export BEES_ROUND_HOME="$TMP/rounds" TMPDIR="$TMP" WORK_ACTOR=bees-test
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
check() { if eval "$2"; then ok "$1"; else bad "$1: $3"; fi; }
sections=" ${*:-start review entry} "
want() { [[ $sections == *" $1 "* ]]; }
for s in $sections; do [[ " start review entry " == *" $s "* ]] || { echo "unknown section $s; use start, review or entry" >&2; exit 2; }; done
if want start; then
mkdir "$TMP/nopy" && for c in dirname mkdir tail rm env; do ln -s "$(command -v $c)" "$TMP/nopy/$c"; done
out=$(PATH="$TMP/nopy" "$BASH" "$ROUND" reviews a:U-02:HEAD 2>&1); code=$?
check reviews-without-python3-names-it-and-keeps-a-log '[ $code == 127 ] && [ "$out" == "bees-round: reviews failed (exit 127): missing dependency python3; install python3; log $BEES_ROUND_HOME/failed/reviews.log" ] && [ -f "$BEES_ROUND_HOME/failed/reviews.log" ]' "exit $code: $out"
fi
. "$here/fixtures/tool-home.sh"

work() { (cd "$1" && shift && "$here/../scripts/work" "$@"); }
fixture() { # fixture <repo> <plan>: a repo whose plan doc $TMP/<plan>.md has items U-01..U-04, with clean lanes lane-1..3
  local doc="$TMP/$2.md" i
  git init -q -b main "$1" && git -C "$1" commit -q --allow-empty -m init && echo .claude/ >> "$1/.git/info/exclude"
  printf '# Plan\n' > "$doc"
  for i in 1 2 3 4; do printf '\n### U-0%s · item %s\n\nSECTION-U-0%s\n' $i $i $i >> "$doc"; done
  for i in 1 2 3; do git -C "$1" worktree add -q --detach "$1/.claude/worktrees/lane-$i"; done
}
claim() { work "$1" show "$2" --json | python3 -c 'import json,sys; print(json.load(sys.stdin).get("claim"))'; }
snapshot() { # snapshot <repo> <plan> <item> <lane>: the lane HEAD and the item branch
  echo "$(git -C "$1/.claude/worktrees/$4" rev-parse HEAD) $(git -C "$1" rev-parse -q --verify "refs/heads/b${2#p}/$3")"
}
failure() { printf 'bees-round: %s failed (exit %s): %s; log %s' "$1" "$2" "$({ grep -m 1 -E '^[a-z][a-z0-9._-]*: ' "$3" || tail -n 1 "$3"; } | head -n 1)" "$3"; }

for p in a b; do
  repo="$TMP/repo-$p"; fixture "$repo" "p$p"; register "$repo"
  out=$("$ROUND" new "$p" --work-repo "$repo" --plan "$TMP/p$p.md" --branch "b$p" --out "$TMP/out-$p"); code=$?
  check "new-$p" '[ $code == 0 ] && [ "$out" == "$BEES_ROUND_HOME/$p" ]' "exit $code: $out"
done
A="$TMP/repo-a"
if want start; then
for p in a b; do
  repo="$TMP/repo-$p"; lane="$repo/.claude/worktrees/lane-1"
  out=$("$ROUND" start "$p" U-01 lane-1); code=$?
  check "start-$p-prints-one-path" '[ $code == 0 ] && [ "$(wc -l <<<"$out")" -eq 1 ] && [ -f "$out" ]' "exit $code: $out"
  check "start-$p-briefs-its-context" 'grep -qF "Piece: U-01 in lane $lane on branch b$p/U-01 (already switched from main)" "$out" && grep -qF "/^### U-01 ·/" "$out" && grep -qF "/p$p.md" "$out" && [ "$(dirname "$out")" -ef "$TMP/p$p.work" ]' "$out: $(head -3 "$out" 2>/dev/null)"
  check "start-$p-switches-its-lane" '[ "$(git -C "$lane" branch --show-current)" == "b$p/U-01" ]' "lane on $(git -C "$lane" branch --show-current)"
  check "start-$p-logs-and-claims-nothing" '[ -s "$TMP/out-$p/start-U-01-r1.log" ] && [ -z "$(ls -A "$STORES/repo-$p")" ]' "no log, or a store record"
done

out=$("$ROUND" start nope U-01 lane-1); code=$?; log="$BEES_ROUND_HOME/failed/nope-start.log"
check missing-context-fails-with-log '[ $code == 2 ] && [ -f "$log" ] && [ "$out" == "$(failure start 2 "$log")" ]' "exit $code: $out"
out=$("$ROUND" start ../x U-01 lane-1 2>&1); code=$?; log="$BEES_ROUND_HOME/failed/start.log"
check invalid-context-name-fails-with-one-line-and-log '[ $code == 2 ] && [ "$out" == "$(failure start 2 "$log")" ]' "exit $code: $out"
mkdir "$BEES_ROUND_HOME/failed/blocked-start.log" || exit 1
out=$("$ROUND" start blocked U-01 lane-1 2>&1); code=$?
check unopenable-log-fails-with-one-line-naming-no-log '[ $code == 1 ] && [ "$out" == "bees-round: start failed (exit 1): cannot write a log in $BEES_ROUND_HOME/failed" ]' "exit $code: $out"
printf '\n#### U-01.1 · sub-item\n\nSECTION-U-01.1\n' >> "$TMP/pa.md"
out=$("$ROUND" start a --resume U-01.1 lane-1); code=$?
check resume-sub-item-continues-on-parent-branch '[ $code == 0 ] && grep -qF "Piece: U-01.1 in lane $A/.claude/worktrees/lane-1 on branch ba/U-01 " "$out" && [ "$(git -C "$A/.claude/worktrees/lane-1" branch --show-current)" == ba/U-01 ]' "exit $code: $out"
printf '\n#### U-01.5 · sub-item\n\nSECTION-U-01.5\n' >> "$TMP/pa.md"
git -C "$A/.claude/worktrees/lane-1" switch -q -c ba/U-01.1
out=$("$ROUND" start a --resume U-01.5 lane-1); code=$?
check resume-sub-item-continues-on-sibling-sub-item-branch '[ $code == 0 ] && grep -qF "Piece: U-01.5 in lane $A/.claude/worktrees/lane-1 on branch ba/U-01.1 " "$out" && [ "$(git -C "$A/.claude/worktrees/lane-1" branch --show-current)" == ba/U-01.1 ]' "exit $code: $out"

git -C "$A" branch ba/U-02 "$(git -C "$A" commit-tree "HEAD^{tree}" -p HEAD -m held)"
before=$(snapshot "$A" pa U-02 lane-2)
out=$("$ROUND" start a U-02 lane-2); code=$?; log="$TMP/out-a/start-U-02-r1.log"
check "refused-U-02-fails-with-log" '[ $code == 2 ] && [ "$out" == "$(failure start 2 "$log")" ] && [[ $out == *"already exists"* ]]' "exit $code: $out"
check "refused-U-02-changes-nothing" '[ "$(snapshot "$A" pa U-02 lane-2)" == "$before" ]' "before: $before"

SHIM="$TMP/shim"; mkdir -p "$SHIM"
shim() { # shim <arg> <exit>: a git on PATH that exits <exit> silently when called with <arg>
  printf '#!/bin/sh\nfor a; do [ "$a" = %s ] && exit %s; done\nexec %s "$@"\n' "$1" "$2" "$(command -v git)" > "$SHIM/git"; chmod +x "$SHIM/git"
}
refused_start() { # refused_start <label> <log> <start args…>: start exits 2 with its log line and leaves U-04 as it was
  local label=$1 log=$2 before; shift 2; before=$(snapshot "$A" pa U-04 lane-2)
  out=$(PATH="$SHIM:$PATH" timeout 20 "$ROUND" start a "$@"); code=$?
  check "$label-fails-with-log" '[ $code == 2 ] && [ "$out" == "$(failure start 2 "$log")" ]' "exit $code: $out"
  check "$label-changes-nothing" '[ "$(snapshot "$A" pa U-04 lane-2)" == "$before" ]' "before: $before"
}
git init -q -b main "$A/.claude/worktrees/foreign" && git -C "$A/.claude/worktrees/foreign" commit -q --allow-empty -m foreign
refused_start foreign-lane "$TMP/out-a/start-U-04-r1.log" U-04 foreign
grep -v '^ENTRY=' "$BEES_ROUND_HOME/a" > "$BEES_ROUND_HOME/a-old"
out=$(/bin/bash "$ROUND" start a-old U-04 foreign); code=$?
check context-without-entry-key-loads '[ $code == 2 ] && [ "$out" == "$(failure start 2 "$TMP/out-a/start-U-04-r1.log")" ]' "exit $code: $out"
refused_start trailing-round "$BEES_ROUND_HOME/failed/a-start.log" --round
refused_start round-zero "$BEES_ROUND_HOME/failed/a-start.log" --round 0 U-04 lane-2
shim status 1; refused_start failed-status "$TMP/out-a/start-U-04-r1.log" U-04 lane-2
shim switch 5
out=$(PATH="$SHIM:$PATH" "$ROUND" start a U-04 lane-2); code=$?
check failed-switch-fails-with-log '[ $code == 5 ] && [ "$out" == "$(failure start 5 "$TMP/out-a/start-U-04-r1.log")" ]' "exit $code: $out"
lane="$A/.claude/worktrees/lane-3"
out=$(printf 'Review: r.txt MAJ-01\nFixes: MAJ-01\nFilter: TestU\n' | "$ROUND" start a U-01-fix1 lane-3); code=$?
check start-fix-unit-briefs-kind-fix '[ $code == 0 ] && [[ $out == */brief-U-01-fix1-fix-r1.txt ]] && grep -qF "Fixes: MAJ-01" "$out" && [ "$(git -C "$lane" branch --show-current)" == ba/U-01-fix1 ]' "exit $code: $out"
before=$(snapshot "$A" pa U-04-fix1 lane-2)
out=$("$ROUND" start a U-04-fix1 lane-2 </dev/null); code=$?
check failed-brief-restores-lane-and-deletes-branch '[ $code != 0 ] && [ "$(snapshot "$A" pa U-04-fix1 lane-2)" == "$before" ] && [ -z "$(git -C "$A/.claude/worktrees/lane-2" branch --show-current)" ]' "exit $code: $out; before $before now $(snapshot "$A" pa U-04-fix1 lane-2)"
C="$TMP/repo-c"; mkdir -p "$C/docs" && git init -q -b main "$C" && printf plan > "$C/docs/pc.md" && git -C "$C" add docs && git -C "$C" commit -qm init
"$ROUND" new c --work-repo "$C" --plan "$C/docs/pc.md" --branch bc --out "$TMP/out-c" >/dev/null
printf 'plan2' > "$C/docs/pc.md"; printf status > "$C/docs/pc.status.md"; printf log > "$C/docs/pc.log.md"; printf x > "$C/other"; git -C "$C" add other
out=$("$ROUND" checkpoint c "owner wait"); code=$?
check checkpoint-commits-only-the-plan-files-once '[ $code == 0 ] && [ "$out" == "$(git -C "$C" rev-parse HEAD)" ] && [ "$(git -C "$C" log -1 --format=%s)" == "docs(plans): pc — checkpoint: owner wait" ] && [ "$(git -C "$C" show --format= --name-only HEAD | sort | tr "\n" " ")" == "docs/pc.log.md docs/pc.md docs/pc.status.md " ] && [ "$(git -C "$C" diff --cached --name-only)" == other ]' "exit $code: $out"
out=$("$ROUND" checkpoint c ready); code=$?
check checkpoint-with-nothing-changed-commits-nothing '[ $code == 0 ] && [ "$out" == "nothing to checkpoint" ] && [ "$(git -C "$C" rev-list --count HEAD)" == 2 ]' "exit $code: $out"
fi


CODEX="$HOME/.claude/skills/codex-implementor/scripts/codex-round"; mkdir -p "${CODEX%/*}"
cat > "$CODEX" <<'STUB'
#!/bin/sh
# codex-round stub: writes the out-file, its .log/.usage/.session and its argv (none under
# $STUB_SILENT), runs $STUB_RUN with the out-file as $1, then exits $STUB_EXIT, else $STUB_RUN's
# nonzero status
o=$(printf '%s\n' "$@" | awk 'p { print; exit } $0 == "-o" { p = 1 }') rc=${STUB_EXIT:-0}
[ -z "${STUB_SILENT:-}" ] || exit "$rc"
[ -z "${STUB_RUN:-}" ] || sh -c "$STUB_RUN" sh "$o" || rc=$?
printf '%s\n' "$@" > "$o.argv"
for f in "$o" "$o.log" "$o.usage" "$o.session"; do echo stub > "$f"; done
[ -z "${STUB_VERDICT:-}" ] || printf '%s\n' "$STUB_VERDICT" >> "$o"
echo "codex-round stub exit $rc"; exit "$rc"
STUB
chmod +x "$CODEX"
arg() { awk -v f="$2" 'p { print; exit } $0 == f { p = 1 }' "$1.argv"; }

if want review; then
for p in a b; do
  repo="$TMP/repo-$p"; o="$TMP/out-$p"; lane="$repo/.claude/worktrees/lane-1"
  if ! want start; then git -C "$lane" switch -q -c "b$p/U-01" && mkdir -p "$TMP/p$p.work" || exit 1; fi
  base=$(git -C "$lane" rev-parse HEAD); git -C "$lane" commit -q --allow-empty -m work; sha=$(git -C "$lane" rev-parse HEAD)
  note=$'first & | \\1 line\n  second <sha> line'
  out=$("$ROUND" review "$p" U-01 "$sha" "$note"); code=$?
  check "review-$p-prints-its-out-file" '[ $code == 0 ] && [ "$out" == "$o/review-U-01-r1.txt" ]' "exit $code: $out"
  check "review-$p-briefs-the-merge-base" 'grep -qF "commit range $base..$sha (branch b$p/U-01)" "$(arg "$out" -p)"' "$(arg "$out" -p)"
  check "review-$p-briefs-a-multi-line-note-verbatim" '[[ "$(cat "$(arg "$out" -p)")" == *"$note"* ]]' "exit $code: $out"
  [ $p == a ] && fix=() || fix=(--fix-commits "$sha")
  [ $p == b ] || echo done > "$TMP/pa.work/report-U-01-fix1-fix-r1.md"
  out=$("$ROUND" recheck "$p" U-01-fix1 "$sha" MAJ-01 ${fix[@]+"${fix[@]}"}); code=$?; brief=$(arg "$out" -p)
  check "recheck-$p-prints-its-out-file" '[ $code == 0 ] && [ "$out" == "$o/review-U-01-fix1-r1.txt" ]' "exit $code: $out"
  check "recheck-$p-r1-is-fresh" '[ "$(arg "$out" -o)" == "$out" ] && ! grep -qx -- -s "$out.argv" && grep -qx -- --no-subagents "$out.argv" && [ "$(arg "$out" -u)" == U-01-fix1 ]' "$(tr '\n' ' ' < "$out.argv")"
  check "recheck-$p-names-the-review" 'grep -qF "The findings are in $o/review-U-01-r1.txt." "$brief"' "$brief"
done
check recheck-fix-commits-line 'grep -qx "Fix commits: $sha" "$brief"' "$brief"

o="$TMP/out-a"; sha=$(git -C "$TMP/repo-a/.claude/worktrees/lane-1" rev-parse HEAD)
out=$("$ROUND" recheck a U-01-fix1 "$sha" MAJ-01); code=$?
check recheck-r2-reuses-the-worktree '[ $code == 0 ] && [ "$out" == "$o/review-U-01-fix1-r2.txt" ] && [ "$(arg "$out" -o)" == "$out" ] && [ "$(arg "$out" -C)" == "$(arg "$o/review-U-01-fix1-r1.txt" -C)" ]' "exit $code: $out"
out=$(STUB_RUN='echo "codex-round: WATCH LIVE -> http://x"; echo stub: first error' STUB_EXIT=3 "$ROUND" review a U-01 "$sha"); code=$?; log="$o/review-U-01-r2.log"
check review-failure-names-the-first-error '[ $code == 3 ] && [ "$out" == "bees-round: review failed (exit 3): stub: first error; log $log" ]' "exit $code: $out"
out=$(STUB_EXIT=4 "$ROUND" recheck a U-01-fix1 "$sha" MAJ-01); code=$?; log="$o/recheck-U-01-fix1-r3.log"
check recheck-failure-keeps-the-log '[ $code == 4 ] && [ "$out" == "$(failure recheck 4 "$log")" ] && [[ $out == *"stub exit 4"* ]]' "exit $code: $out"
STUB_SILENT=1 STUB_EXIT=6 "$ROUND" review a U-01 "$sha" >/dev/null; code=$?
out=$("$ROUND" review a U-01 "$sha")
check review-retry-skips-a-briefed-round '[ $code == 6 ] && [ "$out" == "$o/review-U-01-r4.txt" ]' "exit $code: $out"
echo r > "$TMP/report-U-01-r1.md"; out=$("$ROUND" attach a "$TMP/report-U-01-r1.md"); code=$?
check attach-refuses-a-plan-context '[ $code == 2 ] && [[ $out == *"a is a plan context"* ]]' "exit $code: $out"
for cmd in review recheck; do
  [ $cmd == review ] && args=(U-01 "$sha") || args=(U-01-fix1 "$sha" MAJ-01)
  out=$("$ROUND" $cmd a --fresh "session expired" "${args[@]}"); code=$?
  check "$cmd-fresh-reaches-codex-round" '[ $code == 0 ] && [ "$(arg "$out" --fresh)" == "session expired" ]' "exit $code: $out"
done
logs=$(ls "$BEES_ROUND_HOME/failed"); out=$("$ROUND" recheck --help 2>"$TMP/recheck-help.err"); code=$?
check recheck-help-prints-only-its-synopsis '[ $code == 0 ] && [ "$out" == "  bees-round recheck <ctx> [--fresh <reason>] [--from <sha>] <unit>-fix<k> <sha> <id>[,<id>…] [--fix-commits <sha>[,<sha>…]]" ] && [ "$(ls "$BEES_ROUND_HOME/failed")" == "$logs" ] && [ ! -s "$TMP/recheck-help.err" ]' "exit $code: $out"
out=$("$ROUND" bogus --help 2>&1); code=$?
check unknown-command-help-fails-with-a-usage-line '[ $code == 2 ] && grep -q "^  bees-round " <<<"$out" && [ "$(ls "$BEES_ROUND_HOME/failed")" == "$logs" ]' "exit $code: $out"
shb=$(git -C "$TMP/repo-b/.claude/worktrees/lane-1" rev-parse HEAD); rel="$TMP/release"
export STUB_RUN="case \$1 in */out-b/review-U-02-*) exit 3 ;; */review-U-03-*) while [ ! -e '$rel' ]; do sleep 0.1; done ;; esac"
out=$("$ROUND" reviews a:U-02:"$sha" b:U-02:"$shb"); code=$?; sum=${out##*; log }
check reviews-group-fails-with-the-first-status '[ $code == 3 ] && [ "$(wc -l <<<"$out")" -eq 1 ] && [[ $out == "bees-round: reviews failed (exit 3): b U-02 exit 3 $TMP/out-b/review-U-02-r1.log; log $BEES_ROUND_HOME/reviews-"* ]]' "exit $code: $out"
check reviews-summary-lists-both 'grep -qx "a U-02 exit 0 $o/review-U-02-r1.txt" "$sum" && grep -qx "b U-02 exit 3 $TMP/out-b/review-U-02-r1.log" "$sum" && [ "$(wc -l < "$sum")" -eq 2 ]' "$(cat "$sum" 2>/dev/null)"
check reviews-keep-every-out-file-and-log 'for d in "$o" "$TMP/out-b"; do [ -f "$d/review-U-02-r1.txt" ] && [ -f "$d/review-U-02-r1.txt.usage" ] && [ -f "$d/review-U-02-r1.log" ] || exit 1; done' "$(ls "$o" "$TMP/out-b")"
"$ROUND" new a2 --work-repo "$TMP/repo-b" --plan "$TMP/pb.md" --branch bb --out "$o" >/dev/null
export STUB_RUN="case \$1 in */review-U-03-*) while [ ! -e '$rel' ]; do sleep 0.1; done ;; */review-U-04-*) mkdir -p '$TMP/arrived'; touch '$TMP/arrived/'\$\$; while [ \$(ls '$TMP/arrived' | wc -l) -lt 2 ]; do sleep 0.1; done ;; esac"
"$ROUND" reviews a:U-03:"$sha" b:U-03:"$shb" > "$TMP/group.out" & group=$!
"$ROUND" reviews a:U-04:"$sha" a2:U-04:"$shb" > "$TMP/group2.out" & group2=$!
out=$("$ROUND" review a U-01 "$sha"); code=$?
check independent-review-returns-before-the-held-group '[ $code == 0 ] && [ "$out" == "$o/review-U-01-r6.txt" ] && kill -0 $group 2>/dev/null' "exit $code: $out"
touch "$rel"; wait $group; code=$?; wait $group2; code2=$?; unset STUB_RUN
g1=$(cat "$TMP/group.out") g2=$(cat "$TMP/group2.out")
check reviews-release-completes-the-group '[ $code == 0 ] && grep -qx "a U-03 exit 0 $o/review-U-03-r1.txt" "$g1" && grep -qx "b U-03 exit 0 $TMP/out-b/review-U-03-r1.txt" "$g1"' "exit $code: $g1"
files=$(awk '{ print $5 }' "$g2" 2>/dev/null | sort -u)
check reviews-sharing-an-out-dir-get-their-own-summary '[ $code2 == 0 ] && [ "$g1" != "$g2" ] && [[ $g1 == $BEES_ROUND_HOME/reviews-* && $g2 == $BEES_ROUND_HOME/reviews-* ]] && ! grep -q U-03 "$g2" && ! grep -q U-04 "$g1" && [ "$(wc -l <<<"$files")" -eq 2 ] && for f in $files; do [ -f "$f" ] || exit 1; done' "$g1 vs $g2: $(cat "$g2" 2>/dev/null)"
export STUB_RUN="echo \$\$ > '$TMP/stub.pid'; while [ ! -e '$TMP/never' ]; do sleep 0.1; done"
for sig in TERM:143 INT:130; do
  rm -f "$TMP/stub.pid"; "$ROUND" reviews a:U-03:"$sha" > "$TMP/sig.out" & group=$!
  for i in $(seq 100); do [ -s "$TMP/stub.pid" ] && break; sleep 0.1; done
  kill -${sig%:*} $group
  for i in $(seq 30); do kill -0 $group 2>/dev/null || break; sleep 0.1; done
  ! kill -0 $group 2>/dev/null || kill -TERM $group
  wait $group; code=$?; stub=$(cat "$TMP/stub.pid")
  for i in $(seq 20); do kill -0 "$stub" 2>/dev/null || break; sleep 0.1; done
  out=$(cat "$TMP/sig.out"); sum=${out##*; log }
  check "reviews-${sig%:*}-stops-every-review" '[ $code == ${sig#*:} ] && ! kill -0 "$stub" 2>/dev/null && [[ $out == "bees-round: reviews failed (exit ${sig#*:}): "*"; log $BEES_ROUND_HOME/reviews-"* ]] && [ -f "$sum" ] && ! ls "$sum".* >/dev/null 2>&1' "exit $code: $out"
done
unset STUB_RUN
touch "$TMP/never"
out=$("$ROUND" reviews nope:U-02:"$sha" a:U-02:"$sha"); code=$?; sum=${out##*; log }
check reviews-run-past-a-missing-first-context '[ $code == 2 ] && [[ $sum == $BEES_ROUND_HOME/reviews-* ]] && grep -q "^a U-02 exit 0 $o/review-U-02-r" "$sum" && grep -Fxq "nope U-02 exit 2 $BEES_ROUND_HOME/failed/nope-review.log" "$sum"' "exit $code: $out; $(cat "$sum" 2>/dev/null)"
landed=$(git -C "$TMP/repo-a" rev-parse main); tip=$(git -C "$TMP/repo-a" commit-tree "$sha^{tree}" -p "$sha" -m tip)
for cmd in review recheck; do
  [ $cmd == review ] && unit=U-02 rest=() || unit=U-01-fix1 rest=(MAJ-01)
  out=$("$ROUND" $cmd a $unit "$landed" "${rest[@]}"); code=$?
  check "$cmd-of-a-landed-sha-names-from" '[ $code == 2 ] && [[ $out == *"$landed is already on main"*"--from <sha>"* ]]' "exit $code: $out"
  out=$("$ROUND" $cmd a --from "$sha" $unit "$tip" "${rest[@]}"); code=$?
  check "$cmd-from-sets-the-range-start" '[ $code == 0 ] && grep -qF "$sha..$tip" "$(arg "$out" -p)"' "exit $code: $out"
done
rm -rf "$TMP/out-b"; sha=$(git -C "$TMP/repo-b/.claude/worktrees/lane-1" rev-parse HEAD)
out=$("$ROUND" review b U-01 "$sha" 2>&1); code=$?
check review-without-out-dir-prints-one-line '[ $code == 0 ] && [ "$(wc -l <<<"$out")" -eq 1 ] && [ -f "$out" ]' "exit $code: $out"
fi

if want entry; then
# Entry mode: a copy of the scripts whose work is a shim logging each call's argv before the real tool.
SK="$TMP/skills/bees"; mkdir -p "$SK"; cp -R "$here/../scripts" "$here/../templates" "$SK/"; ln -s "$here/../../codex-implementor" "$TMP/skills/"
printf 'import json,os,sys; d=json.load(sys.stdin); d["attachments"]=d.get("attachments",[])+[os.environ["STUB_ATTACHMENT"]]; print(json.dumps(d))\n' > "$TMP/stub-attachment.py"
printf '#!/bin/sh\necho "$*" >> %s\n[ "$1:${FAIL_ATTACH:-}" != attach:1 ] || exit 7\n[ "$1:${STUB_ATTACHMENT:+stub}" != show:stub ] || { %s "$@" | python3 %s; exit; }\nexec %s "$@"\n' "$TMP/work.argv" "$here/../scripts/work" "$TMP/stub-attachment.py" "$here/../scripts/work" > "$SK/scripts/work"
out=$("$SK/scripts/bees-round" start a U-03 lane-3 && git -C "$A/.claude/worktrees/lane-3" commit -q --allow-empty -m work && "$SK/scripts/bees-round" review a U-03 "$(git -C "$A/.claude/worktrees/lane-3" rev-parse HEAD)"); code=$?
check plan-context-calls-no-tool '[ $code == 0 ] && [ ! -e "$TMP/work.argv" ]' "exit $code: $out; $(cat "$TMP/work.argv" 2>/dev/null)"
id=$(work "$A" file task lone | sed -n 's/^filed \([^ ]*\) .*/\1/p')
lane="$A/.claude/worktrees/lane-4"; git -C "$A" worktree add -q --detach "$lane"
"$SK/scripts/bees-round" new e --work-repo "$A" --entry "$id" --branch be >/dev/null || bad "new --entry"
for resume in "" --resume; do
  out=$("$SK/scripts/bees-round" start e $resume OTHER lane-4); code=$?
  check "entry-start${resume}-refuses-another-item" '[ $code == 2 ] && [[ $out == *"start: OTHER is not the context'"'"'s entry $id"* ]] && ! grep -qs "^claim " "$TMP/work.argv"' "exit $code: $out"
done
work "$A" claim "$id" "held elsewhere" >/dev/null
out=$("$SK/scripts/bees-round" start e "$id" lane-4); code=$?
check entry-start-refused-claim-keeps-the-lane '[ $code == 1 ] && [[ $out == *"already claimed by bees-test · held elsewhere"* ]] && [ -z "$(git -C "$lane" branch --show-current)" ]' "exit $code: $out"
work "$A" release "$id" >/dev/null
out=$("$SK/scripts/bees-round" start e "$id" lane-4); code=$?
check entry-start-claims-with-the-lane '[ $code == 0 ] && [ "$(claim "$A" "$id")" == "{'"'"'note'"'"': '"'"'lane lane-4'"'"', '"'"'actor'"'"': '"'"'bees-test'"'"'}" ]' "exit $code: $out; claim $(claim "$A" "$id")"
git -C "$lane" commit -q --allow-empty -m work
sha=$(git -C "$lane" rev-parse HEAD); git -C "$A" branch moving "$sha"
out=$(STUB_RUN="git -C '$A' branch -f moving $sha^" "$SK/scripts/bees-round" review e "$id" moving); code=$?
check review-briefs-the-tip-it-resolved-first '[ $code == 0 ] && grep -qF "..$sha (branch be/$id)" "$(arg "$out" -p)"' "exit $code: $out"
out=$("$SK/scripts/bees-round" recheck e "$id-fix1" "$sha" MAJ-01 --fix-commits "$sha"); code=$?
check entry-recheck-passes '[ $code == 0 ]' "exit $code: $out"
FAIL_ATTACH=1 "$SK/scripts/bees-round" review e "$id" "$sha" >/dev/null; code=$?
check review-whose-attach-fails-fails '[ $code == 7 ] && [ -f "$A/docs/attachments/$id/review-$id-r2.txt" ]' "exit $code: $(ls "$A/docs/attachments/$id")"
echo r > "$TMP/report-$id-impl-r1.md"; out=$("$SK/scripts/bees-round" attach e "$TMP/report-$id-impl-r1.md" 2>"$TMP/attach.err"); code=$?
attached=$(work "$A" show "$id" --json | python3 -c 'import json,os,sys; print(*map(os.path.basename, json.load(sys.stdin)["attachments"]))')
first=$(work "$A" show "$id" --json | python3 -c 'import json,os,sys; print(os.path.realpath(json.load(sys.stdin)["attachments"][0]))')
check entry-attach-stores-under-the-basename '[ $code == 0 ] && [ "$out" == "report-$id-impl-r1.md" ] && [ "$attached" == "review-$id-r1.txt review-$id-fix1-r1.txt report-$id-impl-r1.md" ] && [ "$first" == "$(cd "$A" && pwd -P)/docs/attachments/$id/review-$id-r1.txt" ]' "exit $code: $out; attached $attached; first $first"
check entry-attach-passes-on-the-temporary-path-note '[[ $(cat "$TMP/attach.err") == "note: /"*"/report-$id-impl-r1.md is in a temporary directory, which the system may clear" ]]' "stderr: $(cat "$TMP/attach.err")"
out=$("$SK/scripts/bees-round" review e "$id" "$sha"); code=$?
check entry-review-numbers-past-attached-rounds '[ $code == 0 ] && [ "$out" == "$A/docs/attachments/$id/review-$id-r3.txt" ]' "exit $code: $out"
out=$(STUB_ATTACHMENT="/elsewhere/review-$id-r5.txt" "$SK/scripts/bees-round" review e "$id" "$sha"); code=$?
check entry-review-numbers-past-an-absolute-attachment '[ $code == 0 ] && [ "$out" == "$A/docs/attachments/$id/review-$id-r6.txt" ]' "exit $code: $out"
check entry-round-calls-only-the-tools-commands '[ -f "$TMP/work.argv" ] && [ -z "$(cut -d" " -f1 "$TMP/work.argv" | sort -u | grep -vxE "show|claim|attach")" ] && grep -qx "claim $id lane lane-4" "$TMP/work.argv"' "$(cat "$TMP/work.argv" 2>/dev/null || echo "no $TMP/work.argv")"
fi

exit $fail
