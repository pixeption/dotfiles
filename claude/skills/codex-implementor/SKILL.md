---
name: codex-implementor
description: >-
  Hosts codex-round, the one script codex-family jobs run through over OpenCode: codex-review's review rounds, which may fall back to the codex CLI, and the codex tester of /playtest. Use when launching or stopping a codex round, stopping the OpenCode server, or changing codex-round. For a review use codex-review.
---

# Codex implementor

`codex-round` runs one codex job per call, per bees "Routing": `review` (driven by codex-review) or
`tester` (driven by `/playtest`). Only a review falls back to the codex CLI.

## Run it

One `codex-round` line per round, its own Bash call with `run_in_background: true`. Before a session's
first round read [`~/.claude/skills/codex-review/reference/opencode-channel.md`](../codex-review/reference/opencode-channel.md).

```bash
S=~/.claude/skills/codex-implementor/scripts
$S/codex-round stop <out-file>    # stop a running round
$S/opencode-preflight --stop      # stop the server: only when idle
```

Exit 0 finished · 1 failed or refused · 2 usage · 3 codex unavailable; then read the out-file, under bees only through
`bees-report` (bees "Rules", "Delegate execution, including reading").
A review's command lines are codex-review's "Run it".

`tester --role <playtester|auditor> --lane <lane> -C <that lane> -p <brief> -o <out>` runs one
`/playtest` session as OpenCode agent `tester-<role>`, which may run only the lane's
`tools/agents/tester-exec`, with the lane's `.claude/agents/<role>.md` body before the brief as the
Claude tester has it; it binds the role and lane for that script and refuses rather than run
unguarded, never on the CLI. Launch it only by the line the repo's playtest script prints
(the repo's tester launch line), since that names the run's own role and lane.

`review` and `tester` run with `OPENCODE_CONFIG` unset and refuse a server that exposes Playwright.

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
