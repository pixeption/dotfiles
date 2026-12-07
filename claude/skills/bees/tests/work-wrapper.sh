#!/usr/bin/env bash
# The real bees-route, bees-brief, bees-watch and bees-round entry points through the skill's work
# wrapper and the real tool, a clone of TOOL_REPO's main (default ~/code/bees-work): a plan runs on
# its Markdown files and never touches the store, and a plan-less entry is briefed from and recorded
# on the tool. HOME, the launcher cache and the tool repo live in a throwaway directory, so nothing
# outside it changes.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
SCRIPTS="$here/../scripts"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT; export TMPDIR="$TMP"
. "$here/fixtures/tool-home.sh"
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
check() { if eval "$2"; then ok "$1"; else bad "$1: $3"; fi; }
work() { (cd "$1" && shift && "$SCRIPTS/work" "$@"); }
fixture() { git init -q -b main "$1" && git -C "$1" commit -q --allow-empty -m init; }

out=$(HOME="$TMP/nohome" "$SCRIPTS/work" help 2>&1); code=$?
check wrapper-names-the-missing-launcher '[ $code == 127 ] && [[ $out == *"$TOOL_REPO/tools/install.sh"* ]]' "exit $code: $out"
out=$(HOME="$TMP/nohome" "$SCRIPTS/bees-route" plan 2>&1); code=$?
check route-plan-is-always-unmigrated '[ $code == 0 ] && [ "$out" == unmigrated ]' "exit $code: $out"
out=$(HOME="$TMP/nohome" "$SCRIPTS/bees-route" find 2>&1); code=$?
check route-without-launcher-fails '[ $code == 2 ] && [[ $out == *"missing"* ]]' "exit $code: $out"
check route-by-the-tools-commands '[ "$("$SCRIPTS/bees-route" find) $("$SCRIPTS/bees-route" claim) $("$SCRIPTS/bees-route" land) $("$SCRIPTS/bees-route" fin)" == "tool tool unmigrated unmigrated" ]' "want tool tool unmigrated unmigrated"

