# Package assemblies and upgrades

Read before an upgrade of the CLI or the Pipeline package, or when an asmdef declares Pipeline
commands.


- **`[CliCommand]`/`[CliGroupCommand]`/`[CliArg]`, `[MethodReload]`/`[OnMethodReloaded]` live in
  `Unity.Pipeline.Attributes`** (namespaces `Unity.Pipeline.Commands`, `Unity.Pipeline.MethodReload`). Any asmdef that
  declares Pipeline commands must reference that assembly explicitly; referencing
  `Unity.Pipeline`/`Unity.Pipeline.Editor` does not pull it in, and the miss is a `CS0246` that
  opens the editor into Safe Mode on resolve. Loose `Assets/` scripts with no asmdef are
  unaffected (it is `autoReferenced`).
- **Declaring a command.** `[CliCommand(group, name, description)]` puts it in a group (run as
  `unity command <group> <name>`); `[CliCommand(name, description)]` reads a dotted name as
  `group.name` and an undotted one as the `global` group, which runs by bare name;
  `[CliGroupCommand(group, description)]` describes a group. A command the package also declares
  under the same name is refused. A runtime-only command is tagged `runtime`.
- `InstanceDescriptor`/`RuntimeInstanceDescriptor` and several internals are `internal`. Read the
  descriptor JSON directly (`port`/`evalToken` are stable) rather than referencing those types.
- Runtime Pipeline/Roslyn are excluded from non-development builds unless
  `ENABLE_RUNTIME_PIPELINE` is defined; the attributes remain usable with no reload effect.
- Upgrades run through the `unity-cli-upgrade` skill ("Upgrade the CLI", "Upgrade the Pipeline
  package", "Revise the unity-cli skill"): the CLI and the package version separately, a package
  upgrade needs an Editor restart to resolve, and this skill is revised in the same pass.
  `unity self-update` also takes `--check`, `--changelog` and `--rollback`.
- **Never run `unity skill install claude-code` or `unity skill refresh`**: they write the CLI's
  embedded skill to `~/.claude/skills/unity-cli/` and overwrite this skill. **Nor `unity setup
  claude`**: it installs Unity's Claude Code plugin, whose own Unity skills would load beside this
  one. Read the embedded skill without installing it: `unity skill show` prints its SKILL.md,
  `--list` names its files and `--path references/<file>.md` prints one. It describes the CLI
  binary, not the project's Pipeline package, and its claims need the same verification as a
  changelog.
- **An editor started by `unity open` (and so `unity-editor up`) downloads packages with the CLI's
  own sign-in, not Hub's.** With `unity auth status` reporting `SESSION_EXPIRED`, a resolve that
  needs a download fails with "You are not signed in", and a headless editor exits 1 with no
  `error CS` lines. The fix is `unity auth login`; a project whose packages are all cached opens
  regardless.
- `unity open --wait` (macOS/Linux) blocks until the editor exits and reports a crash or licensing
  failure as exit 6: for CI, not a live session.
- `unity mcp` survives recompiles (the auth token persists across domain reloads); editor restarts
  need fresh discovery.
