# `unity command` tools

Parameter binding, the console, `script.eval`/`script.run` and the structured tools to check
before a `script.eval`. Every call names its project with `--project-path <dir>` (see SKILL.md, "One driver per
project").

## `unity command` parameter binding

Prefer **named parameters**: `unity command ui_new --name SettingsPopup --project-path <dir>`.
Parameters are kebab-case; an unknown one exits 2 `INVALID_COMMAND_ARGS` listing the valid ones.
Read a command's parameters from `unity command --project-path <dir> --detail full --format json`
(`commands[].parameters[].name`) before relying on positionals; `unity command <group> <name> -h`
prints only the generic help.

- `--format`, `--json`, `--fields` and `--verbose` always belong to the CLI; no command has a
  parameter by those names.
- `--timeout <seconds>` before the `--` bounds the CLI request (digits only; the default is per
  command). `test.run` also has its own timeout (default 600 s), including for detached runs.
  Pass the tool timeout after the bare `--` (`… --detach -- --timeout 1500`);
  `unity-test` sets it from `--deadline`.

## Reading the console

`unity command console.get --project-path <dir> --level error --tail 50` (`--level log|warn|error`;
`--since <cursor> --since-session <session>` to follow, and a cursor it can't honour returns the
tail with `reset`/`dropped` true). `counts` describes the buffer, `groundTruth` the Editor's own
counts and compile state; compile errors from before capture started are backfilled.
`console.status` gives counts without entries; `console.clear` clears both buffers. There is no
`read_console` or `get_console_logs`; a guessed name exits 13 `REMOTE_COMMAND_NOT_FOUND`.

To browse the live command catalog, `unity command --project-path <dir>` with no command name
lists the groups with a command count each (`groups`: `group`, `count`); `unity command <group>`
lists that group's commands (`commands`, each with its full name in `command`), and `unity command
--detail full` lists every command with its `parameters`. `--tags` lists tags instead (`tags`),
`--tag <tag>` filters to a tag subtree, and `--query <term>` searches names, descriptions and tags.

## `script.eval` / `script.eval_file` / `script.run`

- `script.eval --code` takes **statements, not a bare expression** (wrapped in a method body):
  `return Foo.Bar;`, not `Foo.Bar`.
- **No `using` directives**: they parse as `using (...)` statements and fail with a wall of
  `CS1001`. Fully qualify every type (`UnityEditor.PrefabUtility...`) and call extension methods
  statically (`Core.UISystemExt.PushScreen(ui, type, null)`).
- **Quoting is the hazard from a shell.** A format string like `String.Format("{0}", x)` gets
  mangled by shell/JSON escaping. Prefer a quote-free expression or `script.eval_file --file`.
- For a real file with `using`s and structured diagnostics, `script.run --file X --entry
  Type.Method`: compiles in memory, no domain reload; `entry` may be `async Task`; `--dry-run
  true` compiles without running.
- For a registered `[ConsoleCommand]`, `unity command devconsole --input 'g.level.mockupParity'`
  (`com.pixeption.devconsole`), not a `script.eval` that calls `Core.ConsoleCommands.Execute`.

**Check the structured tools before writing a `script.eval`**: `gameobject.find` (filters `--name`,
`--tag`, `--type`, `--hierarchy-path`, `--include-inactive`; returns identities),
`component.get_properties --target <hierarchyPath> --type T`, `component.get_fields`
(`--detail value`), `component.set_field` (writes immediately, no
`--dry-run`), `editor.invoke_menu` for any `ExecuteMenuItem`. Project commands:
`assetdb_update` rebuilds the AssetMap so a freshly created prefab resolves; `ui_stacks` (Play Mode) returns `mainView`/`views`/
`popups`.

**Check `job.wait` before polling from the client**: a server-side wait on a member condition
(`--condition '{"member":"UnityEditor.EditorApplication.isPlaying","value":true}'`, ops
`equals|notEquals|greaterThan|lessThan|contains|changed`, `find-type`/`target` for instance
members, `--on-met '{"capture":{…}}'` to screenshot the frame it fires). Synchronous `job.wait` holds the exec
queue for its whole duration, so use it only for a short wait that nothing you still have to send
can satisfy; otherwise `--async true` and poll `job.wait_status --wait-id <id>`. Async waits don't survive a domain
reload.

**Prove Play Mode is advancing before trusting what you observe in it.** `editor.status:
playing` and a captured frame both look healthy on a game frozen at frame 1. Once the editor
answers again after `editor.playmode.start`:

```bash
unity command job.wait --project-path <dir> --result-only -- \
  --condition '{"member":"UnityEngine.Time.frameCount","op":"changed"}' --timeout 10
```

`met: true` with `framesObserved` above 0 is the proof. If `timedOut: true`, inspect
`editor.status`: check whether Play Mode is paused and whether `runInBackground` is false.
For an unfocused player with background play disabled, run
`unity command editor.playmode.set_run_in_background --project-path <dir> --enabled true`,
then repeat the frame-advance check.