# A plan: the brief points at the plan doc, the watch reads the plan's log, and the store is never touched.
P="$TMP/plan-repo"; fixture "$P"
printf '# Plan\n\n## Requirements\n\n| R1 | must |\n\n## Items\n\n### U-01 · first\n\nSECTION-BODY\n' > "$P/plan.md"
out=$(cd "$P" && printf 'Objective: test.\n' | "$SCRIPTS/bees-brief" --plan plan.md --units U-01 --kind impl 2>&1); code=$?
pb=$(head -1 <<<"$out" | sed 's/ · .*//')
check plan-brief-points-at-the-doc '[ $code == 0 ] && [ "$(dirname "$pb")" -ef "$P/plan.work" ] && grep -q SECTION-BODY <(eval "$(grep -m1 "sed -En .*U-01" "$pb")")' "exit $code: $out"
: > "$P/plan.work/review-X-r1.txt"; echo '{}' > "$P/plan.work/review-X-r1.txt.usage"; : > "$P/plan.work/review-X-r1.txt.log"
out=$(cd "$P" && "$SCRIPTS/bees-watch" --dir plan.work --url http://127.0.0.1:9 2>&1); code=$?
check plan-watch-flags-unreviewed '[ $code == 1 ] && grep -q "^review-X-r1.txt: failed" <<<"$out"' "exit $code: $out"
echo '- [X] review: abc clean' > "$P/plan.log.md"
out=$(cd "$P" && "$SCRIPTS/bees-watch" --dir plan.work --url http://127.0.0.1:9 2>&1); code=$?
check plan-watch-hides-reviewed '[ $code == 0 ] && grep -q hidden <<<"$out"' "exit $code: $out"
check plan-touches-no-store '[ -z "$(git -C "$P" for-each-ref refs/work)" ]' "$(git -C "$P" for-each-ref refs/work)"

# A plan-less entry: the brief points at the entry and its spec; the orchestrator attaches the report.
E="$TMP/entry"; fixture "$E"
work "$E" file spec UI "Spacing rule" --statement SPEC-STATEMENT >/dev/null || bad "spec fixture"
filed() { work "$E" file task "$1" --link UI-1 | sed -n 's/^filed \([^ ]*\) .*/\1/p'; }
id=$(filed ENTRY-TITLE)
store() { git -C "$E" rev-parse refs/work/store; }
before=$(store)
out=$(cd "$E" && printf 'Objective: test.\n' | "$SCRIPTS/bees-brief" --entry "$id" --units "$id" --kind impl 2>&1); code=$?
eb=$(head -1 <<<"$out" | sed 's/ · .*//')
pointed() { (cd "$TMP" && eval "$(grep -m1 "/scripts/work show $1\$" "$eb")"); }
check entry-brief-points-at-entry-and-spec '[ $code == 0 ] && pointed "$id" | grep -q ENTRY-TITLE && pointed UI-1 | grep -q SPEC-STATEMENT' "exit $code: $out"
check entry-brief-holds-no-work-mutation '[ "$(store)" == "$before" ]' "refs/work/store moved from $before to $(store)"
report=$(grep -om1 "[^ ']*/report-$id-impl-r1\.md" "$eb" | head -1); echo REPORT-BODY > "$report"; export BEES_ROUND_HOME="$TMP/rounds"
"$SCRIPTS/bees-round" new e --work-repo "$E" --entry "$id" --branch be >/dev/null || bad "bees-round new --entry"
name=$("$SCRIPTS/bees-round" attach e "$report"); code=$?
attachments() { work "$E" show "$1" --json | python3 -c 'import json,os,sys; print(*map(os.path.basename, json.load(sys.stdin).get("attachments", [])))'; }
check entry-attach-lists-on-the-entry '[ $code == 0 ] && [ "$name" == "${report##*/}" ] && [ "$(attachments "$id")" == "$name" ]' "exit $code: $name"

# A cross-repo entry: the code repo C is not the store; start claims the entry and switches C's lane,
# a failed switch releases the claim, review attaches its out-file, recheck takes the fix's report.
C="$TMP/code"; fixture "$C"; echo .claude/ >> "$C/.git/info/exclude"; lane="$C/.claude/worktrees/lane-1"
git -C "$C" worktree add -q --detach "$lane"
id=$(filed CROSS)
"$SCRIPTS/bees-round" new x --work-repo "$E" --entry "$id" --repo "$C" --branch bx >/dev/null || bad "bees-round new cross-repo"
entry_acceptance() { # entry_acceptance <kind> <prompt>: looks up the entry and UI-1, and points at no item section, Covers or Tests field
  local f=$2
  check "entry-$1-takes-the-entry-and-its-specs" 'grep -q "/scripts/work show $id\$" "$f" && grep -q "/scripts/work show UI-1\$" "$f" && ! grep -qiE "item.s? section|unit-section|Covers|Tests field" "$f"' "$(grep -iE "work show|section|Covers|Tests field" "$f")"
}
claimed() { work "$E" show "$id" --json | python3 -c 'import json,sys; print(json.load(sys.stdin).get("claim"))'; }
SHIM="$TMP/shim"; mkdir -p "$SHIM"
printf '#!/bin/sh\nfor a; do [ "$a" = switch ] && exit 5; done\nexec %s "$@"\n' "$(command -v git)" > "$SHIM/git"; chmod +x "$SHIM/git"
out=$(PATH="$SHIM:$PATH" "$SCRIPTS/bees-round" start x "$id" lane-1); code=$?
check entry-failed-switch-releases-the-claim '[ $code == 5 ] && [ "$(claimed)" == None ]' "exit $code: $out; claim $(claimed)"
out=$("$SCRIPTS/bees-round" start x "$id" lane-1); code=$?
check entry-start-claims-and-switches '[ $code == 0 ] && [ -f "$out" ] && [ "$(claimed)" != None ] && [ "$(git -C "$lane" branch --show-current)" == "bx/$id" ]' "exit $code: $out"
entry_acceptance impl "$out"
fb=$(cd "$E" && printf 'Fixes: MAJ-01 — x — a.py:1\nReview: r, ids MAJ-01\nFilter: --filter X\n' | "$SCRIPTS/bees-brief" --kind fix --entry "$id" --units "$id-fix1" | head -1 | sed 's/ · .*//')
entry_acceptance fix "$fb"
CODEX="$HOME/.claude/skills/codex-implementor/scripts/codex-round"; mkdir -p "${CODEX%/*}"
cat > "$CODEX" <<'STUB'
#!/bin/sh
while [ $# -gt 0 ]; do case $1 in -o) o=$2 ;; -p) p=$2 ;; esac; shift; done
{ echo REVIEW-BODY; cat "$p"; } > "$o"
STUB
chmod +x "$CODEX"
git -C "$lane" commit -q --allow-empty -m work
sha=$(git -C "$lane" rev-parse HEAD)
out=$("$SCRIPTS/bees-round" review x "$id" "$sha"); code=$?
check entry-review-attaches-its-out-file '[ $code == 0 ] && [ "$out" == "$E/docs/attachments/$id/review-$id-r1.txt" ] && [ "$(attachments "$id")" == "review-$id-r1.txt" ]' "exit $code: $out; attached $(attachments "$id")"
entry_acceptance review "$out"
for n in 2 10; do echo "FIX-R$n" > "$(dirname "$fb")/report-$id-fix1-fix-r$n.md"; done
out=$("$SCRIPTS/bees-round" recheck x "$id-fix1" "$sha" MAJ-01); code=$?
fixed=$(grep -om1 "[^ ']*/report-$id-fix1-fix-r[0-9]*\.md" "$out")
entry_acceptance recheck "$out"
check entry-recheck-takes-the-newest-fix-report '[ $code == 0 ] && [ "$out" == "$E/docs/attachments/$id/review-$id-fix1-r1.txt" ] && grep -qx FIX-R10 "$fixed"' "exit $code: $out; fix report ${fixed:-none}"
out=$("$SCRIPTS/bees-round" recheck x "$id-fix2" "$sha" MAJ-01 --fix-commits "$sha"); code=$?
check entry-recheck-without-fix-report-names-fix-commits '[ $code == 0 ] && grep -qx "Fix commits: $sha" "$out"' "exit $code: $out"

exit $fail
