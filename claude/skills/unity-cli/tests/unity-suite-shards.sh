#!/usr/bin/env bash
# Offline test for `unity-suite --shards`: a stub editor binary stands in for the shard runner. A
# missing shard is seeded as a git checkout with the runner installed, mirroring the project's
# outside file: packages and --mirror paths beside it, and its .claude/ mirrored; the shard reports and the
# explicit tests merge into one report, cases sharing one reported name included, which also becomes the next run's -timings; a filtered
# run merges its durations into them instead; --filter and --category reach every shard. A duplicate
# test, a shard without a report, shards listing different tests, a crashed or hung shard editor, a
# failed suite and an occupied shard fail the run; a shard killed at its timeout names the tests
# it did not finish; stopping the run stops its editors; the editors start under the launch lock and free it
# once running. Every sharded run, failed or not, and an unsharded
# run with a report end with their timing lines.
set -uo pipefail
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/scripts/unity-suite"
TMP=$(mktemp -d); trap 'pkill -KILL -f "$TMP/" 2>/dev/null; rm -rf "$TMP"' EXIT
SRC="$TMP/src/GameCore"; ROOT="$TMP/shards (1)+"
mkdir -p "$SRC/ProjectSettings" "$SRC/Assets/Editor" "$SRC/Packages" "$SRC/Library" "$TMP/home/.unity/bin" "$TMP/Unity.app/Contents/MacOS"
echo "m_EditorVersion: 1.0f1" >"$SRC/ProjectSettings/ProjectVersion.txt"
touch "$SRC/Assets/Editor/Tool.cs" "$SRC/Library/warm"
mkdir -p "$SRC/.claude/skills/x" && touch "$SRC/.claude/skills/x/new.md"
mkdir -p "$TMP/src/Shared/pkg" "$TMP/src/docs/ui" && touch "$TMP/src/Shared/pkg/package.json" "$TMP/src/docs/ui/spec.yaml"
echo '{"dependencies":{"shared":"file:../../Shared/pkg","abs":"file:/opt/pkg","reg":"1.0.0"}}' >"$SRC/Packages/manifest.json"

