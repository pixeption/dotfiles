#!/usr/bin/env bash
# The real bees-watch and bees-brief entry points against fixture repos through the skill's work
# wrapper and stub tools, each run at its main's newest commit: a second-stage tool routes plans
# through the tool, a first-stage tool keeps them on the legacy files, an unmigrated repo runs
# without the tool. The tools are clones of BEES_WORK_REPO's main (default ~/code/bees-work); HOME,
# the launcher cache and the tool repos all live in a throwaway directory, so nothing outside it
# changes.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
SCRIPTS="$here/../scripts"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
. "$here/fixtures/tool-home.sh"
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
check() { if eval "$2"; then ok "$1"; else bad "$1: $3"; fi; }

drop_stages() { # drop_stages <from> <to> <message>: commits the tool without the modules of STAGES[from:to]
  local modules
  modules=$(python3 -I -c 'import sys; sys.path.insert(0, sys.argv[1]); from worktool.stages import STAGES
print(" ".join(f"worktool/{m}.py" for s in STAGES[int(sys.argv[2]):int(sys.argv[3])] for m in s.modules))' "$BEES_WORK_REPO" "$1" "$2")
  git -C "$BEES_WORK_REPO" rm -q $modules && git -C "$BEES_WORK_REPO" commit -qm "$3"
}
drop_stages 2 99 "second stage only" || exit 1
TOOL1="$TMP/tool-first"
git clone -q --branch main "$SRC" "$TOOL1" || exit 1
(BEES_WORK_REPO="$TOOL1" drop_stages 1 99 "first stage only") || exit 1

PLAN=$'# Plan\n\n| ID | Item | Status |\n|---|---|---|\n| [X](#x) | Reviewed | ☐ |\n\n## Requirements\n\n| R1 | must |\n\n## Items\n\n### U-01 · first\n\nSECTION-BODY\n'
fixture() { # fixture <dir> [init]: a repo with one commit, its work store initialised when asked
  git init -q -b main "$1" && git -C "$1" commit -q --allow-empty -m init
  [ $# -eq 1 ] || (cd "$1" && "$BEES_WORK_REPO/bin/work" init --project fixture >/dev/null)
}
legacy_plan() { printf '%s' "$PLAN" > "$1/plan.md"; }
tool_of() { [ "$1" == "$S1" ] && echo "$TOOL1" || echo "$BEES_WORK_REPO"; }
brief() { (cd "$1" && export BEES_WORK_REPO="$(tool_of "$1")" && shift && printf 'Objective: test.\n' | "$SCRIPTS/bees-brief" "$@" 2>&1); }
watch() { (cd "$1" && export BEES_WORK_REPO="$(tool_of "$1")" && shift && "$SCRIPTS/bees-watch" "$@" --url http://127.0.0.1:9 2>&1); }

S2="$TMP/second"; fixture "$S2" init
S1="$TMP/first"; fixture "$S1" init
U="$TMP/unmigrated"; fixture "$U"

check route-per-stage '[ "$(cd "$S2" && "$SCRIPTS/bees-route" plan) $(cd "$S1" && BEES_WORK_REPO="$TOOL1" "$SCRIPTS/bees-route" plan) $(cd "$U" && "$SCRIPTS/bees-route" plan)" == "tool unsupported unmigrated" ]' \
  "want tool unsupported unmigrated"
NOJQ="$TMP/nojq"; mkdir -p "$NOJQ"; printf '#!/bin/sh\nexit 127\n' > "$NOJQ/jq"; chmod +x "$NOJQ/jq"
check route-needs-no-jq '[ "$(cd "$S2" && PATH="$NOJQ:$PATH" "$SCRIPTS/bees-route" plan)" == tool ]' "want tool with a broken jq"
NOPY="$TMP/nopy"; mkdir -p "$NOPY/bin"; cp "$SCRIPTS/bees-route" "$NOPY/"; printf '#!/bin/sh\necho {}\n' > "$NOPY/work"; chmod +x "$NOPY/work"
for t in dirname mktemp cat rm; do ln -s "$(command -v $t)" "$NOPY/bin/"; done
out=$(PATH="$NOPY/bin" "$(command -v bash)" "$NOPY/bees-route" plan 2>&1); code=$?
check route-names-missing-python3 '[ $code == 2 ] && [[ "$out" == *"missing dependency python3"* ]]' "exit $code: $out"

# Second stage: the plan and its rounds live in the tool.
W="$TMP/in"; mkdir -p "$W"; printf '%s' "$PLAN" > "$W/plan.md"
(cd "$S2" && "$SCRIPTS/work" plan new p >/dev/null && "$SCRIPTS/work" plan doc put p --from "$W/plan.md" >/dev/null)
: > "$W/review-X-r1.txt"; echo '{}' > "$W/review-X-r1.txt.usage"; : > "$W/review-X-r1.txt.log"
for f in review-X-r1.txt review-X-r1.txt.usage review-X-r1.txt.log; do (cd "$S2" && "$SCRIPTS/work" plan work put p "$W/$f"); done
head=$(git -C "$S2" rev-parse HEAD)
out=$(brief "$S2" --plan p --units U-01 --kind impl); code=$?
listed=$(cd "$S2" && "$SCRIPTS/work" plan work list p)
check tool-brief-stored '[ $code == 0 ] && grep -qx brief-U-01-impl-r1.txt <<<"$listed"' "exit $code: $out"
(cd "$S2" && "$SCRIPTS/work" plan work get p brief-U-01-impl-r1.txt --out "$W/brief.txt")
section=$(grep -m1 "plan show p --doc | sed -En '/^### U-01" "$W/brief.txt")
ready=$(head -1 <<<"$out" | sed 's/ · .*//')
check tool-brief-hands-off-one-ready-file '[ "$(grep -c "^Hand-off: Read $ready and do what it says.$" <<<"$out")" == 1 ] && [ "$(grep -oF "$ready" <<<"$out" | wc -l)" -eq 2 ] && cmp -s "$ready" "$W/brief.txt"' "$out"
check tool-brief-points-through-tool '[ -n "$section" ] && (cd / && eval "$section") | grep -q SECTION-BODY' "pointer: ${section:-none}"
echo FIX-EVIDENCE > "$W/report-U-01-fix1-fix-r1.md"; (cd "$S2" && "$SCRIPTS/work" plan work put p "$W/report-U-01-fix1-fix-r1.md")
out=$(brief "$S2" --work p --units U-01-fix1 --kind recheck); code=$?
fixed=$(grep -o '^Fix report: [^ ]*' "$(head -1 <<<"$out" | sed 's/ · .*//')" | cut -d' ' -f3)
check tool-recheck-fetches-fix-report '[ $code == 0 ] && grep -qx FIX-EVIDENCE "$fixed"' "exit $code: $out"
echo CORRECTED > "$W/report-U-01-fix1-fix-r1.md"; (cd "$S2" && "$SCRIPTS/work" plan work put p "$W/report-U-01-fix1-fix-r1.md")
out=$(brief "$S2" --work p --units U-01-fix1 --kind recheck --round 2); code=$?
fixed=$(grep -o '^Fix report: [^ ]*' "$(head -1 <<<"$out" | sed 's/ · .*//')" | cut -d' ' -f3)
check tool-recheck-reads-republished-fix-report '[ $code == 0 ] && grep -qx CORRECTED "$fixed"' "exit $code: $out"
fix=$(cd "$S2" && printf 'Fixes: x\nReview: r\nFilter: f\n' | "$SCRIPTS/bees-brief" --work p --units U-02-fix1 --kind fix | head -1 | sed 's/ · .*//')
echo LOCAL-EVIDENCE > "$(dirname "$fix")/report-U-02-fix1-fix-r1.md"
mkdir -p "$S2/sub/dir"
out=$(brief "$S2/sub/dir" --work p --units U-02 --kind recheck); code=$?
fixed=$(grep -o '^Fix report: [^ ]*' "$(head -1 <<<"$out" | sed 's/ · .*//')" | cut -d' ' -f3)
check tool-recheck-reads-unpublished-fix-report '[ $code == 0 ] && grep -qx LOCAL-EVIDENCE "$fixed"' "exit $code: $out"
out=$(watch "$S2" --plan p); code=$?
check tool-watch-flags-unreviewed '[ $code == 1 ] && grep -q "^review-X-r1.txt: failed" <<<"$out"' "exit $code: $out"
check tool-read-adds-no-commit '[ "$(git -C "$S2" rev-parse HEAD)" == "$head" ]' "HEAD moved"
lane=$(git -C "$S2" commit-tree "HEAD^{tree}" -p HEAD -m lane) && git -C "$S2" branch lane "$lane"
(cd "$S2" && "$SCRIPTS/work" plan review p X --sha "$lane" --verdict clean --file review-X-r1.txt >/dev/null) || bad "plan review X"
out=$(watch "$S2" --plan p); code=$?
check tool-watch-hides-reviewed '[ $code == 0 ] && grep -q hidden <<<"$out"' "exit $code: $out"
legacy_plan "$S2"
out=$(brief "$S2" --plan plan.md --units U-01 --kind impl); code=$?
check tool-refuses-legacy-path '[ $code == 1 ] && grep -q "plans are on the tool" <<<"$out"' "exit $code: $out"
out=$(watch "$S2" --dir "$S2/plan.work"); code=$?
check tool-watch-refuses-dir '[ $code == 2 ] && grep -q "plans are on the tool" <<<"$out"' "exit $code: $out"

# First stage and unmigrated: plans stay on the legacy files, and a stem says why it cannot route.
for case in "S1:the work tool has no plan commands" "U:this repo is not on the tool"; do
  name=${case%%:*}; repo=${!name}; why=${case#*:}
  legacy_plan "$repo"; head=$(git -C "$repo" rev-parse HEAD)
  out=$(brief "$repo" --plan plan.md --units U-01 --kind impl); code=$?
  check "$name-legacy-brief" '[ $code == 0 ] && grep -q SECTION-BODY <(eval "$(grep -m1 "sed -En .*U-01" "$repo/plan.work/brief-U-01-impl-r1.txt")")' "exit $code: $out"
  : > "$repo/plan.work/review-X-r1.txt"; echo '{}' > "$repo/plan.work/review-X-r1.txt.usage"; : > "$repo/plan.work/review-X-r1.txt.log"
  echo '- [X] review: abc clean' > "$repo/plan.log.md"
  out=$(watch "$repo" --dir "$repo/plan.work"); code=$?
  check "$name-legacy-watch" '[ $code == 0 ] && grep -q hidden <<<"$out"' "exit $code: $out"
  check "$name-no-commit" '[ "$(git -C "$repo" rev-parse HEAD)" == "$head" ]' "HEAD moved"
  out=$(brief "$repo" --plan p --units U-01 --kind impl); code=$?
  check "$name-brief-stem-says-why" '[ $code == 1 ] && grep -qF "$why" <<<"$out"' "exit $code: $out"
  out=$(watch "$repo" --plan p); code=$?
  check "$name-watch-stem-says-why" '[ $code == 2 ] && grep -qF "$why" <<<"$out"' "exit $code: $out"
done

# Entry mode: no plan; the brief points at the entry and its spec, and the orchestrator attaches the report.
E="$TMP/entry"; fixture "$E" init
python3 -I - "$BEES_WORK_REPO" "$E" <<'PY' || bad "spec fixture"
import json, subprocess, sys; sys.path.insert(0, sys.argv[1])
from pathlib import Path
from worktool import config as configs
from worktool.specs import save_spec
from worktool.store import Store
root = Path(sys.argv[2]); config = configs.load(root)
config.update(spec_areas=["UI"], match=dict(config["match"], command=["true"]))
(root / configs.CONFIG).write_text(json.dumps(config))
subprocess.run(["git", "-C", root, "commit", "-qam", "spec areas"], check=True)
save_spec(Store(root), configs.load(root), {"id": "UI-1", "area": "UI", "topic": "layout", "subject": "Spacing",
          "title": "Spacing rule", "strength": "must", "statement": "SPEC-STATEMENT", "except": None,
          "why": "agents get it wrong", "check": None, "origin": {"date": "2026-11-28", "commit": "5102e74"}}, "work: spec UI-1")
PY
id=$(cd "$E" && "$SCRIPTS/work" add task '{"title":"ENTRY-TITLE","specs":["UI-1"]}' | tail -n 1)
head=$(git -C "$E" rev-parse HEAD)
out=$(brief "$E" --entry "$id" --units "$id" --kind impl); code=$?
eb=$(head -1 <<<"$out" | sed 's/ · .*//')
pointed() { (cd "$TMP" && eval "$(grep -m1 "/scripts/work show $1\$" "$eb")"); }
check entry-brief-points-at-entry-and-spec '[ $code == 0 ] && pointed "$id" | grep -q ENTRY-TITLE && pointed UI-1 | grep -q SPEC-STATEMENT' "exit $code: $out"
check entry-brief-holds-no-work-mutation '[ "$(grep -c /scripts/work "$eb")" == 2 ] && [ "$(git -C "$E" rev-parse HEAD)" == "$head" ]' "$(grep /scripts/work "$eb")"
report=$(grep -om1 "[^ ']*/report-$id-impl-r1\.md" "$eb" | head -1); echo REPORT-BODY > "$report"; export BEES_ROUND_HOME="$TMP/rounds"
"$SCRIPTS/bees-round" new e --work-repo "$E" --entry "$id" --branch be --out "$TMP/out-e" >/dev/null || bad "bees-round new --entry"
name=$("$SCRIPTS/bees-round" attach e "$report"); code=$?
(cd "$E" && "$SCRIPTS/work" show "$id" --attachment "$name" --out "$TMP/back.md")
check entry-attach-reads-back-by-id '[ $code == 0 ] && [ "$name" == "${report##*/}" ] && cmp -s "$report" "$TMP/back.md"' "exit $code: $name"

# Cross-repo entry: the code repo C, named in E's repos, is not the store; start claims the entry and
# switches C's lane, a failed switch releases the claim, and review attaches its out-file to the entry.
C="$TMP/code"; fixture "$C"; echo .claude/ >> "$C/.git/info/exclude"; lane="$C/.claude/worktrees/lane-1"
git -C "$C" worktree add -q --detach "$lane"
python3 -I -c 'import json,sys; p=sys.argv[1]; c=json.load(open(p)); c["repos"]={"code": sys.argv[2]}; json.dump(c,open(p,"w"))' "$E/.bees/config.json" "$C"
git -C "$E" commit -qam repos || bad "repos fixture"
id=$(cd "$E" && "$SCRIPTS/work" add task '{"title":"CROSS","specs":["UI-1"]}' | tail -n 1) && (cd "$E" && "$SCRIPTS/work" overlaps >/dev/null) || bad "cross-repo entry"
"$SCRIPTS/bees-round" new x --work-repo "$E" --entry "$id" --repo "$C" --repo-name code --branch bx --out "$TMP/out-x" >/dev/null || bad "bees-round new cross-repo"
entry_acceptance() { # entry_acceptance <kind> <prompt>: looks up the entry and UI-1, and points at no item section, Covers or Tests field
  local f=$2
  check "entry-$1-takes-the-entry-and-its-specs" 'grep -q "/scripts/work show $id\$" "$f" && grep -q "/scripts/work show UI-1\$" "$f" && ! grep -qiE "item.s? section|unit-section|Covers|Tests field" "$f"' "$(grep -iE "work show|section|Covers|Tests field" "$f")"
}
claimed() { (cd "$E" && "$SCRIPTS/work" show "$id" --json) | python3 -c 'import json,sys; print(json.load(sys.stdin)["entry"].get("claim"))'; }
SHIM="$TMP/shim"; mkdir -p "$SHIM"
printf '#!/bin/sh\nfor a; do [ "$a" = switch ] && exit 5; done\nexec %s "$@"\n' "$(command -v git)" > "$SHIM/git"; chmod +x "$SHIM/git"
out=$(PATH="$SHIM:$PATH" "$SCRIPTS/bees-round" start x "$id" lane-1); code=$?
check entry-failed-switch-releases-the-claim '[ $code == 5 ] && [ "$(claimed)" == None ]' "exit $code: $out; claim $(claimed)"
out=$("$SCRIPTS/bees-round" start x "$id" lane-1); code=$?
check entry-start-claims-and-switches '[ $code == 0 ] && [ -f "$out" ] && [ "$(claimed)" != None ] && [ "$(git -C "$lane" branch --show-current)" == "bx/$id" ]' "exit $code: $out"
entry_acceptance impl "$out"
fb=$(cd "$E" && printf 'Fixes: MAJ-01 — x — a.py:1\nReview: r, ids MAJ-01\nFilter: --filter X\n' | BEES_WORK_REPO="$(tool_of "$E")" "$SCRIPTS/bees-brief" --kind fix --entry "$id" --units "$id-fix1" | head -1 | sed 's/ · .*//')
entry_acceptance fix "$fb"
CODEX="$HOME/.claude/skills/codex-implementor/scripts/codex-round"; mkdir -p "${CODEX%/*}"
cat > "$CODEX" <<'STUB'
#!/bin/sh
while [ $# -gt 0 ]; do case $1 in -o) o=$2 ;; -p) p=$2 ;; esac; shift; done
{ echo REVIEW-BODY; cat "$p"; } > "$o"
STUB
chmod +x "$CODEX"
for i in 1 2; do git -C "$lane" commit -q --allow-empty -m "work $i"; done
out=$(TMPDIR="$TMP" "$SCRIPTS/bees-round" review x "$id" "$(git -C "$lane" rev-parse HEAD)"); code=$?
(cd "$E" && "$SCRIPTS/work" show "$id" --attachment "review-$id-r1.txt" --out "$TMP/review-back.txt")
check entry-review-attaches-its-out-file '[ $code == 0 ] && [ "$out" == "$TMP/out-x/review-$id-r1.txt" ] && grep -qx REVIEW-BODY "$TMP/review-back.txt"' "exit $code: $out"
entry_acceptance review "$TMP/review-back.txt"
for n in 2 10; do echo "FIX-R$n" > "$TMP/report-$id-fix1-fix-r$n.md"; "$SCRIPTS/bees-round" attach x "$TMP/report-$id-fix1-fix-r$n.md" >/dev/null || bad "attach fix report r$n"; done
sha=$(git -C "$lane" rev-parse HEAD)
out=$(TMPDIR="$TMP" "$SCRIPTS/bees-round" recheck x "$id-fix1" "$sha" MAJ-01); code=$?
(cd "$E" && "$SCRIPTS/work" show "$id" --attachment "review-$id-fix1-r1.txt" --out "$TMP/recheck-back.txt")
fixed=$(grep -om1 "[^ ']*/report-$id-fix1-fix-r[0-9]*\.md" "$TMP/recheck-back.txt")
entry_acceptance recheck "$TMP/recheck-back.txt"
check entry-recheck-takes-the-newest-attached-fix-report '[ $code == 0 ] && [ "$out" == "$TMP/out-x/review-$id-fix1-r1.txt" ] && grep -qx FIX-R10 "$fixed"' "exit $code: $out; fix report ${fixed:-none}"
out=$(TMPDIR="$TMP" "$SCRIPTS/bees-round" recheck x "$id-fix2" "$sha" MAJ-01 --fix-commits "$sha"); code=$?
check entry-recheck-without-fix-report-names-fix-commits '[ $code == 0 ] && grep -qx "Fix commits: $sha" "$out"' "exit $code: $out"
init=$(git -C "$C" rev-parse main)
want="$TMP/out-x/review-$id-r1.txt.result"$'\n'"$TMP/out-x/land-$id.log"
out=$("$SCRIPTS/bees-round" verdict x "$id" "$sha" clean && "$SCRIPTS/bees-round" land x "$sha"); code=$?
status=$( (cd "$E" && "$SCRIPTS/work" show "$id" --json) | python3 -c 'import json,sys; print(json.load(sys.stdin)["history"][-1]["how"])')
plans=$(cd "$E" && "$SCRIPTS/work" list plans --json)
check entry-verdict-and-land-fast-forward-the-code-repo '[ $code == 0 ] && [ "$out" == "$want" ] && [ "$(git -C "$C" rev-parse main)" == "$sha" ] && [ "$(git -C "$C" rev-list --count "$init..main")" == 2 ] && [ "$status" == closed ] && [ "$plans" == "[]" ]' "exit $code: $out; status $status; plans $plans"

STUB="$TMP/stub"; mkdir -p "$STUB/.local/bin"
printf '#!/bin/sh\necho "$BEES_ACTIVE_SKILL"\n' > "$STUB/.local/bin/bees-work"; chmod +x "$STUB/.local/bin/bees-work"
active=$(HOME="$STUB" BEES_ACTIVE_SKILL="$TMP/other/SKILL.md" "$SCRIPTS/work")
check wrapper-names-bees-over-inherited-skill '[ "$active" -ef "$SCRIPTS/../SKILL.md" ]' "BEES_ACTIVE_SKILL=${active:-unset}"

exit $fail
