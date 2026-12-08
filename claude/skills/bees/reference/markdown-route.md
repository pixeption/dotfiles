# Plan state in Markdown

Every plan keeps its state in committed Markdown beside its doc, since the work tool stores no
plans; its tickets, selection and deferral go through `work` (SKILL.md "The work tool"). Dispatch,
acceptance and handoff stay in SKILL.md.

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
eligible ticket takes its place. A selected ticket whose body holds `Plan: <plan>.md`, naming a
`ready` plan, brings that plan into the round (SKILL.md "Round" step 3).

## Deferral bookkeeping

SKILL.md "Round" step 3: undoing a deferred set preserves plan, status, log and ticket
bookkeeping. Release each deferred item's ticket with `work release <ID> --defer "<what landed,
the blocker and last output, open Fixes, any unanswered question, its keep/ branch>"`, remove its
Fixes lines from status and its entries from the gates, and log `defer: <item> — <reason>`.

## Batch plan bookkeeping

A batch plan (SKILL.md "Small rows skip planning") carries `Stage: ready` and a log, and its items
quote each ticket's title and description verbatim when created, since the ticket closes before its
review. Whether one bee takes several of its tickets follows the pilot rule in [SKILL.md "Small
rows skip planning"](../SKILL.md#small-rows-skip-planning).

## Status file, log and landing

A plan keeps state in `<plan>.status.md`, a copy of [`templates/status.md`](../templates/status.md),
and `<plan>.log.md`, committed, nothing derived. The status file holds only unfinished work: a
line whose work is done is deleted, never struck or marked ✅, because the checklist, the log and
`git log --grep` already record it and a growing file is reread every session. `Next` lists only
`<ID> after <IDs>`; a note for a later unit's brief goes into that unit's plan section.

Once a hand-back is accepted (SKILL.md "Status and acceptance"), land it as a `run_in_background`
Bash call, since its reruns take minutes and a foreground landing idles every slot, by the
repository's lane-integration step (marking `<ID>=✅ <count>`,
which folds the plan, `<plan>.status.md` and the log into the item commit; a target checkout holding uncommitted edits, such as the owner's in
`~/.config`: run `"$HOME/.claude/skills/bees/scripts/bees-land-dirty" <repo> <sha> --fold-plan <plan>`, never stash, reset or cherry-pick there,
since those refuse or discard the edits); log the landing accept using plan "Log", including landed <new> and
ending with cost <n> tokens or cost $<n>, write `<ID> · landed <new> · review <out-file>` in Now until its `review:`
line is logged, and `reuse` the lane at once. Start its review (SKILL.md "Status and acceptance")
and log `[<ID>] review: <new> <clean | findings <ids> → Fixes> (<file>)`.

**Commit cadence**: one commit per item, plan files folded into its landing. Never commit the
plan, status file or log yourself: a handoff, dispatch, review line, decision, accept line,
Resources or Now/Next edit stays uncommitted in integration and rides the next landing, since a
commit per edit buries the landings in the history. When the session stops (an owner wait, `ready`
or the close), run `"$HOME/.claude/skills/bees/scripts/bees-round" checkpoint <ctx> "<reason>"` once: the one docs-only commit, by path.

## Fixes lines

Each Critical or Major finding (SKILL.md "Fixes") is one line, `- [ ] <id> · <item> ·
<severity> · <reviewer's exact fix> (<review file>)`, deleted once its fix lands: in a plan's status
file, or on a plan-less ticket kept on the ticket (`work update`), since it has no status file. Log
each recheck, clean or not, against the fixed tip as `[<item>-fix<n>] review: <sha> recheck
<APPROVE | ids open> (<file>)`, in the plan's log or on the ticket.

## Close

SKILL.md "Lifecycle" step 7: a plan closes once every covered item and fix unit has landed with a
`review:` line and no open Critical or Major Fixes line names one; its gate then follows that step.