# The stub CLI: no editor open, and an unsharded `unity test` writes a one-assembly report.
cat >"$TMP/home/.unity/bin/unity" <<EOF
#!/usr/bin/env bash
case \$1 in
  status) echo '{"data":{}}';;
  test) while [[ \$# -gt 0 ]]; do [[ \$1 == --output ]] && out=\$2; shift; done
        echo '<test-run total="1" passed="1" duration="3"><test-suite type="Assembly" duration="2.5"><test-case fullname="A.a" result="Passed"/></test-suite></test-run>' >"\$out";;
  *) echo '{"data":{"items":[{"version":"1.0f1","location":"$TMP/Unity.app"}]}}';;
esac
EOF
# The stub runner: shard 1 runs A.a, shard 2 B.b, shard 3 of 3 C.c, a single shard both A.a and B.b; it
# writes its project's package resolution export. STUB picks shard 2's misbehaviour: dup also
# runs A.a, none writes nothing, drift lists and runs C.c in place of B.b, unplanned runs X.y in
# place of B.b, crash and exit2 exit 3 and 2 after a passing report, hang never ends and ignores
# SIGTERM; stalepkgs leaves shard 2's package resolution export unwritten; alike lists B.b as two cases that report under one name; slow plans B.b and B.c, finishes B.b and hangs in B.c; suitefail fails shard 1's suite in its teardown; dupexplicit lists E.x twice.
cat >"$TMP/Unity.app/Contents/MacOS/Unity" <<'EOF'
#!/usr/bin/env bash
echo "$*" >>"${STUB_ARGS:?}"
while [[ $# -gt 0 ]]; do case $1 in -shard) k=${2%/*} n=${2#*/}; shift 2;; -shardOut) out=$2; shift 2;; -projectPath) project=$2; shift 2;; -logFile) log=$2; shift 2;; *) shift;; esac; done
[[ $k == 2 && $STUB == stalepkgs ]] || { mkdir -p "$project/Library/PackageManager" && touch "$project/Library/PackageManager/workspace-packages.json"; }
if [[ $k == 2 ]]; then
  case $STUB in
    none) exit 3;;
    hang) echo "hung run ${HANG_MARK:-1}" >"$log"; trap '' TERM; while :; do sleep 1; done;;
  esac
fi
case $k/$n in 1/1) tests="A.a B.b";; 1/*) tests=A.a;; 2/*) tests=B.b;; *) tests=C.c;; esac
all='"A.a","B.b","E.x"' explicit='"E.x"' total=3
[[ $n == 3 ]] && { all='"A.a","B.b","C.c","E.x"' total=4; }
if [[ $k == 2 && $STUB == slow ]]; then
  echo '{"total":4,"allTests":["A.a","B.b","B.c","E.x"],"explicitTests":["E.x"],"tests":["B.b","B.c"]}' >"$out.plan.json"
  printf 'start B.b\nend B.b\nstart B.c\n' >"$out.progress"
  while :; do sleep 1; done
fi
[[ $k == 2 && $STUB == dup ]] && tests="B.b A.a"
[[ $STUB == alike ]] && { all='"A.a","B.b(x GeneratedTestCase2)","B.b(x)","E.x"' total=4; }
[[ $k == 2 && $STUB == alike ]] && tests='B.b(x) B.b(x_GeneratedTestCase2)'
[[ $k == 2 && $STUB == drift ]] && { tests=C.c; all='"A.a","C.c","E.x"'; }
[[ $STUB == dupexplicit ]] && { all='"A.a","B.b","E.x","E.x"' explicit='"E.x","E.x"' total=4; }
planned=${tests// /\",\"}
echo "{\"total\":$total,\"allTests\":[$all],\"explicitTests\":[$explicit],\"tests\":[\"${planned//_/ }\"]}" >"$out.plan.json"
tests=${tests//_GeneratedTestCase2/}
[[ $k == 2 && $STUB == unplanned ]] && tests=X.y

suite=Passed; [[ $k == 1 && $STUB == suitefail ]] && suite='Failed" site="TearDown'
{ echo "<test-run duration=\"$k\"><test-suite type=\"Assembly\" duration=\"$k.5\" fullname=\"S$k\" result=\"$suite\"><failure><message>teardown threw</message></failure>"
  for t in $tests; do echo "<test-case fullname=\"$t\" result=\"Passed\" duration=\"${DUR:-0.5}\"/>"; done
  echo '</test-suite></test-run>'; } >"$out"
[[ $k == 2 && $STUB == crash ]] && exit 3
[[ $k == 2 && $STUB == exit2 ]] && exit 2
exit 0
EOF
chmod +x "$TMP/home/.unity/bin/unity" "$TMP/Unity.app/Contents/MacOS/Unity"

run() { HOME="$TMP/home" STUB_ARGS="$TMP/args" STUB=$1 exec "$SCRIPT" "$SRC" --shards 2 --shard-root "$ROOT" --mirror docs/ui --output "$TMP/report.xml" "${@:2}"; }
suite() { run "$@" 2>&1; }
editors() { pgrep -f "$TMP/Unity.app" >/dev/null; }
fail() { echo "FAIL $1"; printf '%s\n' "$out"; exit 1; }
# shard_timing <k> <test>: shard k's timing line carries that test time and an overhead of wall − test.
shard_timing() {
  [[ $out =~ "timing: shard $1: test $2 · overhead "(-?[0-9.]+ s|n/a)" · wall "([0-9.]+)" s" ]] || return 1
  [[ $2 == n/a ]] && { [[ ${BASH_REMATCH[1]} == n/a ]]; return; }
  python3 -c 'import sys; t, o, w = map(float, sys.argv[1:]); sys.exit(abs(w - t - o) > 0.11)' "${2% s}" "${BASH_REMATCH[1]% s}" "${BASH_REMATCH[2]}"
}

out=$(suite ok); code=$?
[[ $code == 0 && $out == *"2/3 passed, 0 failed, 1 skipped"* ]] || fail "merged run (exit $code)"
grep -q 'fullname="E.x" name="E.x" result="Skipped" label="Explicit"' "$TMP/report.xml" || fail "explicit test in the report"
echo "ok   two shards and an explicit test merge into one report"
shard_timing 1 "1.0 s" && shard_timing 2 "2.0 s" \
  && [[ $out =~ "timing: total test 4.0 s (sum of assembly durations) · slowest shard test 2.0 s · run wall "[0-9.]+" s" ]] \
  || fail "timing lines"
echo "ok   each shard prints its test, overhead (wall − test) and wall, and the run its summed assembly time and wall"
git -C "$ROOT/shard-2" rev-parse -q --verify HEAD >/dev/null && [[ -f "$ROOT/shard-2/GameCore/Library/warm" && -f "$ROOT/shard-2/GameCore/Assets/Editor/Tool.cs" \
   && -f "$ROOT/shard-2/GameCore/Assets/UnitySuiteShardRunner/ShardRunner.cs" ]] || fail "seeded shard layout"
echo "ok   a missing shard is seeded: git checkout with a HEAD, cloned Library, synced sources, runner installed"
[[ -f "$ROOT/shard-2/Shared/pkg/package.json" && -f "$ROOT/shard-2/docs/ui/spec.yaml" ]] || fail "mirrored outside paths"
echo "ok   an outside file: package and a --mirror path sit beside each shard's copy, as beside the project"
grep -q -- '-timings' "$TMP/args" && fail "first run passed -timings"
rm "$TMP/args" "$SRC/Assets/Editor/Tool.cs" "$TMP/src/docs/ui/spec.yaml"
mkdir -p "$ROOT/shard-1/GameCore/.claude/skills/x" && touch "$ROOT/shard-1/GameCore/.claude/skills/x/old.md"
out=$(suite ok) || fail "second run"
[[ -f "$ROOT/timings.xml" ]] && grep -q -- "-timings " "$TMP/args" && ! grep -q -- "-timings $ROOT/" "$TMP/args" \
  || fail "second run did not time from a snapshot of the last report, stored in the shard root outside git"
[[ ! -e "$ROOT/shard-1/GameCore/Assets/Editor/Tool.cs" && ! -e "$ROOT/shard-1/docs/ui/spec.yaml" && -f "$ROOT/shard-1/GameCore/Assets/UnitySuiteShardRunner/ShardRunner.cs" ]] \
  || fail "resync deletes removed sources and keeps the runner"
[[ -f "$ROOT/shard-1/GameCore/.claude/skills/x/new.md" && ! -e "$ROOT/shard-1/GameCore/.claude/skills/x/old.md" ]] \
  || fail "resync mirrors the project's .claude/"
echo "ok   the next run times its split from the last report, resync deletes removed sources and mirrors, and keeps the runner"
rm -rf "$SRC/.claude"
out=$(suite ok) || fail "run after removing the project's .claude/"
for k in 1 2; do
  [[ ! -e "$ROOT/shard-$k/GameCore/.claude" \
    && -f "$ROOT/shard-$k/GameCore/Library/warm" \
    && -f "$ROOT/shard-$k/GameCore/Assets/UnitySuiteShardRunner/ShardRunner.cs" ]] \
    && git -C "$ROOT/shard-$k" rev-parse -q --verify HEAD >/dev/null \
    || fail "removing .claude/ clears stale skills and preserves the warm shard"
done
out=$(suite ok) || fail "repeat run without the project's .claude/"
echo "ok   a missing .claude/ clears stale skills and supports subsequent runs"

sed -i '' 's|<test-case fullname="A.a"|<test-case fullname="Z.z" duration="7"/>&|' "$ROOT/timings.xml"; rm "$TMP/args"
out=$(DUR=0.9 suite ok --filter 'A|B' --category Integration --build-target Android) || fail "filtered run"
[[ $(grep -c -- "-buildTarget Android -executeMethod" "$TMP/args") == 2 ]] || fail "build target reaches both shards"
[[ $(grep -c -- "-shardFilter A|B -shardCategory Integration" "$TMP/args") == 2 ]] || fail "filter and category reach both shards"
grep -q 'fullname="Z.z" duration="7"' "$ROOT/timings.xml" && grep -q 'fullname="A.a" duration="0.9"' "$ROOT/timings.xml" \
  || fail "a filtered run merges its durations into the timings"
out=$(suite ok --category 'A || B'); [[ $? == 2 && $out == *"one --category"* ]] || fail "category expression refused"
echo "ok   --filter and --category reach every shard, merge their durations into the timings, and take one category"

out=$(suite ok --mirror ../outside); code=$?
[[ $code == 2 && $out == *"is outside $TMP/src, the most a shard mirrors"* ]] || fail "mirror outside the parent (exit $code)"
out=$(suite ok --mirror docs/missing); code=$?
[[ $code == 2 && $out == *"docs/missing does not exist"* ]] || fail "missing mirror (exit $code)"
echo "ok   a mirror path outside the project's parent, or missing, fails the run before any editor starts"

out=$(suite alike); code=$?
[[ $code == 0 && $out == *"3/4 passed, 0 failed, 1 skipped"* ]] || fail "cases sharing a reported name (exit $code)"
echo "ok   parameterized cases listed apart but reported under one name merge as each ran once"
out=$(suite dup); code=$?
[[ $code == 2 && $out == *"duplicate: A.a ran 2 times, listed 1"* ]] || fail "duplicate (exit $code)"
echo "ok   a test run by two shards fails the run"
out=$(suite none); code=$?
[[ $code == 2 && $out == *"shard 2 wrote no report"* ]] || fail "missing report (exit $code)"
shard_timing 1 "1.0 s" && shard_timing 2 n/a && [[ $out == *"timing: total test 1.5 s (sum of assembly durations, 1 without a report)"* ]] \
  || fail "timing without a report"
echo "ok   a shard without a report fails the run, and still prints its timing and the total"

out=$(suite drift); code=$?
[[ $code == 2 && $out == *"shard 2: its test list differs from shard 1's"* ]] || fail "same-count test list drift (exit $code)"
echo "ok   shards that list different tests of the same count fail the run"
out=$(suite unplanned); code=$?
[[ $code == 2 && $out == *"unplanned tests ran: ['X.y']"* ]] || fail "unplanned test (exit $code)"
echo "ok   a shard that ran a test it did not plan fails the run"
out=$(suite dupexplicit); code=$?
[[ $code == 2 && $out == *"shard 1: invalid or duplicate test inventory"* ]] || fail "duplicate explicit test (exit $code)"
echo "ok   a test listed twice fails the run, even an explicit one"
out=$(suite exit2); code=$?
[[ $code == 1 ]] || fail "test-failure exit with a passing report (exit $code)"
echo "ok   a shard editor reporting a test failure fails the run, though its report passed"
out=$(suite crash); code=$?
[[ $code == 2 && $out == *"crashed or timed out"* ]] || fail "crash after the report (exit $code)"
echo "ok   a shard editor that crashes after writing its report fails the run"
start=$SECONDS; out=$(suite hang --timeout 2); code=$?
[[ $code == 2 && $out == *"shard 2 timed out after 2s"* ]] && (( SECONDS - start < 8 )) && ! editors \
  || fail "hung editor that ignores SIGTERM (exit $code, $((SECONDS - start)) s)"
shard_timing 2 n/a && [[ $out == *"timing: total test 1.5 s"* ]] || fail "timing of a timed-out shard"
archive=$(sed -n 's/^shard 2 timed out after 2s; log: //p' <<<"$out")
[[ $archive == */shard-2/*/Logs/timeout-*.log ]] && grep -qx "hung run 1" "$archive" || fail "timed-out shard archives its editor log ($archive)"
sleep 1; out=$(HANG_MARK=2 suite hang --timeout 2)
[[ $(<"$archive") == "hung run 1" && $out == *"; log: "*timeout-*.log* && $out != *"$archive"* ]] || fail "a later timeout keeps the first archive"
echo "ok   a hung shard editor is killed at the timeout and fails the run, and still prints its timing and the total"
echo "ok   a timed-out shard's editor log is archived where the next run of that shard leaves it unchanged"
out=$(suite slow --timeout 2); code=$?
[[ $code == 2 && $out == *"shard 2 did not finish 1 of its planned tests; stopped in B.c"* ]] \
  && grep -qx B.c "$ROOT"/shard-2/GameCore/Logs/unity-suite-shard-*.xml.unfinished || fail "timed-out shard names its unfinished tests (exit $code)"
echo "ok   a shard killed at its timeout names the test it stopped in and the tests it did not finish"
out=$(suite suitefail); code=$?
[[ $code == 1 && $out == *"FAIL S1"* && $out == *"teardown threw"* ]] || fail "suite-only failure (exit $code)"
echo "ok   a suite that fails in its teardown fails the run, though its tests passed"

run hang >/dev/null 2>&1 & pid=$!
for _ in {1..50}; do editors && break; sleep 0.1; done
kill -TERM "$pid"; wait "$pid"; sleep 1
editors && { out="editor still running after the run was stopped"; fail "termination cleanup"; }
echo "ok   stopping the run stops its shard editors"

# lock <seconds>: another launcher takes the launch lock within 1 s and holds it that long.
lock() { HOME="$TMP/home" UNITY_LAUNCH_LOCK_WAIT=1 bash -c 'source "$1" && launch_lock_take && sleep "$2"' _ "${SCRIPT%/*}/launch-lock.sh" "$1"; }
lock 2 & holder=$!; sleep 0.5
run hang >/dev/null 2>&1 & pid=$!
sleep 1; editors && { out="a shard editor started while another launcher held the lock"; fail "launch lock"; }
wait "$holder"
for _ in {1..50}; do editors && break; sleep 0.1; done
out=$(lock 0 2>&1) || fail "launch lock still held while the shard editors run"
kill -TERM "$pid"; wait "$pid"; sleep 1
echo "ok   shard editors start only once another launcher frees the launch lock, and free it while they run"

HOME="$TMP/home" bash -c 'source "$1" && launch_lock_take && launch_lock_detached sleep 3' _ "${SCRIPT%/*}/launch-lock.sh"
out=$(lock 0 2>&1) || fail "a detached child kept the launch lock after its launcher exited"
echo "ok   a child started by launch_lock_detached does not hold the launch lock"

mkdir -p "$TMP/held"; printf '#!/usr/bin/env bash\nsleep 30\n' >"$TMP/held/Unity"; chmod +x "$TMP/held/Unity"
"$TMP/held/Unity" -batchmode -projectPath "$ROOT/shard-1/GameCore" -logFile x & held=$!
out=$(suite ok); code=$?; kill "$held"
[[ $code != 0 && $out == *"shard-1/GameCore is held by a running editor"* ]] || fail "occupied shard (exit $code)"
echo "ok   a shard held by a batch editor is refused, its path read literally, not as a regex"

out=$(HOME="$TMP/home" "$SCRIPT" "$SRC" --output "$TMP/single.xml" 2>&1); code=$?
[[ $code == 0 && $out =~ "timing: total test 2.5 s (sum of assembly durations) · run wall "[0-9.]+" s" && $out != *"timing: shard"* ]] \
  || fail "unsharded timing (exit $code)"
echo "ok   an unsharded run prints the total timing line"

# --checkout: three worktrees of one commit, each a GameCore project whose runner paths are ignored.
REPO="$TMP/repo"; G="git -c user.name=t -c user.email=t@t -c commit.gpgsign=false -C $REPO"
for p in GameCore Unity/Game; do
  mkdir -p "$REPO/$p/ProjectSettings" "$REPO/$p/Assets/Editor" "$REPO/$p/Packages" && cp "$SRC/ProjectSettings/ProjectVersion.txt" "$REPO/$p/ProjectSettings/"
  echo tool >"$REPO/$p/Assets/Editor/Tool.cs"; printf '%s\n' "/$p/Library/" "/$p/Logs/" "/$p/Assets/UnitySuiteShardRunner/" "/$p/Assets/UnitySuiteShardRunner.meta" >>"$REPO/.gitignore"
done
mkdir -p "$REPO/Other/ProjectSettings" "$REPO/Packages/foo" "$REPO/Packages/bar" && cp "$SRC/ProjectSettings/ProjectVersion.txt" "$REPO/Other/ProjectSettings/"
echo foo >"$REPO/Packages/foo/package.json"; echo bar >"$REPO/Packages/bar/package.json"
echo "{\"dependencies\":{\"foo\":\"file:../../Packages/foo\",\"bar\":\"file:$TMP/lane-1/Packages/bar\"}}" >"$REPO/GameCore/Packages/manifest.json"
echo '{"dependencies":{"foo":"file:../../../Packages/foo"}}' >"$REPO/Unity/Game/Packages/manifest.json"
$G init -q && $G add -A && $G commit -q --no-verify -m one || exit 1
for k in 1 2 3; do $G worktree add -q --detach "$TMP/lane-$k" || exit 1; done
L1="$TMP/lane-1/GameCore" L2="$TMP/lane-2/GameCore" L3="$TMP/lane-3/GameCore"; ALL=(--checkout "$L1" --checkout "$L2" --checkout "$L3")
STORE="$REPO/.git/unity-suite/timings/GameCore.xml"
runc() { HOME="$TMP/home" STUB_ARGS="$TMP/args" STUB=$1 "$SCRIPT" --output "$TMP/creport.xml" "${@:2}" 2>&1; }
refused() {                          # refused <message> <runc args>...: exit 2 with <message>, no editor, no runner
  rm -f "$TMP/args"; out=$(runc "${@:2}"); local code=$?
  [[ $code == 2 && $out == *"$1"* && ! -e "$TMP/args" && ! -e "$L1/Assets/UnitySuiteShardRunner" && ! -e "$L2/Assets/UnitySuiteShardRunner" \
    && ! -e "$L3/Assets/UnitySuiteShardRunner" ]]
}

refused "names a project twice" ok "${ALL[@]}" --checkout "$L2/." || fail "duplicate checkout"
refused "takes no --shard-root" ok "${ALL[@]}" --shard-root "$ROOT" && refused "takes no --shard-root or --mirror" ok "${ALL[@]}" --mirror docs/ui \
  && refused "one shard per checkout: --shards 3" ok "${ALL[@]}" --shards 2 && refused "must be the first --checkout" ok "$L2" "${ALL[@]}" \
  || fail "flags refused with --checkout"
$G commit -q --no-verify --allow-empty -m two
refused "is not at" ok "${ALL[@]}" --checkout "$REPO/GameCore" || fail "checkout at another commit"
refused "is not the project GameCore/" ok "${ALL[@]}" --checkout "$TMP/lane-3/Other" || fail "checkout of another project"
touch "$L3/Assets/new.cs"
refused "has uncommitted or untracked files" ok "${ALL[@]}" || fail "dirty checkout"
rm "$L3/Assets/new.cs"; echo changed >"$TMP/lane-3/Packages/foo/package.json"
refused "has uncommitted or untracked files" ok "${ALL[@]}" || fail "dirty file: package of a checkout"
git -C "$TMP/lane-3" checkout -q -- Packages/foo/package.json; echo changed >"$TMP/lane-1/Packages/bar/package.json"
refused "has uncommitted or untracked files" ok "${ALL[@]}" || fail "dirty absolute file: package of the first checkout"
git -C "$TMP/lane-1" checkout -q -- Packages/bar/package.json; NESTED=(--checkout "$TMP/lane-1/Unity/Game" --checkout "$TMP/lane-2/Unity/Game")
out=$(runc ok "${NESTED[@]}") || fail "clean nested checkout with a package above its parent"
echo changed >"$TMP/lane-2/Packages/foo/package.json"
refused "has uncommitted or untracked files" ok "${NESTED[@]}" || fail "dirty package above a nested checkout's parent"
git -C "$TMP/lane-2" checkout -q -- Packages/foo/package.json; printf '%s\n' .gitignore '!/UnitySuiteShardRunner.meta' >"$L3/Assets/.gitignore"; touch "$TMP/lane-3/sibling.txt"
refused "add an ignore rule for Assets/UnitySuiteShardRunner/ and Assets/UnitySuiteShardRunner.meta" ok "${ALL[@]}" || fail "runner path not ignored, or a dirty sibling folder refused"
rm "$L3/Assets/.gitignore" "$TMP/lane-3/sibling.txt"
ln -s /nonexistent "$L3/Assets/UnitySuiteShardRunner.meta"
refused "UnitySuiteShardRunner.meta is a symlink" ok "${ALL[@]}" || fail "ignored runner meta symlink"
rm "$L3/Assets/UnitySuiteShardRunner.meta"
mkdir -p "$L1/Logs/earlier" && echo earlier >"$L1/Logs/earlier/out.xml" && touch -t 200101010000 "$L1/Logs/earlier/out.xml"
before=$(stat -f '%m %z' "$L1/Logs/earlier/out.xml")
refused "is not the project GameCore/" ok "${ALL[@]}" --checkout "$TMP/lane-3/Other" --output "$L1/Logs/earlier/out.xml" \
  && [[ $(stat -f '%m %z' "$L1/Logs/earlier/out.xml") == "$before" ]] && refused "is not the project GameCore/" ok "${ALL[@]}" --checkout "$TMP/lane-3/Other" \
  --output "$TMP/no-such-dir/out.xml" && [[ ! -e "$TMP/no-such-dir" ]] || fail "a refused checkout run touched its --output"
rm -r "$L1/Logs/earlier"
$G worktree add -q --detach "$TMP/tracked" HEAD~1 && T="$TMP/tracked/GameCore" && mkdir -p "$T/Assets/UnitySuiteShardRunner" \
  && echo mine >"$T/Assets/UnitySuiteShardRunner/ShardRunner.cs" && touch -t 200101010000 "$T/Assets/UnitySuiteShardRunner/ShardRunner.cs" \
  && git -C "$TMP/tracked" add -f GameCore/Assets/UnitySuiteShardRunner/ShardRunner.cs || exit 1
git -c user.name=t -c user.email=t@t -C "$TMP/tracked" commit -q --no-verify -m tracked && touch -t 200101010000 "$T/Assets/UnitySuiteShardRunner/ShardRunner.cs"
before=$(stat -f '%m %z' "$T/Assets/UnitySuiteShardRunner/ShardRunner.cs")
refused "git tracks files under Assets/UnitySuiteShardRunner" ok --checkout "$T" \
  && [[ $(stat -f '%m %z' "$T/Assets/UnitySuiteShardRunner/ShardRunner.cs") == "$before" && $(cat "$T/Assets/UnitySuiteShardRunner/ShardRunner.cs") == mine ]] \
  || fail "force-tracked runner file"
echo "ok   --checkout refuses, before any editor starts or runner is written: a checkout named twice, --shard-root, --mirror, a mismatching --shards or <project>, another commit or project, a dirty checkout, unignored or symlinked runner paths and a tracked runner file, leaving an existing --output file untouched"

touch -t 200101010000 "$L2/Assets/Editor/Tool.cs"; sentinel=$(stat -f '%i %m' "$L2/Assets/Editor/Tool.cs")
heads=$(for k in 1 2 3; do git -C "$TMP/lane-$k" rev-parse HEAD; done)
rm -f "$TMP/args"; out=$(runc ok "${ALL[@]}"); code=$?
[[ $code == 0 && $out == *"3/4 passed, 0 failed, 1 skipped"* && $out == *"shard 1: 1 tests"* && $out == *"shard 2: 1 tests"* && $out == *"shard 3: 1 tests"* ]] \
  && for t in A.a B.b C.c; do [[ $(grep -c "fullname=\"$t\"" "$TMP/creport.xml") == 1 ]] || exit 1; done || fail "three checkouts (exit $code)"
echo "ok   three checkouts at one commit run one shard each into one report with every test once"
[[ -f "$STORE" ]] && ! grep -q -- -timings "$TMP/args" || fail "first checkout run stores its timings in the git common dir"
for k in 1 2 3; do
  [[ -z $(git -C "$TMP/lane-$k" status --porcelain --untracked-files=all) && -f "$TMP/lane-$k/GameCore/Assets/UnitySuiteShardRunner/ShardRunner.cs" ]] || fail "lane-$k left dirty"
done
[[ $(for k in 1 2 3; do git -C "$TMP/lane-$k" rev-parse HEAD; done) == "$heads" && $(stat -f '%i %m' "$L2/Assets/Editor/Tool.cs") == "$sentinel" ]] \
  || fail "checkout HEAD or sources changed"
echo "ok   the checkouts stay clean at their HEAD, with their sources untouched and the ignored runner installed"
rm "$TMP/args"; out=$(runc ok "${ALL[@]}") || fail "second checkout run"
[[ $(grep -c -- "-timings " "$TMP/args") == 3 ]] && ! grep -q -- "-timings $REPO/" "$TMP/args" && ! grep -q -- "-timings $(cd "$REPO" && pwd -P)/" "$TMP/args" \
  || fail "second checkout run reads a snapshot of the store"
echo "ok   the next checkout run times its split from a snapshot of the store in the git common dir"
out=$(runc ok --checkout "$L1"); code=$?
[[ $code == 0 && $out == *"2/3 passed, 0 failed, 1 skipped"* && $out == *"shard 1: 2 tests"* ]] || fail "one checkout (exit $code)"
echo "ok   one checkout runs as a one-shard run"
runo() { HOME="$TMP/home" STUB_ARGS="$TMP/args" STUB=ok "$SCRIPT" --output "$TMP/$1/report.xml" "${ALL[@]}" 2>&1; }
shard_sums() { shasum "$TMP"/lane-{1,2,3}/GameCore/Logs/unity-suite-shard-*; }
out=$(runo gate) && before=$(shard_sums) && out=$(runo lane) \
  && [[ $(ls "$TMP"/lane-{1,2,3}/GameCore/Logs/unity-suite-shard-*.xml | wc -l) -gt $(grep -c '\.xml$' <<<"$before") ]] \
  && diff <(echo "$before") <(shard_sums | grep -Ff <(cut -d' ' -f3- <<<"$before")) >/dev/null \
  || fail "a checkout run to another directory's report.xml changed an earlier run's shard artefacts"
echo "ok   checkout runs to equal basenames in different directories keep each other's shard artefacts"

sed -i '' 's|<test-case fullname="A.a"|<test-case fullname="Z.z" duration="7"/>&|' "$STORE"
out=$(DUR=0.9 runc ok "${ALL[@]}" --filter 'A|B|C') || fail "filtered checkout run"
grep -q 'fullname="Z.z" duration="7"' "$STORE" && grep -q 'fullname="A.a" duration="0.9"' "$STORE" || fail "a filtered checkout run merges into the store"
out=$(runc ok "${ALL[@]}") && ! grep -q Z.z "$STORE" || fail "a full checkout run replaces the store"
echo "ok   a filtered checkout run merges its durations into the store, a full one replaces it"

rm "$L2/Library/PackageManager/workspace-packages.json"
out=$(runc stalepkgs "${ALL[@]}"); code=$?
[[ $code == 2 && $out == *"lane-2/GameCore: package resolution not refreshed"* ]] || fail "stale package resolution (exit $code)"
echo "ok   a checkout whose package resolution was not refreshed fails the run as broken"
cp "$STORE" "$TMP/store"
out=$(runc crash "${ALL[@]}"); code=$?
[[ $code == 2 && $out == *"crashed or timed out"* ]] && cmp -s "$STORE" "$TMP/store" || fail "crashed checkout shard (exit $code)"
out=$(runc exit2 "${ALL[@]}"); code=$?
[[ $code == 1 ]] && cmp -s "$STORE" "$TMP/creport.xml" || fail "checkout shard reporting a failure (exit $code)"
for k in 1 2 3; do [[ -z $(git -C "$TMP/lane-$k" status --porcelain --untracked-files=all) ]] || fail "lane-$k dirty after a failed run"; done
echo "ok   a crashed checkout shard fails the run and keeps the store; a test failure exits 1 and still replaces it; both leave the checkouts clean"
