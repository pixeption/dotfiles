---
name: unity-cli
description: >-
  Drives Unity through the unity CLI, Pipeline API and editor/test helpers for an edit → recompile → test loop. Use when scripting or iterating on a live Unity editor, running batch tests or builds, managing or upgrading editors and the CLI, or debugging its exit codes.
---

# Unity CLI + Unity Pipeline

> Written for **Unity CLI `1.0.0-beta.17`**, **Pipeline `0.10.0-exp.1`**, **Unity `6000.6.2f1`**.
> Both tools are pre-release and flags move on every upgrade: after any `unity self-update` or
> `unity pipeline upgrade`, trust `unity <cmd> --help`, `unity commands --format json` and
> `unity command --project-path <dir> --detail full --format json` over this file, and fix the file.

Two different things that compose:

| | Unity CLI (`unity`) | Unity Pipeline (`com.unity.pipeline`) |
|---|---|---|
| Form | standalone native binary | Unity package installed into a project |
| Talks to | Unity's release/licensing services, local install root | a **running** Editor over local HTTP |
| Needs an editor running? | no | yes |
| Purpose | install/manage editors, spawn batch-mode editors | drive a live editor: test, author, inspect, iterate |

The CLI is the client, the package is the server: `unity command` only works once the
package is in the target project. Updating the CLI does not update the package, and vice versa.

**Editor commands are grouped**: `unity command <group> <name>` (`unity command editor status`,
`unity command editor.playmode start`). A group is one token, dots included. The dotted form is the same command as one token
(`editor.status`, `editor.playmode.start`), which is what the helpers and this file use, since it
stays one shell word. Project `[CliCommand]`s declared without a group (`ui_*`, `agent_sync`,
`devconsole`) live in `global` and run by bare name. An ungrouped built-in name (`editor_status`,
`run_tests`) fails with exit 13 `REMOTE_COMMAND_NOT_FOUND` naming its replacement; `unity command
--obsolete-command-names` lists them all. Built-in command parameters are kebab-case
(`--filter-type`, `--dry-run`), and an unknown one is refused with exit 2 `INVALID_COMMAND_ARGS`
whose message lists the valid ones. `_common.sh`'s `result_json` ends the calling helper on exit 13
or 2, printing the message, so a helper with an old name or flag fails at once instead of polling.
Offline test: `tests/result-json.sh`.

Everyday verbs: `status`, `open`, `close`, `recompile`, `test`, `run`, `command` (alias
`cmd`), `job`. `unity --help` has the rest (`assets`, `docs`, `pipeline`, `mcp`, `editors`,
`config`, `watch`, `shell`, …), and `unity commands --grep <pattern>` finds a CLI command by
keyword across names, descriptions and options. This repo builds through `game-build`, not `unity build`.
Version-matched API docs: `unity docs GameObject --url` from the project (`--manual`, `--search`,
`--editor-version <v>`).

Run the helpers in `~/.claude/skills/unity-cli/scripts/` by absolute path: `unity-editor`,
`unity-test`, `unity-suite`, `unity-wait` (`_common.sh` is the helper library they source). Prefer
them over a hand-rolled poll loop; the pitfalls below are exactly what they exist to absorb. Invoke
them in normal use; read their source only to maintain or debug them. Offline tests for them are in
`tests/`. Change them in a copy and run `install.sh <this skill dir>` from that copy: it renames each
changed file over the old one, since rewriting a script in place breaks every run of it in flight.

## The loop

```bash
S=~/.claude/skills/unity-cli/scripts P=<project>
$S/unity-editor up "$P"                            # once: open or reuse the live editor
# edit sources
$S/unity-wait --project-path "$P" recompile        # exit 1 prints the compile errors: fix, repeat
$S/unity-test <filter> --project-path "$P"         # exit 1 lists the failing tests: fix, repeat
```

Accept a run only when `unity-test` reported no `FILTER MISMATCH` and `passed/total` is the count you
expect: a filter that matches fewer tests than you meant still goes green. The full suite runs once
at the end, through `unity-suite`.

**Project flag**: live-editor commands (`unity command`, `recompile`, `job`) take
`--project-path <dir>`; `unity assets` takes `--project <dir>`; `unity test`, `open`, `close` and
`run` take the project as a positional argument.

