# Intake: where a reported gap goes

Read when a report lists a gap or a task found during a run. SKILL.md "Intake" holds who writes
what; this table is the only place gap routing is stated, and the root `CLAUDE.md` links here
through it. A backlog row's columns and ids are defined once, in the `docs/backlog.md` header.

| Found | Where it goes |
|---|---|
| A defect or missing capability in an owned package (game-core, game-build) that the current unit would otherwise work around | fixed at the owning source first — its own unit, test and review — before the dependent work continues, never shimmed; not cleanly fixable at the root → stop and surface it (global `CLAUDE.md` "Owned packages") |
| An owned-package defect the unit observed but does not depend on | a backlog row, state `review`, fixed at the owning source when picked up |
| Blocks the current unit, not an owned package | fixed in that unit |
| Obvious bug, clear fix, inside the unit's own area | fixed in that unit as its own commit |
| No correctness defect: a missing or misplaced test, a docs or comment nit, a cleanup or refactor idea, or a friction with a workaround | the agent's report only, never a backlog row — an unscheduled nit is noise the owner has to triage |
| A wrong result, a flaky check, a recurring cost without a cheap workaround, or a missing capability (tooling or player-facing) | a backlog row, state `review`, with the next id of its type |
| A decision only the owner can make, no active plan | a DESIGN row in the question shape (`briefs.md` "Consults"), state `review` |
| Same gap again | extend the matching row's Description; never a second row |
