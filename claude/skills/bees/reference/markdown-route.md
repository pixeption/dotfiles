# The Markdown route: plan state, and backlogs off the tool

Every plan keeps its state in committed Markdown beside its doc, since the work tool stores no
plans: read "Status file, log and landing", "Fixes lines" and "Close" for any plan. A repo off the
tool (no `.bees/config.json`) also keeps its backlog in Markdown, by "Sort", "Unblock and select",
"Deferral bookkeeping" and "Rows line"; a repo on the tool runs those steps by SKILL.md "The work
tool". Dispatch, acceptance and handoff stay in SKILL.md.

## Sort

SKILL.md "Round" step 1 and plan-lifecycle "Planning a plan" step 0: brief the repo's designer
`sort feedback` over every `unsorted` backlog row and write each verdict as the row's Rules — a
rule it breaks → that rule ID (a fix row); clear in its own words → `feedback`; a conflict or
unclear words → a `Q<n>` owner question in the question shape, Rules = `Q<n>` until answered,
with a DESIGN row, written where [`intake.md`](intake.md) puts it, plus a journey entry when only
play can confirm it. A `duplicate <ID>` verdict merges the row into `<ID>` — its words appended
to that Description, its Rules added — and deletes it, committed by path as `docs(backlog): merge
<row> into <ID>`.

## Unblock and select

SKILL.md "Round" step 2. First recheck every block in each open plan's status (`## Next`,
`## Blocked`) and each row's Description: a blocker that is a row gone from the backlog (its
finishing commit names it: `git log --grep <id>`) or a checked-off plan item is done — clear the
block, log `unblock: <item> — <blocker> landed <sha>`, and the item or row is startable again.
Then select 15–20 delegated rows (the repo's standing delegation), or every one when fewer are
eligible, since a plan's fixed cost — planning, gate, close — pays off only across many items:
rows the delegation leaves eligible — a row needs no rule of its own, only none it would break —
on no open plan's `Rows:` line, in the delegation's priority order, then highest Severity first,
filling from the next group or area once one runs out. Before planning, a `bee-scout` checks the
selected rows against the history and the current code, since a row can outlive its fix: one
already done is deleted by a commit naming it and that evidence (`docs(backlog): <id> already done
in <sha>`), one duplicating an open row is merged as in "Sort", and the next eligible row takes
its place. A selected row whose Description holds `Plan: <plan>.md`, naming a `ready` plan,
brings that plan into the round (SKILL.md "Round" step 3).

## Deferral bookkeeping

SKILL.md "Round" step 3: undoing a deferred set preserves plan, status, log and backlog
bookkeeping. For each deferred item, restore its backlog row if landing deleted it, or add one if
it had none; set its State `deferred`. Record what landed, the blocker and last output, open Fixes,
and any unanswered question in its Description. If the lane branch was saved as `keep/<item>`,
record that branch there too. Remove its Fixes lines from status and its entries from `Rows:` and
the gates, and log `defer: <item> — <reason>`.

## Batch plan bookkeeping

A batch plan (SKILL.md "Small rows skip planning") carries `Stage: ready` and a log, and its items
quote each row's or ticket's title and description verbatim when created, since landing deletes a
row before its review. Off the tool it also holds a `Rows:` line ("Rows line"), committed before
any dispatch so it reserves them. Whether one bee takes several of its rows follows the pilot rule
in [SKILL.md "Small rows skip planning"](../SKILL.md#small-rows-skip-planning).

## Rows line

plan-lifecycle "Planning a plan" step 1, off the tool: the plan's header lists every row it takes
on one `Rows:` line, which alone marks them held while the plan is open — no backlog state does —
and each item's landing deletes the rows its Covers takes (the repo's lane-integration step).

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
