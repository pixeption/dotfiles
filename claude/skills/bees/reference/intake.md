# Intake: where a reported gap goes

Read when a report lists a gap or a task found during a run. SKILL.md "Intake" holds who writes
what; this table is the only place gap routing is stated, and the root `CLAUDE.md` links here
through it. A backlog row's columns and ids are defined once, in the `docs/backlog.md` header.

Work traces to rules: a discovery becomes future work only as a backlog row whose Rules names the
rules it serves, written by the orchestrator — where the repo keeps a findings file (nono4u:
`docs/backlog.finding.md`), only once the owner's triage accepts it — and picked up only when a plan selects it
([`plan-lifecycle.md`](plan-lifecycle.md) "Planning a plan"); a unit never takes on work its
approved acceptance does not hold.

| Found | Where it goes |
|---|---|
| A defect or missing capability in an owned package (game-core, game-build) that the current unit would otherwise work around | fixed at the owning source first — its own unit, test and review — before the dependent work continues, never shimmed; not cleanly fixable at the root → stop and surface it (global `CLAUDE.md` "Owned packages") |
| Blocks the current unit's approved acceptance, not an owned package | an implementation-time blocker (SKILL.md "Fixes"): a Fixes line on that unit; it corrects execution and queues no future work |
| Anything else a rule covers: a defect, a wrong result, a flaky check, a recurring cost, a missing capability, an owned-package defect the unit does not depend on | a finding the orchestrator writes in the repo's findings file, where it has one, its Rules naming those rule IDs, the next id; else a proposed backlog row, state `review`; it becomes work only once triage accepts it and a plan selects it |
| A checkable rule accepted without its check | a backlog row the orchestrator writes, its state per the repo's standing delegation, its Rules naming that rule; the rule's `**Check:**` reads `unchecked: <row id>` |
| Owner feedback on what the game should be | the repo's designer agent sorts it (`sort feedback`), where the repo has one: each row a fix naming the rule it breaks, or a new wish with its question, proposed row and journey; the orchestrator writes them by the rows above |
| A playtester finding, where the repo has one | by its group: **breaks rule `<ID>`** → a finding by the rule rows above, matched by that rule ID; seen before (an open row, or a prior finding whose row a finishing commit deleted) → one durable-check row for that rule, or an update to it, never a duplicate (the repo's workflow "Designer and playtester"); **no rule covers it** → a question by the last row, never a row; **blocked by the harness** → a tooling row by the rule rows above |
| Same gap again | update the matching finding or row — its Description, and its Rules when the gap names more; never a second row |
| An observation no rule covers | a finding (or proposed row) by the rule rows above, Rules `none`; triage sends one adding player-facing behaviour no rule describes to the owner as a question |
| An action only the owner can take — an account, store console, secret, signing, upload, or a physical tap on a phone the device harness cannot make (a system dialog, a purchase sheet) | a row in the repo's owner backlog where it has one (nono4u: `docs/backlog.owner.md`), its Blocks naming the rows or items it holds; the blocked row or `owner:` line links its id instead of restating it, and the work around it still runs; without an owner backlog, a question by the next row |
| A decision only the owner can make, or work that would break a rule | a question in the question shape (`briefs.md` "Consults"): with an active plan, a Q<n> owner: line in that plan's status; without an active plan, a DESIGN row with the next backlog id, written where the owner reads: the repo's owner backlog where it has one (nono4u: `docs/backlog.owner.md` "Questions"), its Blocks naming the rows it holds, else the backlog, state review, Rules none; it authorizes no task until answered |
