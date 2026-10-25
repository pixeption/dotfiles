# `unity command` tools

Parameter binding, the console, `script.eval`/`script.run` and the structured tools to check
before a `script.eval`. Every call names its project with `--project-path <dir>` (see SKILL.md, "One driver per
project").

## `unity command` parameter binding

Prefer **named parameters**: `unity command ui_new --name SettingsPopup --project-path <dir>`.
Inspect the schema (`unity list`) before relying on positionals. Two collisions:

- A tool parameter named `format` collides with the CLI's global `--format`. Pass the tool's own
  flag after a bare `--`: `unity command component.get_fields --target X --format json -- --format value`.
- `--timeout <seconds>` before the `--` bounds the CLI request (digits only; the default is per
  command). `test.run` has its own `timeout` (default 600 s), and it matters even under `--detach`: a run that outlives it is
  cancelled but the command **never completes**, which holds the editor's one-command exec gate
  forever (every later command times out, `job wait` never returns, `/api/progress` reads
  `active: true`; only `unity-editor restart` clears it). Pass it after the bare `--`
  (`… --detach -- --timeout 1500`); `unity-test` does, from its `--deadline`.

## Reading the console

`unity command console.get --project-path <dir> --level error --tail 50` (`--level log|warn|error`;
`--since <cursor> --since_session <session>` to follow, and a cursor it can't honour returns the
tail with `reset`/`dropped` true). `counts` describes the buffer, `groundTruth` the Editor's own
counts and compile state; compile errors from before capture started are backfilled.
`console.status` gives counts without entries; `console.clear` clears both buffers. There is no
`read_console` or `get_console_logs`; a guessed name exits 13 `REMOTE_COMMAND_NOT_FOUND`.

To browse the live command catalog, `unity command --project-path <dir>` with no command name
lists the groups with a command count each (`data.groups`: `group`, `count`); `unity command
<group>` lists that group's commands and their parameters (`data.commands`, each with its full
name in `command`). `--tags` lists tags instead (`data.tags`), `--tag <tag>` filters to a tag
subtree, and `--query <term>` searches names, descriptions and tags.

## `script.eval` / `script.eval_file` / `script.run`

- `script.eval --code` takes **statements, not a bare expression** (wrapped in a method body):
  `return Foo.Bar;`, not `Foo.Bar`.
- **No `using` directives**: they parse as `using (...)` statements and fail with a wall of
  `CS1001`. Fully qualify every type (`UnityEditor.PrefabUtility...`) and call extension methods
  statically (`Core.UISystemExt.PushScreen(ui, type, null)`).
- **Quoting is the hazard from a shell.** A format string like `String.Format("{0}", x)` gets
  mangled by shell/JSON escaping. Prefer a quote-free expression or `script.eval_file --file`.
- For a real file with `using`s and structured diagnostics, `script.run --file X --entry
  Type.Method`: compiles in memory, no domain reload; `entry` may be `async Task`; `--dry_run
  true` compiles without running.
- For a registered `[ConsoleCommand]`, `unity command devconsole --input 'g.level.mockupParity'`
  (`com.pixeption.devconsole`), not a `script.eval` that calls `Core.ConsoleCommands.Execute`.

**Check the structured tools before writing a `script.eval`**: `gameobject.find` (filters `--name`,
`--tag`, `--type`, `--hierarchy_path`, `--include_inactive`; returns identities),
`component.get_properties --target <hierarchyPath> --type T`, `component.get_fields`
(`-- --format value`, per the collision above), `component.set_field` (writes immediately, no
`dry_run`), `editor.invoke_menu` for any `ExecuteMenuItem`. Project commands:
`assetdb_update` rebuilds the AssetMap so a freshly created prefab resolves; `ui_stacks` (Play Mode) returns `mainView`/`views`/
`popups`.

**Check `job.wait` before polling from the client**: a server-side wait on a member condition
(`--condition '{"member":"UnityEditor.EditorApplication.isPlaying","value":true}'`, ops
`equals|notEquals|greaterThan|lessThan|contains|changed`, `findType`/`target` for instance
members, `on_met.capture` to screenshot the frame it fires). Synchronous `job.wait` holds the exec
queue for its whole duration, so use it only for a short wait that nothing you still have to send
can satisfy; otherwise `--async true` and poll `job.wait_status`. Async waits don't survive a domain
reload.

**Prove Play Mode is advancing before trusting what you observe in it.** `editor.status:
playing` and a captured frame both look healthy on a game frozen at frame 1. Once the editor
answers again after `editor.playmode.start`:

```bash
unity command job.wait --project-path <dir> --result-only -- \
  --condition '{"member":"UnityEngine.Time.frameCount","op":"changed"}' --timeout 10
```

`met: true` with `framesObserved` above 0 is the proof; `timedOut: true` means a frozen player
loop, so check `editor.set_auto_tick` first on a windowed editor (a headless one always ticks).
