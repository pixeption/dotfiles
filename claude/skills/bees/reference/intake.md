# Intake: where a reported gap goes

Read when a report lists a gap or a task found during a run. The files, rows and question lines named here are the homes off the work tool; on it the same route files through `work` (SKILL.md "The work tool"): a row is a task or bug, a finding or proposed row a `finding`, a rule a spec, an owner-backlog row a task tagged for owner work (`work` skill "Asks and owner jobs"), and a question an ASK (`briefs.md` "Consults"). SKILL.md "Intake" holds who writes
what; this table is the only place gap routing is stated, and the root `CLAUDE.md` links here
through it. A backlog row's columns and ids are defined once, in the `docs/backlog.md` header.

Work traces to rules: a discovery becomes future work only as a backlog row whose Rules names the
rules it serves, written by the orchestrator — where the repo keeps a findings file, only once the owner's triage accepts it — and picked up only when a plan selects it
([`plan-lifecycle.md`](plan-lifecycle.md) "Planning a plan"); a unit never takes on work its
approved acceptance does not hold.

| Found | Where it goes |
|---|---|
| A defect or missing capability in an owned package (game-core, game-build) that the current unit would otherwise work around | fixed at the owning source first — its own unit and review — before the dependent work continues, never shimmed; not cleanly fixable at the root → stop and surface it (global `CLAUDE.md` "Owned packages") |
| Blocks the current unit's approved acceptance, not an owned package | an implementation-time blocker (SKILL.md "Fixes"): a Fixes line on that unit; it corrects execution and queues no future work |
| A review's or audit's unfixed Minor, Nit or aside that names nothing a user or caller would hit — a spec silent on a case the code handles consistently, a state no run has reached, a form nothing uses, a path only a hand-run meets | no finding, since triage drops these and each costs a triage pass: log `[<item>] decision: <id> not filed — <why>` (a plan-less ticket: on the ticket); the review file keeps it. A friction met in use is never this row |
| Anything else a rule covers: a defect, a wrong result, a flaky check, a recurring cost, a missing capability, an owned-package defect the unit does not depend on | a finding the orchestrator writes in the repo's findings file, where it has one, its Rules naming those rule IDs, the ID the findings file's header allocates; else a proposed backlog row, state `review`; it becomes work only once triage accepts it and a plan selects it |
| A checkable rule accepted without its check | a finding by the row above, its Rules naming that rule; the rule's `**Check:**` reads `unchecked: <finding id>` |
| Owner feedback on what the game should be | the repo's feedback rule; rows left `unsorted` go to the repo's designer agent (`sort feedback`), where it has one |
| A playtester finding, where the repo has one | by its group: **breaks rule `<ID>`** → a finding by the rule rows above, matched by that rule ID; seen before (an open row, or a prior finding whose row a finishing commit deleted) → a finding proposing one durable check for that rule, or an update to the open one, citing the matching row — never a row directly (the repo's workflow "Designer and playtester" says where to look); **no rule covers it** → a question by the last row, never a row; **blocked by the harness** → a tooling row by the rule rows above |
| Same gap again | before filing a row or finding, search the open entries of every backlog file; for each match, merge into it, supersede it, or keep both with a one-line reason in the new entry's Description. To supersede, delete the older entry in the filing commit and name both IDs in its subject (`docs(backlog): <new> supersedes <old>`). |
| An observation no rule covers | a finding (or proposed row) by the rule rows above, Rules `none`; triage sends one adding player-facing behaviour no rule describes to the owner as a question |
| [An action only the owner can take](#an-action-only-the-owner-can-take) | See the owner-action route below. |
| A decision only the owner can make, or work that would break a rule | on the work tool, a blocking ASK in the question shape; off the work tool, a DESIGN row. Follow `briefs.md` "Consults" for active-plan status. The DESIGN row takes the next backlog id, written where the owner reads: the repo's owner backlog where it has one, its Blocks naming the rows it holds, else the backlog, state review, Rules none; it authorizes no task until answered |

## An action only the owner can take

Examples: an account, store console, secret, signing, upload, or a physical tap on a phone the device harness cannot make (a system dialog, a purchase sheet).

Route: a row in the repo's owner backlog where it has one, its Blocks naming the rows or items it holds; the blocked row or `owner:` line links its id instead of restating it, and the work around it still runs; without an owner backlog, a question by the next row
