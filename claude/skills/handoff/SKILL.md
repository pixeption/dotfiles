---
name: handoff
description: >-
  Spawns a fresh Claude Code session in a new Rex or kitty tab and hands it the current work as its first prompt, instead of writing a handoff document; this session stays open. Use when the user mentions a "handoff" or wants to "hand off", "continue in a new/fresh session", "start a clean session and keep going" or "pass this to another session", or when the context hook says to hand off.
---

# Handoff to a fresh session

Spawn a new interactive Claude Code session in a new terminal tab whose first prompt is the handoff
message, so it starts working at once. The user takes over the new tab; **this session stays open**
as a fallback.

## When the context hook fires

A global `PostToolUse` hook ([scripts/context-nudge](scripts/context-nudge)) injects "Context at
<n>k: … hand off" once per session, because a fresh session costs less than carrying a long context
every turn. Finish the step in hand and start nothing new, then hand off below without asking — the
user already chose this. A bees orchestrator follows bees reference/handoff.md "Checklist" instead.

## Prerequisites

- `claude --version` ≥ 2.1.224 (cross-session messaging).
- A terminal the script can open tabs in. Inside Rex (`$REX_BLOCK` set, `rex` on PATH) it opens a
  tab in this Rex session; anywhere else it needs kitty remote control: `kitty @ ls` succeeds and
  `$KITTY_LISTEN_ON` is set. If neither, tell the user to enable `allow_remote_control yes` + a
  listen socket in kitty.conf, or to open the tab themselves and give you the session name.

## Compose the message

Write it yourself from the current conversation, before spawning anything — it replaces the handoff
document and is the new session's whole context (it never sees our history or files). Plain text,
self-contained:

- **One-line summary** on the first line (the preview the user sees).
- **What we did / current state** — concrete changes, decisions, anything half-finished.
- **Next steps** — the ordered list of what the new session should do.
- **Key files** — by path; `@`-mentions are fine, nothing is auto-attached.
- **Gotchas / constraints** — what would bite a fresh context (build profile, a flaky test, a
  decision *not* to do something).

Tight and factual; never the transcript.

## Spawn it

Write the message to a file (or pipe it on stdin) and run:

```bash
"${CLAUDE_CONFIG_DIR:-$HOME/.claude}"/skills/handoff/scripts/spawn-handoff.sh \
  --cwd "$(pwd)" --task "fix pipeline-ui frictions" \
  --model '<exact current model id>' /path/to/message.txt
```

- **`--model` is required** — the exact model id from your system prompt, quoted (ids can carry
  `[...]`). The model is not in the environment, and without it the handoff would land on the CLI
  default; the script exits 2. Effort is inherited from `$CLAUDE_EFFORT`. Override either only when
  the user asks for a different model or effort.
- **`--task`** names the tab after the work: slugified, a leading date dropped (`11-5-round-batch-2`
  → `round-batch-2`), and a ` (N)` copy number added past the live handoffs sharing its name:
  `fix-ui`, `fix-ui (2)`, `fix-ui (3)`. A trailing `-N` is part of the name, often an id, so
  `bug-123` → `bug-123 (2)`, never `bug-124`. With no `--task` the base is `handoff`. `--name` sets
  an exact name with no number.
- **A handoff from a handoff tab** takes that tab's own name as its base and ignores `--task`, so
  `fix-ui (2)` hands off to `fix-ui (3)`; a trailing `continued` in `--task` is dropped, since the number
  already says it.
- `--os-window` opens a separate window (kitty only); `--dry-run` previews without spawning and
  prints which terminal (`term:`) it would use.

The script resolves `claude` even off a non-login PATH, forwards `CLAUDE_CONFIG_DIR` (the new tab
gets the terminal's env, not yours), and launches `claude --name <name> --settings
'{"crossSessionInbound":"accept"}' "<message>"` with the message as one argv element, so newlines,
quotes, `$` and backticks are safe. It prints `NAME=<name>` and `WINDOW=<id>`; capture both.

Under Rex, exit 3 with `rex whoami failed` means the Rex server did not answer: give the user its
error and the message file. Under kitty, the script retries the remote-control probe itself, so exit 3 with `kitty @ ls failed` means
kitty did not answer after four tries: run the script once more, and if it fails again give the user
kitty's error and the message file — the manual fallback needs remote control too. Only when the
`claude` binary is missing, read [reference/manual-fallback.md](reference/manual-fallback.md) and
follow it.

## Report

Optionally `ListAgents` to see `<name>` come up busy. Then give the tab name and "switch to the
`<name>` tab to drive it; this session stays open." Do **not** close this session.

Done when the new tab is running on the handed-off model and the user has its name.

## Notes / failure modes

- **Approval hold instead of delivery:** if the send is held for approval, the `--settings '{"crossSessionInbound":"accept"}'` was dropped (e.g. bad JSON quoting) — the user can approve the dialog in the new tab once, or re-spawn with the setting fixed.
- **Name collision:** if a live session already uses `$name`, Claude Code renames the new one to a variant, so the name you `@`-mention may not match. Numbering makes this rare (it counts only the windows this script opened); if `ListAgents` shows a variant, message the variant.
- **Don't hand off denied work:** never ask the new session to do something that was denied or blocked in this session — route that back to the user instead. Permission boundaries are per-session; the fresh session will hit its own prompts.
- **This is not context transfer.** Only the message text crosses. If the user actually wants the *same conversation* (full context/files) in another terminal, that's `claude --resume` / session resume, not this skill — say so.
