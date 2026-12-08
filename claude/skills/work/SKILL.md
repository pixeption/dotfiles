---
name: work
description: Rules for using the work tool, the git-backed store of a repo's tickets (tasks, bugs, findings), owner questions and specs - searching, filing, linking specs, asking the owner, claiming and closing. Use before starting work on a ticket or any work-tool write, or when the user mentions tickets, specs, asks, the board or `bees-work`.
---

# The work tool

A repo is on the work tool when it holds `.bees/config.json`. Run the tool as `bees-work`
(`~/.local/bin/bees-work`); `bees-work help` lists every command. `help` and this skill write it
`work`, which is not a command on PATH. This skill holds only the rules the tool does not enforce:
it refuses data corruption and misuse, and notes the rest.

## The store

- Tickets, ASKs and specs live on the git ref `refs/work/store`, shared by every worktree of the
  repo: a write is seen by every lane at once, with no push.
- Read and write it only through the tool, never by hand, since a hand edit skips its checks.

## Kinds and IDs

- `task` and `bug` share one number sequence, so a bare number (`2231`) names its ticket.
- A `finding` (something not yet certain) and an `ask` (questions for the owner) get a random
  handle (`FIND-3fa91c`, `ASK-3fa91c`); a finding turned into a bug or task
  (`work update <ID> --kind`) takes the next number, and its old ID points to it.
- A `spec` is a rule of one area, `AREA-<n>` (`PROC-3`), filed with `work file spec AREA`. No ID
  is ever reused.

## Ready and blocked

- Start from `work find --ready` and keep its order. When a parent is shown with indented sub-tasks, only those sub-tasks are startable; the parent is a group heading.
- A ticket is blocked while any ticket in its `--blocked-by` list is open, and unblocks by itself
  when the last one closes; waiting on another ticket is always a block, never a deferral.
- Defer (`work release <ID> --defer "<why>"`) only what nobody should start for a reason no ticket
  tracks; it stays out of Ready until `work update <ID> --state open`.

## Filing

- **Search before filing**: `work find <regex>` first, and merge a duplicate the filing echo shows
  with `work close <dup> --dup <kept>`, since two tickets split one problem's evidence.
- **Link specs**: file with `--link` every spec a ticket touches (and any related ticket), since
  the echo and "linked from" read them; `work update --link` replaces the list, so pass every link
  to keep. Read the specs the echo shows: work contradicting one, or that no spec covers, asks the
  owner. After changing a spec, `work find` what links it.
- **A title is one plain line**, for every kind (task, bug, finding, ask), naming the problem or
  the wanted outcome, clear without the body, since the board and `work find` show titles alone;
  evidence, steps, file:line and options go in `--body`. Write both for a human reader: plain words, no shorthand.
- **A spec's statement is a bullet list**, one rule per line (`- ...`), each a plain sentence of
  what is true now, since a paragraph of rules is unreadable on the board; a change rewrites its
  line.
- **A spec cites no ticket or plan**: link the ticket to the spec (`--link`) instead, since
  tickets close and plans are deleted while the spec stays; git keeps its history. Another spec
  may be named, since a spec ID is never reused.

## Asks and owner jobs

- **Batch a ticket's questions**: `work file ask "<decision>" --for <ID> --questions ...` holds all
  known questions for `<ID>` in one ASK. If a distinct question arises while that ASK is open,
  file another ASK for the same ticket.
- **Search before asking**: `work find --kind spec` and `work find --kind ask` first; reuse a
  matching answer and reference a matching open question, never ask it again. A question that
  reopens an answered one names the spec it reopens and why.
- Filing an ASK blocks `<ID>`, so it leaves Ready until the last answer. An answer the owner gives
  in chat is recorded with `work reply <ASK-ID> ... --owner`. An answer that binds later work
  becomes a spec (`work file spec`, `work update`). An ASK ends with its last answer; close one
  (`--drop "<why>"`) only when its questions no longer matter, since that unblocks `<ID>`
  unanswered.
- **Owner jobs**: a job only the owner can do is a task carrying the tag the repo's CLAUDE.md
  names for owner work (`--tag Owner`), with no ASK, since it is an action, not a question.

## Claims

- Every writer sets `WORK_ACTOR` to its session's name, the one `ListAgents` gives it, then its
  model or, for a bee, its lane (`bees-work-d2/opus`, `bees-work-d2/lane-2`), since a claim then
  names the session to message about the ticket.
- **Claim before you start**: before your first edit or run for a ticket, including one the owner
  names in chat, claim it with a note on what you do (`work claim <ID> "<note>"`) and update the
  note as you go (`work update <ID> --note`), since `work find --ready` hides only claimed tickets
  and another lane would start an unclaimed one too.
- A claim the board shows red may be forgotten. Release it only after confirming its lane no
  longer exists (the repo's lane list where it has one, otherwise `git worktree list --porcelain`
  in the claim's repository); if you cannot identify the lane, leave the claim, since
  a live lane may still be working.

## Closing

- **Close after landing**: close each ticket (`work close <ID>`) once its work has landed, since
  the tool closes nothing itself. A ticket that needs no work is closed with `--drop "<why>"`.
