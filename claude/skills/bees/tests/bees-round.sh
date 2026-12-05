#!/usr/bin/env bash
# bees-round against the real work tool (fixtures/tool-home.sh) and two fixture work repos, each
# with a ready plan and clean lanes: start under each repo's context uses that context's values and
# keeps the output contract, and a refused or failed start leaves the lane, branch and claims as
# the contract says; review and recheck over a stub codex-round brief and name the right rounds.
# Everything lives in a throwaway directory.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
ROUND="$here/../scripts/bees-round"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
export BEES_ROUND_HOME="$TMP/rounds" TMPDIR="$TMP"
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
check() { if eval "$2"; then ok "$1"; else bad "$1: $3"; fi; }
mkdir "$TMP/nopy" && for c in dirname mkdir tail rm env; do ln -s "$(command -v $c)" "$TMP/nopy/$c"; done
out=$(PATH="$TMP/nopy" "$BASH" "$ROUND" reviews a:U-02:HEAD 2>&1); code=$?
check reviews-without-python3-names-it-and-keeps-a-log '[ $code == 127 ] && [ "$out" == "bees-round: reviews failed (exit 127): missing dependency python3; install python3; log $BEES_ROUND_HOME/failed/reviews.log" ] && [ -f "$BEES_ROUND_HOME/failed/reviews.log" ]' "exit $code: $out"
. "$here/fixtures/tool-home.sh"