## One driver per project (read this first)

**A Unity resource is a project plus every source directory it resolves to.** Projects whose
resolved sources overlap are one resource. A worktree's `Game/` and `GameCore/` are one resource;
separate worktrees are separate resources.

The resource covers the project's live editor, a batch `unity test`, `unity command`, the
`Temp/UnityLockfile`, its own `Assets/` and every package it resolves by `file:` path (a pinned git
package is immutable, so it adds nothing). A second driver on the same resource fails ("another
instance is running", a refused `test.run`, a mid-reload socket); editing *any* source in it while
another driver holds the editor puts that editor into a broken compile, a domain reload or Safe
Mode. Two drivers that both retry starve each other forever.

The rule is organisational; the `bees` orchestrator assigns resources and nono4u's
`tools/workspace.sh` records who holds one:

- Exactly one agent drives a resource at a time, named in its brief, and no other agent edits
  sources it resolves to while it does.
- A failure because another editor/instance holds the project is **not transient**: end your turn
  and report it. Never wrap it in a loop, a `sleep`, or a "wait for the lock".
- **"Held" means a lock error on *your* project.** `unity status` listing a GUI editor on a
  *different* project is not a held project: batch `unity test` spins its own headless editor.
- **Always name the project.** A bare `unity command <tool>` run outside any project, with no
  `UNITY_PROJECT_PATH` set, connects to the only editor running, whichever project it has open;
  inside a project directory it exits 12 `EDITOR_NOT_RUNNING` naming that project. Pass `--project-path <dir>` on every `unity command`, or `unity run
  <project> --command …` for batch. The helper scripts already do. `unity status --project-path`
  matches an existing directory as exactly that project, and any other value as a substring, so
  pass the full path.
- **No background retry loops, ever.** A `run_in_background` shell that re-launches `unity test`
  on failure keeps firing after the project has moved to someone else and disturbs their editor.
  One attempt in the foreground with a deadline; on failure read the error and decide.

## Bring up an editor: `unity-editor up`

```bash
unity-editor up [project] [--scene <path.unity>] [--windowed]
unity-editor down [project] [--force]
unity-editor restart [project] [--scene <path.unity>] [--windowed]   force-close, then up
unity-editor ensure [project] [--deadline 30]             restart only if it stays silent
```

`up` does, in order: skip `unity open` if `unity status` already shows a live editor for the
project (headless or windowed, whichever it is); otherwise `unity open <project> --args
"-batchmode -automated -logFile <project>/Logs/Editor.log"` and wait for it; `editor.set_auto_tick
--enabled true`; `console.clear`; `scene.open` the `--scene` you named if a different one is
active; report the active scene and its `rootCount`. Why each step exists:

- **Headless by default.** A windowed editor takes the user's focus on every launch, and `open
  -g`/`-j` do not stop it. A `-batchmode` editor started without `-quit` stays up with no window and
  serves every `unity command`, `unity-test`, recompile and `unity-suite` run. `--windowed` opens
  the GUI editor (`--args "-automated"`) for what needs a visible window: someone watching it, or a
  capture of the real screen. `restart` and `ensure` relaunch a windowed editor windowed.
  Offline test: `tests/unity-editor-up.sh`.
- **Launch lock.** `up` launches holding the machine-wide launch lock (`scripts/launch-lock.sh`, a
  sourced helper; `~/.unity/launch.lock`) until the editor process runs, and so do `unity-suite`'s
  shard editors, so two launchers that each checked a host budget cannot both pass the cap. A caller
  that checks a budget first sources the helper and holds the lock across that check and the launch:
  `launch_lock_take`, check, launch, `launch_lock_release`; the launcher it starts reuses the held
  lock and frees it once its editors run. A lock still held after 10 min fails the launch.
- **`-automated`**: without it a modal dialog (import prompt, safe-mode prompt, API updater) can
  block a windowed editor's main thread with nothing to dismiss it, silently hanging every later
  `unity command`. Batch editors can't show modals. Cheap check for a hung command:
  `editor.status`'s `status == "blocked_by_dialog"` names `dialog.title`/`buttons`; `GET /api/dialog`
  is the deeper check.
- **A compile error at launch never answers, so `up` doesn't wait.** A headless editor logs the
  `error CS` lines and exits 1 (it has no Safe Mode); one that exits 1 with no `error CS` lines
  failed its package resolve (see [`reference/upgrades.md`](reference/upgrades.md), sign-in). A windowed one opens into Safe Mode instead:
  the Pipeline server never starts, no descriptor is written, `unity status` shows nothing, and
  every call answers "No Pipeline instance found" while the process is plainly running (`pgrep`).
  `unity-wait ready` checks the editor log between status polls — the `error CS` lines once a
  headless editor's process is gone, `Safe Mode: Only loading a subset of assemblies` for a
  windowed one — prints the errors and exits 1; `unity-editor up` then force-closes any Safe Mode
  editor and exits 1. Fix the errors and re-run `up`; leaving Safe Mode by hand never starts the
  server. The log is `<project>/Logs/Editor.log` (a windowed Unity writes the launch header to
  `~/Library/Logs/Unity/Editor.log` and then moves there); `editor_log` in `_common.sh` picks the
  right one, tested offline by `tests/editor-log.sh`. `unity pipeline list` has a `safeMode` field
  too, but it reads `null` again ~60 s after launch, so don't poll it.
- **An editor whose Pipeline server failed to bind looks like no editor too.** It logs `Failed to
  start Pipeline Server: Address already in use` and runs on with no server, absent from `unity
  status`. Keep `m_Port` at `0` (auto-assign) in `UserSettings/Packages/com.unity.pipeline/
  EditorPipelineConfig.json` (git-ignored, per checkout), so two copies of a project (a lane worktree) get distinct ports, and
  read the port from `unity status` or the descriptor rather than assuming one. Auto-assign probes
  and then binds, so two editors starting at the same moment can race for one port: `unity-wait
  ready` exits 3 on that log line, and `up` force-closes and relaunches once, which probes again. A
  second failure means a pinned port in use; `up` closes the editor and exits 1. Both checks read
  only log written since this launch, so a previous session's failure never counts.
- **`unity status` is `ready` only once the main thread answers.** A listener that bound its port
  while the editor is still importing/compiling reports `starting` and the command exits non-zero.
  `unity-wait ready` polls `editor.status` itself. An empty `unity status` still needs diagnosis:
  `unity pipeline list` can show a running Editor whose Pipeline server is unreachable.
- **`unity status --until-ready` is not a substitute for `unity-wait ready`.** It blocks until a
  matching editor reports `ready` (`--timeout`, default 300 s; exit 12 at once when no editor matches), but
  it cannot see a compile error, and right after `editor.playmode.start` it returns `ready` at once while the
  next `unity command` still fails with a bare network error.
- **`unity open` on a project with a live editor starts nothing**: it reports `alreadyOpen: true`
  and that editor's `pid`. `unity-editor up` still checks `unity status` first, so a reused editor
  gets the same auto-tick, console and scene steps as a fresh one.
- **`editor.set_auto_tick --enabled true`**: an unfocused windowed editor throttles its update loop,
  so `script.recompile`/`test.run` make no progress, a full-deadline symptom with no editor activity. A
  headless editor reports it already enabled; the call is harmless there.
- **Check the active scene before `editor.playmode.start`.** A headless editor always starts on an untitled
  scene and leaves `Library/LastSceneManagerSetup.txt` empty when it exits; a windowed one restores
  whatever scene was last open, not necessarily the boot scene. Playing the wrong one boots
  nothing: `editor.status` says `playing`, the hierarchy is bare, and view-dependent commands fail
  with a misleading "not booted". Pass `--scene`, which works headless too. `scene.list_open` →
  the boot scene must be `isActive` **and** `isLoaded`; a low `rootCount` on the active scene is
  the tell.

**Check active work before diagnosing a silent editor.** `editor.status` and `test.status` answer
while a command or detached job runs, but `editor.status` needs the main thread and waits up to
60 s for a busy one before giving up. Read the job/progress endpoint or the `ui_*` disk job record
first; `/api/status` and `/api/progress` stay off the main thread. With no active work or
reload, 30 s of silence means a blocked dialog or hung main thread. `unity-editor ensure` restarts
on that silence, so use it only after ruling out active work. Run `unity-editor restart` once; if
it hangs again, stop and report rather than looping.

## Tests on a live editor: `unity-test`

```bash
unity-test <filter> [--type name|assembly|category] [--mode editmode|playmode] [--project-path <dir>]
           [--deadline <s>] [--start-deadline <s>] [--result <file.json>] [--no-restart]
```

EditMode detaches (`test.run --detach` + `unity job wait <jobId>`), so the run survives the CLI's
own HTTP timeout and the result is a real object keyed by job id, not a shared file another driver
can stomp. Jobs are in-memory: a domain reload or editor restart discards them, so every run first runs
`unity-wait recompile`, which also keeps an edit since the last compile from being tested against
the old assemblies. PlayMode cannot detach (entering Play drops the
request), so it uses `--async-tests true` and polls `test.status`. The script refuses an **empty** filter (no filter =
the whole suite, perf benchmarks included), exits 1 on a filter that matches **zero** tests
(`FilterApplied` still echoes it), and refuses an EditMode run while `playMode != stopped` (it would
make no progress).

The `testName` filter is a case-insensitive **substring of the full test name**
(`Namespace.Class.Method(args)`), so a bare class name and a namespace-qualified one both work, and
the bare one also matches any class whose name contains it. To cover several unrelated classes, pass
`A;B`: `unity-test` runs one filter per name and prints each summary and their union (`--result`
gets the union). Or pass `A|B` to `unity-suite --filter`, which runs each term in the open editor
when it can and otherwise in batch.

| | `unity-test <filter>` (live editor) | `unity test --filter` / `unity-suite --filter` |
|---|---|---|
| match | one case-insensitive substring of the full name | a pattern over the full name |
| several classes | `A;B` runs each; `A\|B` is literal and matches nothing | `A\|B\|C` runs all three |
| 0 tests matched | exits 1 | `unity test` exits 0 (`total` 0); `unity-suite` exits 2 |

`test.run` params must be **named flags**, never a JSON blob: `--json` is the *output-format*
flag, so a `--json '{...}'` positional is silently dropped and the run falls back to the whole
suite. Check `FilterApplied` in the returned result before accepting the run. **Never call `test.run` with no filter**, not even
to "see its params".

**The one silent hang.** Pipeline logs `[PipelineTestRunner] Running N tests` but the TestRunnerApi
run never begins (no `[TestResultCollector] Run started` in the editor log). The job stays
`running`, holds the exec gate (every later command waits behind it), and `unity job cancel` does not
release it. When `unity-test` sees neither a start marker nor a terminal job state within
`--start-deadline` (default 120 s), it requests cancellation. Only the confirmed hang (job
`running`, `Running N tests` logged) gets one `unity-editor restart` and a retry (`--no-restart`
exits 2 instead, for a caller holding the editor); a second trip, or
a queued job or unreadable status, exits 2 and leaves the editor alone. One known cause is a dirty
scene: the test framework's save prompt (`Canceling DisplayDialog: Scene(s) Have Been Modified` in
the log) is auto-cancelled and so is the run. `unity-test` replaces a dirty untitled active scene
with an empty one before the run, in one `script.eval` that re-checks it and leaves other open scenes open,
and exits 2 if the open scenes cannot be read; a dirty titled scene is never saved or discarded, so that hang
exits 2 naming the scene and `unity-editor ensure`. Offline test:
`tests/unity-test-start-watchdog.sh`.

**Job completion is not operation completion.** `unity job wait <id> --project-path <dir>
--timeout 120 --format json` may report that work was *dispatched* and name a status command such
as `build.status`; follow it to the terminal result. For tests, require the actual summary: a run
with a failing test returns a successful job envelope with `Summary.Failed: 1`.

## Compiles: `unity recompile` / `unity-wait recompile`

```bash
unity recompile --project-path <dir> --timeout 120 --format json
```

The native check works on a running, stopped Editor and reports errors with file/line. Exits: 0
success, 6 compile errors (warnings too with `--strict`), 7 unreachable. `--focus` brings the
Editor forward. `compilationFailed` can be null in the CLI's `up_to_date` result;
`console.status`'s `groundTruth.compilationFailed` is the native flag.

```bash
unity-wait ready      [deadline]   # editor answers; exit 1 fast on compile errors, 3 on a failed server
unity-wait recompile  [deadline]   # stop Play if playing, trigger, wait, settle
unity-wait job <id>   [deadline]   # ui_* job record on disk, readable through Play Mode
```

Each takes `--project-path <dir>` anywhere on the line; an unknown option fails.

Exit 0 success, 1 failure, 2 deadline, 3 Pipeline server failed to start (`ready`), 4 editor hung
(`recompile`: `unity status` still reads `ready` and nothing is compiling, but no command answers
for 30 s). Use `unity-wait recompile` when you need its Play Mode stop
and post-reload settling; the details it handles:

- `script.recompile_status` has **two completion terminals**, `completed` and `up_to_date` (a trivial
  edit, or one Unity already auto-compiled). A poll that waits only for `completed` spins to its
  deadline. Judge the compile by `failed`, not `compilationFailed`: the native flag stays true
  for a moment after a fixing compile until the domain reload clears it. An `idle`/`up_to_date`
  status with the native flag set is reported as `completed` with `failed: true`.
- `script.recompile_status: completed` is not a reconnect signal: the domain reload lands after it, so
  the very next command can hit a mid-reload editor and fail with a bare network error.
  `unity-wait` requires two consecutive answers before calling it clean.
- `unity command` failing with unreachable/timeout while the editor is mid-reload is "still
  working", not a failure. Always set a deadline.
- A recompile is **deferred while the Editor is in Play Mode**: the request hangs until Play
  exits, and the editor silently keeps running old code. `unity-wait recompile` does `editor.playmode.stop`
  first (`UNITY_WAIT_NO_STOP=1` to fail fast instead) and does not resume Play; call `editor.playmode.start`
  yourself if you still need it. A headless editor enters Play and advances frames like a windowed
  one, so this holds for both.

## Full clean suite: `unity-suite`

```bash
unity-suite <project> [--failed-only <report.xml>] [--mode EditMode|PlayMode] [--timeout <s>]
            [--filter <A|B>] [--assemblies <A;B>] [--category <expr>] [--output <report.xml>]
```

`--filter` joins class names with `|` and `--assemblies` joins assembly names with `;`, e.g.
`--assemblies "Pipeline.UI.Tests;Pipeline.UI.CoreTests;Pipeline.UI.Live.Tests"`. `--category` is
NUnit's `-testCategory` expression, e.g. `--category '!Integration'` for a fast lane. `--build-target <t>` (every mode, sharded too) launches the editor with `-buildTarget <t>`, so `#if UNITY_<platform>` tests list the same on every checkout. The script
refuses a comma in `--filter` or `--assemblies` and exits 2 when the report holds 0 tests, since
`unity test` itself exits 0 then.

`--output` puts the NUnit report at that path (directories created, a stale report there removed
first) instead of a shared temp file — pass a lane-scoped one under `<project>/Logs/`.

**Open editor.** A filtered Edit-Mode run (no `--assemblies`/`--failed-only`/`--build-target`, `--category` empty or
`!<Name>`) runs in the open editor through `unity-test`, which stays open under the same PID: it
recompiles first (compile errors exit 2, editor left open; an editor whose server is up and not
compiling but answers no command for 30 s exits 2 with `editor hung - unity-editor ensure`), runs each `--filter` term as
`unity-test`'s case-insensitive substring with `--no-restart`, merges the results into the
`--output` report, and counts a test two terms match once, keeping a failure under either. Once it
has started, anything but a test result (a start hang, an unreadable result or test list) exits 2
with the editor left open — never a batch fallback. The exception is a term that enters Play (a
fixture whose `[UnitySetUp]` enters Play Mode): it poisons the editor for the terms after it, so the
script drops the live results and reruns the whole filter in a batch editor, closing and reopening
the open one. **Put Play-entering classes last in `--filter`, or run them alone**, to stay live and
skip that rerun. It falls back to batch when the editor's log shows a Play entry this
session (`Entering Playmode…`/`Reloading assemblies for play mode`) or is not provably its own, or
when `test.list` shows a test the terms match in the excluded category — the live runner knows no
categories. The first stderr line names the path taken: `running in the open editor` or `running in
a batch editor: <why>`. Either way the report keeps per-test `duration`s, and a batch editor logs
to `<project>/Logs/Editor.log`. Offline tests: `tests/unity-suite-live.sh`, `tests/unity-wait-hang.sh`.

**Batch editor.** A Play Mode session poisons a live editor for full-suite runs, so everything else
runs in a fresh batch editor holding no lock. The script closes any live editor (force-closing one that stays silent for 30 s; one that answers
but will not close stops the run), runs `unity test` with an explicit
`--output` and `--timeout` (default 1800 s; the CLI's own default is *no* timeout), reopens the editor afterward if one was open (windowed again if it was), and parses the NUnit XML for pass/fail
rather than guessing from the exit code. Under the count line it prints
`report: <path> · finished <HH:MM>`, so a quoted result shows which run it came from. With a compile error it exits 2 in ~10 s listing the
`error CS` lines and does **not** reopen the editor (it would only fail on the same errors): fix, then
`unity-editor up`.

**Sharded.** `unity-suite <project> --shards N --shard-root <dir> [--mirror <path>]... [--filter <A|B>]
[--category <Name|!Name>] [--output <report.xml>]` runs the Edit-Mode suite, or the part `--filter` (a regex per term) and one
`--category` select, in N batch editors at once, one per warm copy `<dir>/shard-<k>/<project name>`,
and never touches `<project>` or its editor. A filtered run merges its durations into the last full run's timings. It
takes no `--mode`, `--assemblies` or `--failed-only`, and picks no N: one editor per shard counts against the host
budget, so the caller sizes N, and the editors start under the launch lock (see `unity-editor up`).

**Sharded over checkouts.** `unity-suite [<project>] --checkout <project>... [--filter …] [--category …]
[--output …]` runs shard k in the k-th given checkout instead, N being their count (1 allowed), with
each checkout's own warm Library and sources as they are: no seed, sync, mirror or fake HEAD. It
takes no `--shard-root`, `--mirror` or other `--shards`, and `<project>`, if given, must be the first
checkout. Before writing anything it refuses the run unless every checkout is a distinct, idle,
clean (`git status --porcelain --untracked-files=all` empty) git checkout of the same project
folder at the same commit, whose `Assets/UnitySuiteShardRunner/` and `.meta` are git-ignored, untracked
and no symlink — **add those ignore rules to the repo** first. After the shards exit, a checkout
whose `Library/PackageManager/workspace-packages.json` is missing or older than its
`Packages/manifest.json`, or whose HEAD moved, fails the run (exit 2); files Unity rewrote are
printed as a `warning:`, never reverted.

What each run does, and why (the first three bullets only with `--shard-root`):

- **A missing shard is seeded once**: `cp -cR` of `<project>/Library` (refused while `<project>`'s
  editor is open) plus `git init` and one empty commit in `shard-<k>`, so tests that need a
  checkout root or its `HEAD` have one, outside any repo. A copy at a new path recompiles everything once; reused, only what changed.
- **Every run rsyncs `Assets/ Packages/ ProjectSettings/`** with `--delete` (under 1 s), never
  `Library/ Temp/ Logs/ UserSettings/`, so the shard stays warm and tests what is on disk. A shard
  held by a running editor stops the run.
- **`shard-<k>` mirrors `<project>`'s parent.** Each relative `file:` package in the manifest that
  sits outside `<project>`, and each `--mirror <path>` (relative to the parent, for files its tests
  read beside the project, e.g. `docs/ui`), is rsynced to the same relative place in `shard-<k>`, so
  the manifest and lock file stay byte-identical and resolve unchanged. A path outside the parent, or
  missing, stops the run before any editor starts. Absolute `file:` paths resolve as they are.
- **The runner ships in `scripts/shard-runner/`** and is installed to each shard's
  `Assets/UnitySuiteShardRunner/` (top-level, so Unity creates no `Assets/Editor.meta`), excluded
  from the sync and left in place after the run so it never recompiles. Each editor runs
  `-executeMethod UnitySuite.ShardRunner.Run -shard k/N`: it reads the current test list, packs it
  into N bins by fixture, longest first, weighted by the project's timings store (the last full
  report, with later filtered runs' durations merged in; an unseen test weighs its fixture's mean,
  else the median), splits only a fixture heavier than a bin, breaks ties by name, and runs bin k by exact
  name. Every shard computes the same disjoint, covering split. `unity
  test --filter`/`--shard` cost ~50 s of filter parsing per shard; exact names cost nothing.
- **The timings store** is one file per project in its git common dir,
  `<git-common-dir>/unity-suite/timings/<project folder, / as %>.xml` (nono4u: `.git/unity-suite/timings/GameCore.xml`
  and `Game.xml`), shared by every worktree and outliving any shard folder; a project outside git
  keeps `<dir>/timings.xml`. Every shard reads one snapshot taken before the first starts, and the
  write-back is atomic, so concurrent runs on one project never see a half-written file.
- **`[Explicit]` tests are not run** (a name filter would run them) but are merged in as
  skipped, as a full run reports them.
- The editors are launched directly, not through `unity run`, which adds `-quit`; each is killed
  (SIGKILL) after `--timeout`, and stopping `unity-suite` kills them all. `--timeout` is per shard,
  so the timings split keeps each shard near 1/N of the suite. Each shard logs every test's start and
  end to `Logs/unity-suite-shard-<sha256 of the --output path>.xml.progress`, named by the whole --output path so one run never removes another's; one killed before its report names the test it
  stopped in and the first of its unfinished tests, all of them listed in `….xml.unfinished`.
- **The merge** checks names as a multiset: cases whose arguments print alike are listed as
  `…(x GeneratedTestCase2)` but reported under one name, so each must run once per listing.
- **The merge** writes one report to `--output`, so the count line, `report: … · finished` and
  `--failed-only` work as for one editor. It exits 2 on a shard without a report (its compile
  errors listed), a shard editor that crashed or timed out, a test two shards ran, a shard whose
  run differs from its plan, or shards that listed different tests. A suite that failed in its
  own setup or teardown fails the run like a failed test. stderr names each shard's test count and
  seconds.
- Sharding changes which tests run before which: a test failing only in a shard is an order
  dependence in the test, never a reason to pin shard contents.

Offline tests: `tests/shard-plan.sh` (the planner, needs `dotnet`), `tests/unity-suite-shards.sh`.

### Running `unity test` by hand

```bash
unity test --mode EditMode <project> --filter <filter> --output /abs/path/report.xml --timeout 900
```

- **Use an absolute `--output`.** The default `test-results.xml` resolves against the shell's cwd,
  not the project, so a run from elsewhere looks exactly like a run that never happened.
- **Judge the fresh XML, not stdout or the exit code.** Batch `unity test` can print nothing and
  exit 1 on a green run; require a fresh report with nonzero `total` and use its results. Failing
  tests and usage errors can both surface as 2; a missing fresh report is not a pass.
- **Raw NUnit args go after `--`, CLI flags before it.** `… -- -testCategory '!Integration'` is
  honoured but nothing echoes it; `… -- --output x.xml` is swallowed by NUnit. Category-only
  filtering (no `--filter`) hits an exit-2 CLI bug that still writes a real report; always
  combine it with `--filter`.
- **`--filter`** (see the filter table above): `UIParity` matches `UIParityDiffTests` and
  `UIParityTrackingTests`. `--type class <BareName>` matches 0 tests. Take names from
  `grep -rl 'class .*Tests'`.
- **Pick assemblies with `-- -assemblyNames "A;B"`**; `unity test` has no assembly flag of its own.
  The list is semicolon-separated.
- **0 tests is a silent green.** A comma-joined `--filter` or `-assemblyNames`, or a class the
  filter doesn't cover, still exits 0 with a well-formed XML whose `total` is 0. Always check
  `total`; `unity-suite` does it for you.
- Per-project defaults (mode, report format, timeout, target) can be committed in
  `ProjectSettings/UnityCliConfig.json`; `unity config resolve <key>` shows which layer won.
- A Pipeline.UI run is ~2 min. If a foreground call hits the shell timeout, `pgrep -fl 'unity
  test'` before re-attempting: a leftover batch editor is a held project, not a transient error.
- A batch run that prints `attempt to write a readonly database` then `Licensing initialization
  failed` may **hang instead of exiting** (no XML, no `Temp/UnityLockfile`). That is a stuck
  licensing client: report it as environmental and do not commit, the unit has no evidence. One
  second invocation is allowed to get a clean error; never poll the first for minutes.

## Exit codes and results

`unity commands --format json` → `data.exitCodes` lists every code with its error codes and
whether a retry can help.

| Code | Meaning |
|---|---|
| 0 | success |
| 1 | unexpected or unsupported state |
| 2 | usage error (`BAD_ARGS`: unknown command or option, bad value) |
| 3 | not signed in, session expired, permission denied |
| 4 | setup missing (no license, a required tool, setting or link) |
| 6 | command failed, nothing more specific; `recompile`: compile failure |
| 7 | service unreachable; `recompile`: no editor answered |
| 8 | tests ran and some failed (`TESTS_FAILED`) |
| 9 | another process holds the install lock; retry later |
| 10 | editor not ready in time (`READY_TIMEOUT`) |
| 11 | the named project, release or module does not exist |
| 12 | no editor answered: none running, none matches, or refused (`EDITOR_NOT_RUNNING`, `STATUS_NO_INSTANCES`, …) |
| 13 | the editor answered but has no command by that name (`REMOTE_COMMAND_NOT_FOUND`, an ungrouped built-in name included) |
| 14 | timed out: editor request, HTTP request, batch run (`EDITOR_TIMEOUT`, `BATCH_TIMEOUT`, …) |
| 15 | a cloud build or job the command waited on failed (`RUN_FAILED`) |
| 16 | a cloud job waits on a person to resume or approve it (`JOB_SUSPENDED`) |
| 17 | the editor answered but is busy: loading, compiling, reloading, Safe Mode (`EDITOR_BUSY`) |
| 18 | the editor answered but a modal dialog blocks it (`EDITOR_BLOCKED_BY_DIALOG`) |
| 130 | Ctrl-C |
| 141 | stdout reader closed the pipe |
| 143 | SIGTERM |

Batch commands collapse most failures into 6, so use the NUnit XML or the JSON envelope to learn
*why*. For `unity command`, branch on the exit code first. On success `--format json` (or `--json`)
and `--result-only` both print the command's **bare result**, no envelope. On failure they differ:
`--result-only` prints a JSON envelope whose `errors[]` carry `code` and `message`; `--format json`
prints the Editor's plain-text message for an unknown command or parameter (exit 13, 2) and the
command's own result for a command that failed running (a failed `script.eval`: exit 6, its
`success: false`, `errorCode`, `errorDetails`). So scripts use `--result-only` (not combinable with
`--detach`). `--detach`, `unity job status` and `unity job wait` print the `{ "success", "data", … }`
envelope. A result may be a JSON-encoded **string**, so decode defensively (`_common.sh`'s
`result_json` handles both shapes).

For headless diagnostics: `unity run <project> --command <name> --log-file /abs/path/editor.log
--timeout 120 -- <tool flags>` writes and streams a per-run log (`--no-tail` to write only).

## Reference

Read the one you need when the task reaches it:

- [`reference/command-tools.md`](reference/command-tools.md) — before passing `unity command`
  parameters, reading the console, writing a `script.eval`/`script.run`, or polling from the
  client (`job.wait`).
- [`reference/assets-batch.md`](reference/assets-batch.md) — importing/exporting
  `.unitypackage`s, `asset.find`, import settings, or a transactional `job.batch`.
- [`reference/editor-api.md`](reference/editor-api.md) — before a destructive or non-undoable
  tool (`--confirm`/`--dry-run`, `editor.save_all`, Play Mode as a scoped borrow), the direct HTTP API, method
  reload without a domain reload, or capturing the game view.
- [`reference/upgrades.md`](reference/upgrades.md) — before an upgrade (the `unity-cli-upgrade` skill
  runs it), or when an asmdef declares Pipeline commands.
