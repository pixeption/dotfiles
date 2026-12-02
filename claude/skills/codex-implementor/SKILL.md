---
name: codex-implementor
description: >-
  Hosts codex-round, the one script codex-family jobs run through over OpenCode: codex-review's review rounds, which may fall back to the codex CLI, the codex tester of /playtest, and the level pipeline's codex finder, phase runner, drawer and blind reader. Use when launching or stopping a codex round, stopping the OpenCode server, or changing codex-round. For a review use codex-review.
---

# Codex implementor

`codex-round` runs one codex job per call, per bees "Routing": `review` (driven by codex-review) or
`tester` (driven by `/playtest`), or `find`, `phase`, `draw` and `read` (driven by a level-batch skill's
"Models"). Only a review falls back to the codex CLI; `draw` and `read` run only on it, `find` and
`phase` only on a standalone `opencode run`.

## Run it

One `codex-round` line per round, its own Bash call with `run_in_background: true`. Before a session's
first round read [`~/.claude/skills/codex-review/reference/opencode-channel.md`](../codex-review/reference/opencode-channel.md).

```bash
S=~/.claude/skills/codex-implementor/scripts
$S/codex-round stop <out-file>    # stop a running round
$S/opencode-preflight --stop      # stop the server: only when idle
```

Exit 0 finished · 1 failed or refused · 2 usage · 3 codex unavailable; then read the out-file.
A review's command lines are codex-review's "Run it".

`tester --role <playtester|auditor> --lane <lane> -C <that lane> -p <brief> -o <out>` runs one
`/playtest` session as OpenCode agent `tester-<role>`, which may run only the lane's
`tools/agents/tester-exec`, with the lane's `.claude/agents/<role>.md` body before the brief as the
Claude tester has it; it binds the role and lane for that script and refuses rather than run
unguarded, never on the CLI. Launch it only by the line the repo's playtest script prints
(nono4u: `playtest launch <run> <brief-file>`), since that names the run's own role and lane.

`draw -C <lane> -p <brief> -o <out> [--add-dir <dir>]…` runs one unattended drawer on the codex CLI
in `--sandbox workspace-write` with network, `-C`, `/tmp` and each `--add-dir` writable, under a
private scratch `CODEX_HOME` holding only a copy of `auth.json` (its nested `read` rounds inherit it;
removed on exit), never the owner's codex home, and no approval, so nothing escalates past the sandbox. Name a git repo's `.git` as its own
`--add-dir`: codex keeps it read-only otherwise. `read -C <empty dir> -p <brief> -o <out> -i
<image>` runs one blind reader read-only with the image attached; its answer must be one line. Both
send the brief as given and are never resumed. They are product roles a level pipeline launches, not
development work, which bees "Routing" keeps off codex.

`find -C <dir> -p <brief> -o <out>` runs one codex finder and `phase -C <dir> -p <brief> -o <out>` one
pipeline phase, each as a standalone `opencode run --auto` that never touches the shared server and
is never resumed; `stop` ends it by its `.pid`. Only `find` gets the Playwright MCP Bridge, through
`<out>.opencode.json` from `templates/opencode-finder.jsonc` (owner's Chrome Default profile,
Wikipedia and Wikimedia origins blocked; `PLAYWRIGHT_MCP_EXTENSION_TOKEN` passes through when set),
Every other job runs with `OPENCODE_CONFIG` unset, so a round started inside a finder never inherits
the Bridge; `phase` also disables any Playwright MCP the user or project config adds, and `review`
and `tester` refuse a server that exposes Playwright. A Bridge that fails to start, drops or has no
extension connected ends `find` at once as `Blocked: bridge_unavailable: <detail>`, and
`scripts/playwright-gate` forwards no browser call after the first failed one: retry it once the
Bridge is back, never on another browser.

## Models and effort

| model | id (opencode / codex) | default effort |
|---|---|---|
| sol **(default)** | `openai/gpt-6.2-sol` / `gpt-6.2-sol` | **medium** |
| luna | `openai/gpt-6-luna` / `gpt-6-luna` | max |

Fast mode (the priority tier) is one switch, `fast=` in `scripts/codex-round`, off by default; `CODEX_ROUND_FAST=1`
runs a round on the priority tier. `-m` always names the plain id.

A round may spawn only the `scout` sub-agent (luna medium, read-only, 30 steps, OpenCode only — the CLI channel has
none). Raise `-e` only when capability changes the outcome: `low|medium|high|xhigh|max` (codex also `ultra`).

## Resume or fresh

Resume only in the same directory on the same channel; past the session budget the hook refuses, so start fresh.