work() { (cd "$1" && shift && "$here/../scripts/work" "$@"); }
fixture() { # fixture <repo> <plan>: a work repo, its match model answering nothing so overlaps are
  # assessed, whose ready plan's items U-01..U-04 each cover their own task, with clean lanes lane-1..3
  local doc="$TMP/$2.md" i
  git init -q -b main "$1" && git -C "$1" commit -q --allow-empty -m init && echo .claude/ >> "$1/.git/info/exclude"
  (cd "$1" && "$BEES_WORK_REPO/bin/work" init --project fixture >/dev/null)
  python3 -I -c 'import json,sys; p=sys.argv[1]; c=json.load(open(p)); c["match"]["command"]=["true"]; json.dump(c,open(p,"w"))' "$1/.bees/config.json"
  printf '# Plan\n\n| ID | Item | Status |\n|---|---|---|\n' > "$doc"
  for i in 1 2 3 4; do printf '| U-0%s | item %s | ☐ |\n' $i $i >> "$doc"; done
  for i in 1 2 3 4; do printf '\n### U-0%s · item %s\n\n**Covers:** R1 · %s\n' $i $i "$(work "$1" add task "{\"title\":\"t$i\"}" 2>/dev/null | tail -n 1)" >> "$doc"; done
  work "$1" overlaps >/dev/null
  work "$1" plan new "$2" >/dev/null && work "$1" plan doc put "$2" --from "$doc" >/dev/null
  work "$1" plan stage "$2" "plan review" >/dev/null && work "$1" plan stage "$2" ready >/dev/null
  for i in 1 2 3; do git -C "$1" worktree add -q --detach "$1/.claude/worktrees/lane-$i"; done
}
task_of() { work "$1" plan show "$2" --doc | sed -n "/^### $3 /,/^###/s/^\*\*Covers:\*\* R1 · //p"; }
claim() { work "$1" show "$2" --json | python3 -c 'import json,sys; print(json.load(sys.stdin)["entry"].get("claim"))'; }
status_of() { work "$1" plan show "$2" | grep " $3 "; }
snapshot() { # snapshot <repo> <plan> <item> <lane>: the lane HEAD, the item branch, the item's status and its task's claim
  echo "$(git -C "$1/.claude/worktrees/$4" rev-parse HEAD) $(git -C "$1" rev-parse -q --verify "refs/heads/b${2#p}/$3")"
  status_of "$1" "$2" "$3"; claim "$1" "$(task_of "$1" "$2" "$3")"
}
failure() { printf 'bees-round: %s failed (exit %s): %s; log %s' "$1" "$2" "$({ grep -m 1 -E '^[a-z][a-z0-9._-]*: ' "$3" || tail -n 1 "$3"; } | head -n 1)" "$3"; }

for p in a b; do
  repo="$TMP/repo-$p"; fixture "$repo" "p$p"
  out=$("$ROUND" new "$p" --work-repo "$repo" --plan "p$p" --branch "b$p" --out "$TMP/out-$p"); code=$?
  check "new-$p" '[ $code == 0 ] && [ "$out" == "$BEES_ROUND_HOME/$p" ]' "exit $code: $out"
done
for p in a b; do
  repo="$TMP/repo-$p"; lane="$repo/.claude/worktrees/lane-1"
  out=$("$ROUND" start "$p" U-01 lane-1); code=$?
  check "start-$p-prints-one-path" '[ $code == 0 ] && [ "$(wc -l <<<"$out")" -eq 1 ] && [ -f "$out" ]' "exit $code: $out"
  check "start-$p-briefs-its-context" 'grep -qF "Piece: U-01 in lane $lane on branch b$p/U-01 (already switched from main)" "$out" && grep -qF "plan show p$p --doc" "$out"' "$(head -3 "$out" 2>/dev/null)"
  check "start-$p-switches-its-lane" '[ "$(git -C "$lane" branch --show-current)" == "b$p/U-01" ]' "lane on $(git -C "$lane" branch --show-current)"
  check "start-$p-claims-and-logs" '[ "$(claim "$repo" "$(task_of "$repo" "p$p" U-01)")" != None ] && [ -s "$TMP/out-$p/start-U-01-r1.log" ]' "no claim or log"
done

out=$("$ROUND" start nope U-01 lane-1); code=$?; log="$BEES_ROUND_HOME/failed/nope-start.log"
check missing-context-fails-with-log '[ $code == 2 ] && [ -f "$log" ] && [ "$out" == "$(failure start 2 "$log")" ]' "exit $code: $out"
out=$("$ROUND" start ../x U-01 lane-1 2>&1); code=$?; log="$BEES_ROUND_HOME/failed/start.log"
check invalid-context-name-fails-with-one-line-and-log '[ $code == 2 ] && [ "$out" == "$(failure start 2 "$log")" ]' "exit $code: $out"
mkdir "$BEES_ROUND_HOME/failed/blocked-start.log" || exit 1
out=$("$ROUND" start blocked U-01 lane-1 2>&1); code=$?
check unopenable-log-fails-with-one-line-naming-no-log '[ $code == 1 ] && [ "$out" == "bees-round: start failed (exit 1): cannot write a log in $BEES_ROUND_HOME/failed" ]' "exit $code: $out"

A="$TMP/repo-a"
git -C "$A" branch ba/U-02 "$(git -C "$A" commit-tree "HEAD^{tree}" -p HEAD -m held)"
work "$A" item start pa U-03 --lane lane-3 >/dev/null || bad "item start U-03"
for case in "U-02:already exists" "U-03:already started"; do
  item=${case%%:*} why=${case#*:} lane=lane-2 before=$(snapshot "$A" pa "$item" "$lane")
  out=$("$ROUND" start a "$item" "$lane"); code=$?; log="$TMP/out-a/start-$item-r1.log"
  check "refused-$item-fails-with-log" '[ $code == 2 ] && [ "$out" == "$(failure start 2 "$log")" ] && [[ $out == *"$why"* ]]' "exit $code: $out"
  check "refused-$item-changes-nothing" '[ "$(snapshot "$A" pa "$item" "$lane")" == "$before" ]' "before: $before"
done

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
check failed-switch-stops-the-item '[ $code == 5 ] && [ "$out" == "$(failure start 5 "$TMP/out-a/start-U-04-r1.log")" ] && status_of "$A" pa U-04 | grep -q 🔴 && [ "$(claim "$A" "$(task_of "$A" pa U-04)")" == None ]' "exit $code: $out"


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

for p in a b; do
  repo="$TMP/repo-$p"; o="$TMP/out-$p"; lane="$repo/.claude/worktrees/lane-1"
  base=$(git -C "$lane" rev-parse HEAD); git -C "$lane" commit -q --allow-empty -m work; sha=$(git -C "$lane" rev-parse HEAD)
  note=$'first & | \\1 line\n  second <sha> line'
  out=$("$ROUND" review "$p" U-01 "$sha" "$note"); code=$?
  check "review-$p-prints-its-out-file" '[ $code == 0 ] && [ "$out" == "$o/review-U-01-r1.txt" ]' "exit $code: $out"
  check "review-$p-briefs-the-merge-base" 'grep -qF "commit range $base..$sha (branch b$p/U-01)" "$(arg "$out" -p)"' "$(arg "$out" -p)"
  check "review-$p-briefs-a-multi-line-note-verbatim" '[[ "$(cat "$(arg "$out" -p)")" == *"$note"* ]]' "exit $code: $out"
  [ $p == a ] && fix=() || fix=(--fix-commits "$sha")
  [ $p == b ] || { echo done > "$TMP/fix.md"; work "$repo" plan work put pa "$TMP/fix.md" --name report-U-01-fix1-fix-r1.md >/dev/null; }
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
check attach-stores-in-the-plan-work '[ $code == 0 ] && [ "$out" == report-U-01-r1.md ] && work "$TMP/repo-a" plan work list pa | grep -qx report-U-01-r1.md' "exit $code: $out"
for cmd in review recheck; do
  [ $cmd == review ] && args=(U-01 "$sha") || args=(U-01-fix1 "$sha" MAJ-01)
  out=$("$ROUND" $cmd a --fresh "session expired" "${args[@]}"); code=$?
  check "$cmd-fresh-reaches-codex-round" '[ $code == 0 ] && [ "$(arg "$out" --fresh)" == "session expired" ]' "exit $code: $out"
done
shb=$(git -C "$TMP/repo-b/.claude/worktrees/lane-1" rev-parse HEAD); rel="$TMP/release"
export STUB_RUN="case \$1 in */out-b/review-U-02-*) exit 3 ;; */review-U-03-*) while [ ! -e '$rel' ]; do sleep 0.1; done ;; esac"
out=$("$ROUND" reviews a:U-02:"$sha" b:U-02:"$shb"); code=$?; sum=${out##*; log }
check reviews-group-fails-with-the-first-status '[ $code == 3 ] && [ "$(wc -l <<<"$out")" -eq 1 ] && [[ $out == "bees-round: reviews failed (exit 3): b U-02 exit 3 $TMP/out-b/review-U-02-r1.log; log $o/reviews-"* ]]' "exit $code: $out"
check reviews-summary-lists-both 'grep -qx "a U-02 exit 0 $o/review-U-02-r1.txt" "$sum" && grep -qx "b U-02 exit 3 $TMP/out-b/review-U-02-r1.log" "$sum" && [ "$(wc -l < "$sum")" -eq 2 ]' "$(cat "$sum" 2>/dev/null)"
check reviews-keep-every-out-file-and-log 'for d in "$o" "$TMP/out-b"; do [ -f "$d/review-U-02-r1.txt" ] && [ -f "$d/review-U-02-r1.txt.usage" ] && [ -f "$d/review-U-02-r1.log" ] || exit 1; done' "$(ls "$o" "$TMP/out-b")"
"$ROUND" new a2 --work-repo "$TMP/repo-b" --plan pb --branch bb --out "$o" >/dev/null
export STUB_RUN="case \$1 in */review-U-03-*) while [ ! -e '$rel' ]; do sleep 0.1; done ;; */review-U-04-*) mkdir -p '$TMP/arrived'; touch '$TMP/arrived/'\$\$; while [ \$(ls '$TMP/arrived' | wc -l) -lt 2 ]; do sleep 0.1; done ;; esac"
"$ROUND" reviews a:U-03:"$sha" b:U-03:"$shb" > "$TMP/group.out" & group=$!
"$ROUND" reviews a:U-04:"$sha" a2:U-04:"$shb" > "$TMP/group2.out" & group2=$!
out=$("$ROUND" review a U-01 "$sha"); code=$?
check independent-review-returns-before-the-held-group '[ $code == 0 ] && [ "$out" == "$o/review-U-01-r6.txt" ] && kill -0 $group 2>/dev/null' "exit $code: $out"
touch "$rel"; wait $group; code=$?; wait $group2; code2=$?; unset STUB_RUN
g1=$(cat "$TMP/group.out") g2=$(cat "$TMP/group2.out")
check reviews-release-completes-the-group '[ $code == 0 ] && grep -qx "a U-03 exit 0 $o/review-U-03-r1.txt" "$g1" && grep -qx "b U-03 exit 0 $TMP/out-b/review-U-03-r1.txt" "$g1"' "exit $code: $g1"
files=$(awk '{ print $5 }' "$g2" 2>/dev/null | sort -u)
check reviews-sharing-an-out-dir-get-their-own-summary '[ $code2 == 0 ] && [ "$g1" != "$g2" ] && [[ $g1 == $o/reviews-* && $g2 == $o/reviews-* ]] && ! grep -q U-03 "$g2" && ! grep -q U-04 "$g1" && [ "$(wc -l <<<"$files")" -eq 2 ] && for f in $files; do [ -f "$f.result" ] || exit 1; done' "$g1 vs $g2: $(cat "$g2" 2>/dev/null)"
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
  check "reviews-${sig%:*}-stops-every-review" '[ $code == ${sig#*:} ] && ! kill -0 "$stub" 2>/dev/null && [[ $out == "bees-round: reviews failed (exit ${sig#*:}): "*"; log $o/reviews-"* ]] && [ -f "$sum" ] && ! ls "$sum".* >/dev/null 2>&1' "exit $code: $out"
done
unset STUB_RUN
touch "$TMP/never"
rm -rf "$TMP/out-b"; sha=$(git -C "$TMP/repo-b/.claude/worktrees/lane-1" rev-parse HEAD)
out=$("$ROUND" review b U-01 "$sha" 2>&1); code=$?
check review-without-out-dir-prints-one-line '[ $code == 0 ] && [ "$(wc -l <<<"$out")" -eq 1 ] && [ -f "$out" ]' "exit $code: $out"

# Entry mode: a copy of the scripts whose work is a shim logging each call's argv before the real tool.
SK="$TMP/skills/bees"; mkdir -p "$SK"; cp -R "$here/../scripts" "$here/../templates" "$SK/"; ln -s "$here/../../codex-implementor" "$TMP/skills/"
printf '#!/bin/sh\necho "$*" >> %s\n[ "$1:${FAIL_ATTACH:-}" != attach:1 ] || exit 7\nexec %s "$@"\n' "$TMP/work.argv" "$here/../scripts/work" > "$SK/scripts/work"
id=$(work "$A" add task '{"title":"lone"}' | tail -n 1); work "$A" overlaps >/dev/null
lane="$A/.claude/worktrees/lane-4"; git -C "$A" worktree add -q --detach "$lane"
"$SK/scripts/bees-round" new e --work-repo "$A" --entry "$id" --branch be --out "$TMP/out-e" >/dev/null || bad "new --entry"
for resume in "" --resume; do
  out=$("$SK/scripts/bees-round" start e $resume OTHER lane-4); code=$?
  check "entry-start${resume}-refuses-another-item" '[ $code == 2 ] && [[ $out == *"start: OTHER is not the context'"'"'s entry $id"* ]] && ! grep -q "^start " "$TMP/work.argv"' "exit $code: $out"
done
out=$("$SK/scripts/bees-round" start e "$id" lane-4); code=$?
git -C "$lane" commit -q --allow-empty -m work
sha=$(git -C "$lane" rev-parse HEAD); git -C "$A" branch moving "$sha"
out=$out$'\n'$(STUB_RUN="git -C '$A' branch -f moving $sha^" "$SK/scripts/bees-round" review e "$id" moving); code=$code$?
check review-records-the-tip-it-resolved-first 'grep -qx "tip=$sha" "$TMP/out-e/review-$id-r1.txt.result"' "$(cat "$TMP/out-e/review-$id-r1.txt.result")"
out=$out$'\n'$("$SK/scripts/bees-round" recheck e "$id-fix1" "$sha" MAJ-01 --fix-commits "$sha"); code=$code$?
check entry-start-review-and-recheck-pass '[ $code == 000 ]' "exit $code: $out"
FAIL_ATTACH=1 "$SK/scripts/bees-round" review e "$id" "$sha" >/dev/null; code=$?
check review-whose-attach-fails-records-nothing '[ $code == 7 ] && [ -f "$TMP/out-e/review-$id-r2.txt" ] && [ ! -e "$TMP/out-e/review-$id-r2.txt.result" ]' "exit $code: $(ls "$TMP/out-e")"
stale=$(git -C "$lane" rev-parse HEAD^); log="$TMP/out-e/verdict-$id.log"
out=$("$SK/scripts/bees-round" verdict e "$id" "$stale" clean); code=$?
check verdict-refuses-a-sha-other-than-the-newest-tip '[ $code == 2 ] && [ "$out" == "bees-round: verdict failed (exit 2): verdict: $stale is not the tip $sha of the newest review $TMP/out-e/review-$id-r1.txt.result; log $log" ] && ! grep -q "^review " "$TMP/work.argv"' "exit $code: $out"
out=$("$SK/scripts/bees-round" verdict e "$id" "$sha" clean --default "$sha:P-1" --default "$sha:P-2"); code=$?
check verdict-passes-the-recorded-values '[ $code == 0 ] && [ "$out" == "$TMP/out-e/review-$id-r1.txt.result" ] && grep -qx "review $id --verdict clean --sha $sha --base $(git -C "$A" merge-base main "$sha") --file review-$id-r1.txt --default $sha:P-1 --default $sha:P-2" "$TMP/work.argv"' "exit $code: $out; $(grep "^review " "$TMP/work.argv")"
git -C "$lane" commit -q --allow-empty -m fix; fixed=$(git -C "$lane" rev-parse HEAD)
rc=$("$SK/scripts/bees-round" recheck e "$id-fix1" "$fixed" MAJ-01 --fix-commits "$fixed")
out=$("$SK/scripts/bees-round" verdict e "$id" "$fixed" clean); code=$?
check verdict-refuses-a-tip-only-an-unapproved-recheck-covered '[ $code == 2 ] && [[ $out == *"$fixed is not the tip $sha"* ]]' "exit $code: $out"
rc=$(STUB_VERDICT=APPROVE "$SK/scripts/bees-round" recheck e "$id-fix1" "$fixed" MAJ-01 --fix-commits "$fixed")
out=$("$SK/scripts/bees-round" verdict e "$id" "$fixed" findings); code=$?
check verdict-refuses-findings-on-an-approving-recheck-tip '[ $code == 2 ] && [[ $out == *"$fixed is not the tip $sha"* ]]' "exit $code: $out"
out=$("$SK/scripts/bees-round" verdict e "$id" "$fixed" clean); code=$?
check verdict-records-an-approving-recheck-tip '[ $code == 0 ] && [ "$out" == "$rc.result" ] && grep -qx "review $id --verdict clean --sha $fixed --base $(git -C "$A" merge-base main "$fixed") --file ${rc##*/}" "$TMP/work.argv"' "exit $code: $out; $(grep "^review " "$TMP/work.argv")"
ln -s "$A" "$TMP/répo"; uid=$(work "$A" add task '{"title":"utf"}' | tail -n 1); work "$A" overlaps >/dev/null
"$SK/scripts/bees-round" new u --work-repo "$TMP/répo" --entry "$uid" --branch bu --out "$TMP/out-u" >/dev/null || bad "new u"
out=$(export LC_ALL=C; "$SK/scripts/bees-round" review u "$uid" "$sha" >/dev/null && "$SK/scripts/bees-round" verdict u "$uid" "$sha" clean 2>&1); code=$?
check verdict-reads-a-non-ascii-repo-review-under-lc-all-c '[ $code == 0 ] && [[ $out == "$TMP/out-u/review-$uid-r"*.txt.result ]]' "exit $code: $out"
result="$TMP/out-e/review-$id-r9.txt.result" reviews=$(grep -c "^review " "$TMP/work.argv")
good=$(cat "$TMP/out-e/review-$id-r1.txt.result")
for bad in "repo=\$(touch $TMP/pwned)" "tip=$sha" "MISSING-BASE"; do
  case $bad in MISSING-BASE) grep -v '^base=' <<<"$good" ;; *) echo "$good"; echo "$bad" ;; esac > "$result"
  out=$("$SK/scripts/bees-round" verdict e "$id" "$sha" clean); code=$?
  check "verdict-refuses-a-malformed-result-${bad%%=*}" '[ $code == 2 ] && [[ $out == *"no readable review-$id-r<N>.txt.result"* ]] && [ ! -e "$TMP/pwned" ] && [ "$(grep -c "^review " "$TMP/work.argv")" == $reviews ]' "exit $code: $out"
done
rm "$result"
out=$("$SK/scripts/bees-round" land e "$sha" --check-filter F)
check entry-round-calls-no-plan-and-land-takes-the-filter 'grep -qx "start $id --lane lane-4" "$TMP/work.argv" && grep -qx "land $id --from $sha --check-filter F" "$TMP/work.argv" && ! grep -q "^plan " "$TMP/work.argv"' "$out; $(cat "$TMP/work.argv")"

exit $fail
