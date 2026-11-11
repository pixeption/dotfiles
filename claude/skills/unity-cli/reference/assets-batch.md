# Assets and `batch`

## Assets

- `.unitypackage`: `unity assets inspect <file>` before import; `unity assets import <file>
  --project <dir>`; `unity assets export Assets/Art --output /abs/art.unitypackage --project <dir>`
  (dependencies included unless `--no-dependencies`). Export signs the package for an organization,
  so it needs a signed-in CLI and an org (`--cloud-org <id-or-name>`, `UNITY_CLOUD_ORG` or the
  `unity cloud org set-default` default) and fails before the Editor starts without them;
  `--no-sign` writes an unsigned package. These spawn batch Editors: honour project
  ownership. Note the flag: `unity assets` takes `--project`, not the `--project-path` every
  live-editor command takes.
- `asset.find --type` matches the **main** asset type: a sprite-mode texture is `Texture2D`, not
  `Sprite`. Use `--type Texture2D`, or `editor.search --query "t:Sprite ..."`, which resolves sub-assets.
- `asset.find --label` is an `AssetDatabase` label (`.meta`), **not** an Addressables label, so
  it cannot answer "is this registered in AssetDB".
- `asset.get_import_settings --asset <path> [--platform]` reads the importer;
  `asset.set_import_settings --settings '{...}' --dry-run true` previews the write.

## `job.batch`

Up to 200 ordered operations, transactional, one Undo step; `--dry-run true` preflights the whole
sequence. Each op's `command` is the full name (`"component add"`; a `global` command by its bare
name). Project `ui_*` ops run inline (`ui_export` → `ui_check` verified synchronous;
`ui_apply`/`ui_render` untested inside a batch). Op shape:

```json
[{"id":"a","command":"ui_export","params":{"target":"<prefab>"}}]
```

`ui_export`'s default document path is `<documentRoot>/<PrefabName>-<guid6>/ui.yaml`, not
`<PrefabName>/ui.yaml`; a wrong guess fails `UI104 MALFORMED_DOCUMENT` naming the real path.
