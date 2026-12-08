# Plan state in Markdown

Every plan keeps its state in Markdown in its store folder, `<store>/plans/<stem>/` (`plan` skill
"File name"), never committed, since the work tool's tickets hold no plans; its tickets, selection
and deferral go through `work` (SKILL.md "The work tool"). Dispatch, acceptance and handoff stay in
SKILL.md.

## Unblock and select

SKILL.md "Round" steps 1–2. First recheck every block in each open plan's status (`## Next`,
`## Blocked`): a blocker that is a closed ticket or a checked-off plan item is done — clear the
block, log `unblock: <item> — <blocker> landed <sha>`, and the item is startable again. Then select
15–20 eligible tickets (the repo's standing delegation), or every one when fewer are eligible, since
a plan's fixed cost — planning, gate, close — pays off only across many items: in the delegation's
priority order, then highest severity first, filling from the next group or area once one runs
out. Before planning, a `bee-scout` checks the selected tickets against the history and the
current code, since a ticket can outlive its fix: one already done is closed (`work close <ID>
--drop "done in <sha>"`), one duplicating an open ticket is merged (`--dup`), and the next
eligible ticket takes its place. A selected ticket whose body holds `Plan: <stem>`, naming a
`ready` plan, brings that plan into the round (SKILL.md "Round" step 3).

## Deferral bookkeeping

SKILL.md "Round" step 3: undoing a deferred set preserves plan, status, log and ticket
bookkeeping. A deferred item with unlanded work keeps it on `keep/<item>`: confirm the branch
contains the lane tip (`git -C <lane> merge-base --is-ancestor HEAD keep/<item>`), then return the
clean, editor-stopped lane by detaching it at the target tip under the repo's lane guard (its
`lane_tool`'s `reserve`, where `.bees/config.json` names one), since a lane left on its task branch
is in use. Release or defer the ticket separately: release each deferred item's ticket with `work release <ID> --defer "<what landed,
the blocker and last output, open Fixes, any unanswered question, its keep/ branch>"`, remove its
Fixes lines from status and its entries from the gates, and log `defer: <item> — <reason>`.

## Batch plan bookkeeping

A batch plan (SKILL.md "Small rows skip planning") carries `Stage: ready` and a log, and its items
quote each ticket's title and description verbatim when created, since the ticket closes before its
review. Whether one bee takes several of its tickets follows the pilot rule in [SKILL.md "Small
rows skip planning"](../SKILL.md#small-rows-skip-planning).

## Status file, log and landing

A plan keeps state in its folder's `status.md`, a copy of [`templates/status.md`](../templates/status.md),
and `log.md`, store files, nothing derived. The status file holds only unfinished work: a
line whose work is done is deleted, never struck or marked ✅, because the checklist, the log and
`git log --grep` already record it and a growing file is reread every session. `Next` lists only
`<ID> after <IDs>`; a note for a later unit's brief goes into that unit's plan section.

Once a hand-back is accepted (SKILL.md "Status and acceptance"), land it as a `run_in_background`
Bash call, since its reruns take minutes and a foreground landing idles every slot, by the
repository's lane-integration step over `"$HOME/.claude/skills/bees/scripts/bees-land" <target-checkout> <lane> [--push] [message]`:
it rebases the lane onto the target, squashes it into one commit, keeps a target's uncommitted
edits (such as the owner's in `~/.config`) and leaves the lane detached at the squash, landed and
ready for its next unit; never stash, reset or cherry-pick in a target, since those refuse or
discard the edits. Then mark the item's row `✅` in `plan.md`, log the landing accept using plan "Log", including landed <new> and
ending with cost <n> tokens or cost $<n>, and write `<ID> · landed <new> · review <out-file>` in Now until its `review:`
line is logged. Start its review (SKILL.md "Status and acceptance")
and log `[<ID>] review: <new> <clean | findings <ids> → Fixes> (<file>)`.

**No plan commits**: one commit per item, holding only its code. The plan, status file, log and
`work/` are store files, edited in place and never committed or folded into a landing, so a handoff,
dispatch, review line, decision, accept line, Resources or Now/Next edit is saved when written and a
stopping session has nothing to commit.

## Fixes lines

Each Critical or Major finding (SKILL.md "Fixes") is one line, `- [ ] <id> · <item> ·
<severity> · <reviewer's exact fix> (<review file>)`, deleted once its fix lands: in a plan's status
file, or on a plan-less ticket kept on the ticket (`work update`), since it has no status file. Log
each recheck, clean or not, against the fixed tip as `[<item>-fix<n>] review: <sha> recheck
<APPROVE | ids open> (<file>)`, in the plan's log or on the ticket.

## Close

SKILL.md "Lifecycle" step 7: a plan closes once every covered item and fix unit has landed with a
`review:` line and no open Critical or Major Fixes line names one; its gate then follows that step.
