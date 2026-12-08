#!/usr/bin/env bash
# Offline test for bees-brief: builds briefs through its CLI from a throwaway plan (plan mode) or a
# work dir (--work) and asserts the standing rules each role receives, by one stable key
# phrase per read-hygiene rule (counted once each, line wraps ignored), and the plan-section pointers.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$here/../scripts/bees-brief"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }

SKILL="Invoke a skill's entry point once with the Skill tool"
SECTION="Start from the acceptance pointer in the brief"
SAVED="Inspect a truncated output's saved file by search or bounded ranges"
FILTER="Filter long command output to the actionable lines"

PAUSE="When the context hook tells you to pause"
BUDGET="budgets.md"
PLAN="$TMP/plan" DOC="$TMP/plan/plan.md"; mkdir -p "$PLAN"
printf '# Plan\n\n### U-01 · first\n\nSECTION-BODY Tests: --filter SectionTests\n\n### U-02 · second\n\ny\n\n### U-03 · unrelated\n\nz\n\n### U-04 · item\n\nshared\n\n#### U-04.1 · sub\n\nw\n\n##### U-04.1.1 · nested\n\nv\n' > "$DOC"
IN="Objective: test."
brief() { # brief <args…>: builds a fresh round from $IN and prints the brief's path; the count outlives the $(…) subshell, since plan and work dir share plan/work
  local round=$(($(cat "$TMP/round" 2>/dev/null || echo 0) + 1)); echo "$round" > "$TMP/round"
  printf '%s\n' "$IN" | "$SCRIPT" "$@" --round "$round" | head -1 | sed 's/ · .*//'
}
W="$PLAN/work"
REVIEW_FIX=$'Fixes: MAJ-01 — guard the empty list — a.py:3\nReview: /r/review-U-01-r1.txt, ids MAJ-01\nFilter: --filter SectionTests'
GATE_FIX=$'Fixes: restore the shard count\nGate: /r/gate-1.txt, tested 0123abcd, failing ShardTests.Count\nFilter: --filter ShardTests'
fixbrief() { IN="$REVIEW_FIX" brief "$@"; }
mkdir -p "$W"; for u in U-01-fix1 GATE-1-fix1 U-06-fix1 U-08-fix1; do : > "$W/report-$u-fix-r90.md"; done; : > "$W/report-U-06-fix1-fix-r91.md"
RUN="Run exactly the named commands"
RETURN="Then hand back only these lines"
count() { tr '\n' ' ' < "$1" | grep -oF -- "$2" | wc -l | tr -d ' '; }
has() { if [ "$(count "$2" "$3")" == "$4" ]; then ok "$1"; else bad "$1: want $4 of [$3] got $(count "$2" "$3")"; fi; }
expect_rules() { # expect_rules <name> <brief> <want-skill> <want-section> <want-saved> <want-filter>
  local got="$(count "$2" "$SKILL") $(count "$2" "$SECTION") $(count "$2" "$SAVED") $(count "$2" "$FILTER")"
  if [ "$got" == "$3 $4 $5 $6" ]; then ok "$1"; else bad "$1: hygiene rule counts want [$3 $4 $5 $6] got [$got]"; fi
}
points_at() { # points_at <name> <brief> <item>: the brief's one section pointer prints <item>'s own section
  local p; p=$(grep "sed -En '/^### " "$2")
  if [ "$(grep -c . <<<"$p")" == 1 ] && [ "$(eval "$p" | head -1)" == "$(grep -m1 "^### $3 · " "$DOC")" ]; then ok "$1"; else bad "$1: [$p]"; fi
}
expect_pause() { # expect_pause <kind> <brief>: pauses when the hook says, once, citing no threshold or budgets.md
  has "$1 rules pause when the hook says" "$2" "$PAUSE" 1
  has "$1 rules cite no budgets.md" "$2" "$BUDGET" 0
  has "$1 rules name no 250k" "$2" "250k" 0
}

T="$here/../templates"
expect_rules "the reading template holds the shared paragraph" "$T/standing-rules-reading.txt" 1 1 1 1
for role in implementor planner advisor reviewer; do has "$role template has no reading copy" "$T/standing-rules-$role.txt" "Invoke a skill's entry point" 0; done
SCOUT='the global "Scouts" rule'
for role in implementor planner advisor reviewer; do has "$role template has no scout rule of its own" "$T/standing-rules-$role.txt" "sub-agent" 0; done
for kind in impl advise review plan-expand; do
  b=$(brief --plan "$PLAN" --units U-02 --kind $kind)
  has "$kind brief points at the global scout rule once" "$b" "$SCOUT" 1
  has "$kind brief hands back once, last" "$b" "Hand back once, last" 1
done
b=$(fixbrief --work "$W" --units U-01-fix1 --kind fix)
expect_rules "fix gets the four hygiene rules" "$b" 1 1 1 1
points_at "a plan fix points at its item's section" "$b" U-01
for mode in "--plan $PLAN" "--work $W"; do
  b=$(brief $mode --units GATE-1 --kind run)
  if [ -f "$b" ] && ! grep -q "sed -En" "$b"; then ok "run ($mode) has no section pointer"; else bad "run ($mode): brief [$b]"; fi
  has "run ($mode) has no implementor rules" "$b" "Standing rules:" 0
  has "run ($mode) carries the run contract once" "$b" "$RUN" 1
  has "run ($mode) hands back once, last" "$b" "Hand back once, last" 1
  has "run ($mode) carries the run return once" "$b" "BEES: results=<unit>:<done|blocked>:-" 1
done
for kind in review recheck; do
  if [ $kind == review ]; then b=$(brief --plan "$PLAN" --units U-01 --kind $kind); else b=$(brief --work "$W" --units U-01-fix1 --kind $kind); fi
  expect_rules "$kind gets the first three" "$b" 1 1 1 0
  points_at "$kind points at the item's section" "$b" U-01
  expect_pause "$kind" "$b"
  has "$kind pause returns the unreviewed rest" "$b" "\`Paused: <files and Tests not yet reviewed>\`, verdict \`CHANGES_REQUIRED\`" 1
done

b=$(brief --plan "$PLAN" --units U-02,U-01 --kind impl)
got=$(grep -oE "sed -En '/\^### U-0[0-9] ·" "$b" | grep -oE 'U-0[0-9]' | tr '\n' ' ')
if [ "$got" == "U-02 U-01 " ]; then ok "plan mode points at each named unit only"; else bad "plan mode pointers: [$got]"; fi

b=$(brief --plan "$PLAN" --units U-04.1 --kind impl)
has "a sub-item points at its item's shared context" "$b" "sed -En '/^### U-04 ·" 1
has "a sub-item points at its own section" "$b" "sed -En '/^#### U-04.1 ·" 1

b=$(brief --plan "$PLAN" --units U-04.1.1 --kind impl)
has "a nested sub-item points at every ancestor's context" "$b" "sed -En '/^#### U-04.1 ·/,/^#{1,5} /p'" 1
has "a nested sub-item points at its own section" "$b" "sed -En '/^##### U-04.1.1 ·/,/^#{1,5} /p'" 1

b=$(brief --plan "$PLAN" --units U-01 --kind impl)
expect_rules "impl gets the four hygiene rules" "$b" 1 1 1 1
points_at "impl points at the item's section" "$b" U-01
has "impl points at the section without copying it" "$b" "SECTION-BODY" 0
has "impl copies no section filter" "$b" "SectionTests" 0
has "impl carries its return contract once" "$b" "$RETURN" 1
if echo x | "$SCRIPT" --plan "$PLAN" --units U-01 --kind gate --round 95 >/dev/null 2>&1; then bad "kind gate is gone"; else ok "kind gate is gone"; fi
for kind in fix recheck; do
  if out=$(printf '%s\n' "$REVIEW_FIX" | "$SCRIPT" --plan "$PLAN" --units U-01 --kind $kind --round 94 2>&1); then bad "$kind accepted --plan"
  elif [[ "$out" == *"takes --work"* ]]; then ok "$kind refuses --plan"; else bad "$kind --plan: [$out]"; fi
done
fix_refused() { # fix_refused <name> <stdin> <want-in-error>
  local out
  if out=$(printf '%s\n' "$2" | "$SCRIPT" --work "$W" --units U-07-fix1 --kind fix 2>&1); then bad "$1 accepted"
  elif [[ "$out" == *"needs $3 on stdin"* ]]; then ok "$1 fails naming $3"; else bad "$1: [$out]"; fi
}
fix_refused "fix without Fixes" $'Review: r\nFilter: f' "Fixes:"
fix_refused "fix without Filter" $'Fixes: x\nGate: g' "Filter:"
fix_refused "fix without Review or Gate" $'Fixes: x\nFilter: f' "Review: or Gate:"
if out=$(printf '' | "$SCRIPT" --plan "$PLAN" --units U-07-fix1 --kind fix 2>&1); then bad "fix with nothing accepted"
elif [[ "$out" == *"takes --work"*"needs Fixes:, Filter:, Review: or Gate: on stdin"* ]]; then ok "fix with nothing names every missing input at once"; else bad "fix with nothing: [$out]"; fi
b=$(fixbrief --work "$W" --units U-01-fix2 --kind fix)
while IFS= read -r line; do has "review fix carries [${line%% *}] exactly" "$b" "$line" 1; done <<<"$REVIEW_FIX"
has "review fix carries its return contract once" "$b" "$RETURN" 1
g=$(IN="$GATE_FIX" brief --work "$W" --units GATE-1-fix1 --kind fix)
r=$(IN="$GATE_FIX" brief --work "$W" --units GATE-1-fix1 --kind recheck)
while IFS= read -r line; do
  has "gate repair carries [${line%% *}]" "$g" "$line" 1; has "its recheck carries [${line%% *}]" "$r" "$line" 1
done <<<"$GATE_FIX"
has "gate repair has no item pointer" "$g" "sed -En" 0
has "its recheck has no item pointer" "$r" "sed -En" 0
for kind in review recheck; do
  if [ $kind == review ]; then c=$(brief --work "$W" --units U-09 --kind $kind --codex); else c=$(fixbrief --work "$W" --units U-08-fix1 --kind $kind --codex); fi
  has "codex $kind asks for the whole review in the final message" "$c" "put the whole review there and write no report file" 1
  has "codex $kind writes no report file" "$c" "Report: write" 0
done
has "codex recheck keeps the fix report pointer" "$c" "Fix report: " 1
out=$(echo x | "$SCRIPT" --work "$W" --units U-09 --kind advise --codex 2>&1)
if [[ "$out" == *"--codex is for --kind review or recheck"* ]]; then ok "--codex is refused outside review and recheck"; else bad "--codex for advise: [$out]"; fi
has "a recheck names its fix's newest report" "$(fixbrief --work "$W" --units U-06-fix1 --kind recheck)" "Fix report: $(cd "$W" && pwd -P)/report-U-06-fix1-fix-r91.md" 1
f=$(fixbrief --work "$W" --units U-10-fix1 --kind fix); : > "$(dirname "$f")/report-U-10-fix1-fix-r1.md"
has "an item's recheck finds its fix unit's report" "$(fixbrief --work "$W" --units U-10 --kind recheck)" "Fix report: $(cd "$W" && pwd -P)/report-U-10-fix1-fix-r1.md" 1
for lead in "" $'Fix commits:\n'; do
  case=${lead:+ and an empty Fix commits: line}
  if out=$(printf '%s%s\n' "$lead" "$REVIEW_FIX" | "$SCRIPT" --work "$W" --units U-07-fix1 --kind recheck 2>&1); then bad "a recheck without a fix report$case accepted"
  elif [[ "$out" == *"no report-U-07-fix1-fix-r<N>.md"*"Doc edit:"* ]]; then ok "a recheck without a fix report$case fails naming it"; else bad "recheck without a fix report$case: [$out]"; fi
done
for codex in "" --codex; do unit=${codex:+U-10-fix1}; unit=${unit:-U-07-fix1}
  b=$(round=1; IN=$'Doc edit: '"$DOC"$'\nMAJ-09 quotes: state the hash reviewed\n'"$REVIEW_FIX" brief --work "$W" --units $unit --kind recheck $codex)
  if [ -f "$b" ]; then
    has "a planning recheck$codex points at its plan doc" "$b" "  cat $(cd "$PLAN" && pwd -P)/plan.md" 1
    has "a planning recheck$codex reports its plan doc" "$b" "Reviewed: $DOC (plan doc)" 1
    has "a planning recheck$codex keeps the finding's quote" "$b" "state the hash reviewed" 1
    has "a planning recheck$codex needs no fix report" "$b" "Fix report: " 0
    for code in "hash reviewed," "<hash or range>" "fix diff and"; do has "a planning recheck$codex never asks for the $code" "$b" "$code" 0; done
  else bad "recheck$codex with Doc edit: refused"; fi
done
b=$(IN=$'Fix commits: 0123abcd\n'"$REVIEW_FIX" brief --work "$W" --units U-07-fix1 --kind recheck)
if [ -f "$b" ]; then has "a recheck naming its fix commits needs no fix report" "$b" "Fix report: " 0; else bad "recheck with Fix commits: refused"; fi
has "gate repair carries its return contract once" "$g" "$RETURN" 1
has "gate repair is diagnosed first when its cause is unknown" "$g" "A gate repair whose cause is unknown requires a diagnosis first" 1

ESTIMATE="The item's score is an estimate: more files or work than expected is not a reason to stop."
b=$(brief --plan "$PLAN" --units U-03 --kind impl)
has "impl rules treat the score as an estimate" "$b" "$ESTIMATE" 1
expect_pause impl "$b"
has "impl rules stop only to the advisors" "$b" "report \`Outcome: Needs decision\` (\`Blocked\` after two attempts)" 1
has "impl return vocabulary has no replan" "$b" "<done|blocked|handoff|needs-decision>" 2
has "impl brief has no Sizing field" "$b" "Sizing" 0
has "impl brief derives start and filter from the section" "$b" "start from the files and symbols its Approach names" 1
has "impl brief carries no Start at" "$b" "Start at" 0
has "impl brief carries no Test filter" "$b" "Test filter" 0
if printf 'Piece: U-01 — this piece only\nConflicts: X belongs to another unit\n' | "$SCRIPT" --plan "$PLAN" --units U-01 --kind impl --round 96 >/dev/null; then ok "piece and conflicts alone build a brief"; else bad "piece and conflicts brief failed"; fi
if out=$(printf '' | "$SCRIPT" --plan "$PLAN" --units U-01 --kind impl --round 97 2>&1); then bad "empty stdin accepted"; elif [[ "$out" == *"piece, decisions, conflicts"* ]]; then ok "empty stdin fails naming piece, decisions, conflicts"; else bad "empty stdin: [$out]"; fi
b=$(brief --plan "$PLAN" --units U-01 --kind advise)
expect_rules "advise gets the first three" "$b" 1 1 1 0
has "advise is limited to the approved brief and the owner's rules" "$b" "Decide only within the approved brief and the owner's rules" 1
has "advise has no results BEES line" "$b" "BEES: results" 0
has "advise ends on its advice BEES line" "$b" "BEES: advice=<unit>:<decided|cannot-decide|paused>" 1
has "advise points at the decision table" "$b" "read bees SKILL.md 'Setup' and apply its decision table" 1
has "advise carries no copy of the table" "$b" "costly to undo" 0
row=$(sed -n 's/^Row: //p' "$here/fixtures/report-advise.md")
if sed -n '/^## Setup/,/^## Rules/p' "$here/../SKILL.md" | grep -qF "| $row |"; then ok "advisory fixture names a Setup table row"; else bad "advisory fixture row [$row] is not in Setup's table"; fi
expect_pause advise "$b"
has "advise pause returns what is established" "$b" "write \`Decision: Paused\`, what you established" 1

BRIEF_BLOCK="Brief draft (\`plan\` skill"
EXPAND_BLOCK="Expand (\`plan\` skill"
b=$(brief --plan "$PLAN" --units U-01 --kind plan-expand)
expect_rules "plan-expand gets the four hygiene rules" "$b" 1 1 1 1
has "plan-expand carries the expand block" "$b" "$EXPAND_BLOCK" 1
has "plan-expand keeps the requirements read-only" "$b" "The requirements are read-only" 1
expect_pause plan-expand "$b"
has "plan-expand pause returns the rest as to expand" "$b" "then return the items done and the rest under \`To expand\`" 1
has "plan-expand asks for Covers, Approach and Tests" "$b" "has Covers (its R IDs" 1
has "plan-expand bans report pointers" "$b" "never \"detail in report-…\"" 1
has "plan-expand gives one judged score" "$b" "one judged score for how" 1
has "plan-expand breaks an 8 or 13 into sub-items" "$b" "13 keeps its score and is broken here into sub-items scored 5 or less" 1
has "plan-expand return names the items to expand" "$b" "To expand:" 1
has "plan-expand sends a brief change to the owner" "$b" "Back to owner" 2
has "plan-expand brief points at the unit section" "$b" "sed -En '/^### U-01 ·" 1
has "plan-expand brief carries no implementor estimate rule" "$b" "$ESTIMATE" 0
has "plan-expand brief carries no brief block" "$b" "$BRIEF_BLOCK" 0

b=$(brief --plan "$PLAN" --units U-02 --kind plan-brief)
expect_rules "plan-brief gets the four hygiene rules" "$b" 1 1 1 1
has "plan-brief carries the brief block" "$b" "$BRIEF_BLOCK" 1
has "plan-brief asks for the requirements table" "$b" "write the plan's \`## Requirements\`" 1
has "plan-brief carries no expand block" "$b" "$EXPAND_BLOCK" 0
has "plan-brief brief points at the unit section" "$b" "sed -En '/^### U-02 ·" 1
expect_pause plan-brief "$b"
b=$(brief --work "$TMP/work" --units Q-03 --kind plan-brief)
if [ -f "$b" ] && ! grep -q "sed -En" "$b" && [ "$(count "$b" "$BRIEF_BLOCK")" == 1 ]; then ok "plan-brief needs no plan file"; else bad "plan-brief --work: brief [$b]"; fi
b=$(brief --work "$TMP/fresh/work" --kind plan-brief)
if [[ "$b" == */brief-fresh-plan-brief-r*.txt ]] && [ -f "$b" ]; then ok "plan-brief --work needs no --units"; else bad "plan-brief without --units: [$b]"; fi
if echo x | "$SCRIPT" --plan "$PLAN" --units U-01 --kind plan-ac --round 98 >/dev/null 2>&1; then bad "kind plan-ac is gone"; else ok "kind plan-ac is gone"; fi
if echo x | "$SCRIPT" --plan "$PLAN" --units U-01 --kind plan --round 99 >/dev/null 2>&1; then bad "kind plan is gone"; else ok "kind plan is gone"; fi
names() { # names <kind> <units>: the brief is brief-<units>-<kind>-r<N>.txt and its last Report line names report-<units>-<kind>-r<N>.md beside it
  local b n; b=$(brief --plan "$PLAN" --units "$2" --kind "$1"); n=$(basename "$b")
  if [[ "$n" =~ ^brief-${2//,/_}-$1-r[0-9]+\.txt$ ]] && grep -qF "Report: $(dirname "$b")/$(sed 's/^brief-/report-/; s/\.txt$/.md/' <<<"$n")" "$b"; then ok "$1 brief and report are named by unit, kind and round"; else bad "$1 names: [$n]"; fi
}
names plan-brief U-01
names plan-expand U-02,U-03
touch "$W/report-U-04-review-r1.md"
if out=$(echo x | "$SCRIPT" --work "$W" --units U-04 --kind review 2>&1); then bad "an existing report path was accepted"
elif [[ "$out" == *"report-U-04-review-r1.md exists"* ]] && [ ! -f "$W/brief-U-04-review-r1.txt" ]; then ok "an existing report path is refused naming it, writing no brief"
else bad "existing report: [$out]"; fi
r1=$(grep -o 'Report: .*' "$(brief --work "$W" --units U-05.1 --kind review)" | tail -1)
r2=$(grep -o 'Report: .*' "$(brief --work "$W" --units U-05.2 --kind review)" | tail -1)
if [ -n "$r1" ] && [ "$r1" != "$r2" ]; then ok "reviews of two fix units of one item get distinct reports"; else bad "fix-unit reports: [$r1] [$r2]"; fi
for kind in plan-brief plan-expand impl; do
  if out=$(perl -e 'alarm 5; exec @ARGV' "$SCRIPT" --plan "$PLAN" --units U-09 --kind "$kind" --round 99 2>&1 < <(sleep 30)); then
    bad "$kind accepted a unit without a plan section: [$out]"
  elif [[ "$out" == *"section for U-09"* ]]; then
    ok "$kind rejects a unit without a plan section"
  else
    bad "$kind missing section: [$out]"
  fi
done
REQ_PLAN="$TMP/req-plan"; mkdir "$REQ_PLAN"
printf '# Plan\n\n## Requirements\n\n| ID | | Requirement | Why | Check |\n|---|---|---|---|---|\n| R1 | must | REQ-BODY | why | test |\n\n## Items\n\n### S-01 · item\n\n**Covers:** R1\n' > "$REQ_PLAN/plan.md"
REQ_POINTER="sed -En '/^## Requirements/,/^## /p'"
b=$(brief --plan "$REQ_PLAN" --units EXPAND --kind plan-expand)
has "expansion from a requirements-only plan points at the Requirements" "$b" "$REQ_POINTER" 1
has "expansion from a requirements-only plan creates the items" "$b" "create the items of" 1
has "expansion copies no requirement" "$b" "REQ-BODY" 0
for kind in impl review; do
  b=$(brief --plan "$REQ_PLAN" --units S-01 --kind $kind)
  has "$kind on a requirements plan points at the Requirements" "$b" "$REQ_POINTER" 1
  has "$kind on a requirements plan takes its Covers as acceptance" "$b" "the requirements its Covers names" 1
done
if out=$(echo x | "$SCRIPT" --plan "$REQ_PLAN" --units S-09 --kind impl --round 99 2>&1); then bad "impl on a requirements plan accepted a missing item"
elif [[ "$out" == *"section for S-09"* ]]; then ok "impl on a requirements plan rejects a missing item"; else bad "requirements plan missing item: [$out]"; fi
BATCH_PLAN="$TMP/batch-plan"; mkdir "$BATCH_PLAN"
printf '# Batch\n\n### B-01 · fix\n\n**Covers:** GAME-01 · BUG-001\n> BUG-001 · quoted row\n' > "$BATCH_PLAN/plan.md"
for fixture in "$PLAN:U-04" "$BATCH_PLAN:B-01"; do
  for kind in impl review; do
    b=$(brief --plan "${fixture%:*}" --units "${fixture#*:}" --kind $kind)
    has "$kind on $(basename "${fixture%:*}") needs no Requirements section" "$b" "$REQ_POINTER" 0
    has "$kind on $(basename "${fixture%:*}") reads its section's own acceptance" "$b" "the section's own fields" 1
  done
done
for ref in "brief-U-01-impl-r1.txt:1" "lane-brief-ui.txt:0"; do
  if out=$(IN="See ${ref%:*}." brief --plan "$PLAN" --units U-04 --kind impl 2>&1); then refused=0; else refused=1; fi
  if [ $refused == "${ref#*:}" ] && { [ $refused == 0 ] || [[ $out == *"points into another brief"* ]]; }; then ok "stdin naming ${ref%:*}: refused=$refused"; else bad "stdin naming ${ref%:*}: [$out]"; fi
done
AUDIT_IN=$'Audit: ~/.claude/skills/codex-review/templates/alignment-audit-prompt.txt\nTarget: 0123abcd, rules docs/rules/process.md, commits U-01 U-02, log /r/plan/log.md'
b=$(IN="$AUDIT_IN" brief --work "$W" --units AUDIT --kind review)
has "--work audit carries the reviewer standing rules" "$b" "Never edit, never run anything that writes to a project." 1
has "--work audit points at the audit prompt" "$b" "alignment-audit-prompt.txt" 1
has "--work audit needs no plan section" "$b" "sed -En" 0
# Entry mode on the real work tool: a lone ticket briefs an advisor from the ticket alone; planner kinds still need a plan.
. "$here/fixtures/tool-home.sh"
export TMPDIR="$TMP" WORK_ACTOR=bees-test
R="$TMP/repo"; git init -q -b main "$R" && git -C "$R" commit -q --allow-empty -m init && register "$R"
id=$(cd "$R" && "$here/../scripts/work" file task lone | sed -n 's/^filed \([^ ]*\) .*/\1/p')
b=$(cd "$R" && "$SCRIPT" --entry "$id" --kind advise < /dev/null | head -1 | sed 's/ · .*//')
has "entry advise reads the ticket" "$b" "work show $id" 1
has "entry advise carries the advisor rules" "$b" "You answer a question meant for the owner" 1
has "entry advise has no results BEES line" "$b" "BEES: results" 0
b=$(cd "$R" && echo "Objective: x." | "$SCRIPT" --entry "$id" --kind impl | head -1 | sed 's/ · .*//')
if [ "$b" == "$(cd "$R" && pwd -P)/docs/attachments/$id/brief-$id-impl-r1.txt" ] && [ -f "$b" ]; then ok "entry defaults --units to the entry and writes in its attachments dir"; else bad "entry without --units: [$b]"; fi
if out=$(cd "$R" && "$SCRIPT" --entry "$id" --units "$id" --kind plan-brief < /dev/null 2>&1); then
  bad "entry plan-brief accepted: [$out]"
elif [[ $out == *"other kinds need a plan"* ]]; then
  ok "entry plan-brief is refused"
else
  bad "entry plan-brief: [$out]"
fi
exit $fail
