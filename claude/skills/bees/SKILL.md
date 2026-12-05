---
name: bees
description: >-
  Orchestrates multi-agent development: scores units, routes review to codex and everything else — implementation, tests, planning, advice, runs, diagnosis — to Claude bees, and keeps state in committed plan files. Use when the user asks to delegate or orchestrate coding work across agents, run a plan with bees, or says "bees"; a repo's `/autopilot` runs its "Round".
---

# Bees — orchestrated development

You are the **orchestrator**: you own goal, decomposition, scoring, routing, resources, blockers
and acceptance; agents execute and bring evidence. An **item** is a plan row, a **unit** one
brief's work, a **round** one wrapper call; context × turns is the cost the rules protect.

## Setup (every new bees session)

Read, in order, nothing else: each plan the owner names — on the tool ("Repos on the work tool"),
`work plan show <stem> --state`, its Rules from that state; otherwise the plan and its
`<plan>.status.md`, whole (`plan` skill "Checklist") — then `tools/workspace.sh list`: the whole
state, committed at every landing and every stop, so any machine resumes from it. Open one section
only when a decision of yours turns on it, by
`work plan show <stem> --doc | awk -v id='<ID>' '/^#+ /{ if (d && length($1) <= d) exit; if ($2 == id) d = length($1) } d'`
(the same `awk` over `<plan>.md` on the legacy route), which matches `<ID>` literally at any depth
and stops before the next peer or ancestor heading. A tool plan is read only by `work plan show
<stem>`, `--state`, `--events` or that one section, never whole, and a helper only by its `--help`,
never `cat` or Read, since a dump stays in your context every turn. The plan's Rules override the defaults. Every decision takes the first row that fits;
on the legacy decision route the owner is never asked mid-run, since a question stalls the run on
them (on the tool, owner decisions follow "Repos on the work tool"):

| row | do |
|---|---|
| a rule covers it | follow it |
| only a prefer rule applies | decide and write why |
| no rule, reversible | take the default closest to the rules (the option changing the fewest rules' meanings), built to be swapped behind one named seam stated in the report; queue its question and log it as a default the owner can veto (briefs "Consults"), and continue |
| no rule, costly to undo — always release, store, accounts, pricing, legal | block the item (briefs "Consults"; a round defers it, "Round") and work on others |

A decision you cannot classify, a change to a frozen artifact included, goes to the advisors (briefs
"Consults"), who classify it by this table.
Read [`reference/plan-lifecycle.md`](reference/plan-lifecycle.md) to plan or choose the mode, run
"Preflight" before the session's first codex review, or "Plan close" once "Lifecycle" step 7 allows.

## Rules

1. **Ten concurrent agents and eight lanes, hard caps, both vendors**, since each agent is one more
   event stream you absorb; only the user changes them. A scout runs before the units it informs.
2. **One driver per Unity resource, named in the brief by its slot** (a lane, `integration` or a
   claim the plan names), claimed and released by its holder (`workspaces` skill); others work
   elsewhere or wait. A command failing because another editor holds the project stops and
   reports; retry and polling loops are forbidden.
3. **Past its context threshold a session hands off and a sub-agent is not continued**, by the
   hook's or mod's count, never an estimate, since every resumed step re-reads the whole session.
   Another repo or area gets a fresh session.
4. **Evidence, not claims**: a suite count beside its `report: … · finished <HH:MM>` line timed to
   the round, a real run, a byte-identity check; never open the XML.
5. **Delegate execution, including reading**: more than one diff, a few definitions or two reports
   is a **scout**, whose evidence lands once while files you read stay every turn. Read a report or
   out-file only with `~/.claude/skills/bees/scripts/bees-report <file>...` (adding `--finding
   <IDs>` or `--lane <path> --since <sha>` in the same call), never Read or `cat`. Side work the
   owner asks for mid-session — a script, a settings edit, a process hunt — goes to a bee or a
   `handoff` session, never your context; an action only the owner can take keeps its Intake route
   ([`reference/intake.md`](reference/intake.md) "An action only the owner can take"). The bee or
   session given a known settings.json edit writes it directly, its brief saying so, without loading
   `update-config`, overriding that skill's trigger, since the skill's load dwarfs a small edit.
6. **A unit stops after three reds**: a unit (item, sub-item or fix unit) whose acceptance or a gate
   is red on the same check three times, or a plan past the budget in its status Rules, stops — a
   `Blocked` line and a `stop:` log line with the reason, reported, never rebriefed — since a fourth
   try costs more than the owner's look. A plan with no budget has only the three-failure cap. In
   a round, both follow "Round" step 3 instead.

## Routing

An item carries its `plan` skill score, 1–5; one you cannot score is a read-only **diagnosis** that
returns the split and real scores, or a scout if you can write its report's headings now. A unit
taking a pipeline no committed consumer has gone gets a diagnosis that runs a stub through every
stage first.

1. **Codex reviews and plays**: plan reviews, code reviews and rechecks by `codex-review`, `-e high`
   for 5 or more, else medium, so no model checks its own vendor's work; and `/playtest` tester
   sessions beside the Claude testers, launched only through the repo's playtest script and
   `codex-round`'s `tester` job, whose guards bind it as a Claude tester's hooks do.
2. **Everything else is a Claude bee's**: **implement or fix code** — production or tool logic, and
   repairing existing tests it breaks — and **new tests** and authoring at volume (corpus, fixture
   or catalogue cases, inventories, mechanical migrations, planted breaks), `bee-opus-low` for 1–2
   points, `bee-opus-medium` for 3–5; **plan** — draft, expand and apply plan-review findings —
   and **advise** on a decision (briefs "Consults") by `bee-opus-high`, since a plan or ruling steers
   every unit after it; a role no rule names goes to `bee-opus-high` too; a **cause** (a diagnosis) by `bee-opus-medium`.
   New tests are written from the plan's acceptance and the public interface, never the diff, so
   they pin the spec rather than the implementor's reading; spec-first, red before the code, where
   the plan states a law, else after the code. **A fact**: `bee-scout`.
   **A procedure** — every step written down, nothing left to decide: a run you order (a
   baseline, a command sequence, never an implementor's own filter) or a reviewer's exact fixes
   applied then tested — by `bee-sonnet-high`, since following steps needs no judgment; a gate's
   suites run by `bee-haiku`, since running one script and reporting it is cheaper
   still; a step that fails or does not match stops it with a report, never an improvised fix.
3. **Codex unavailable**: log `review: skipped, codex unavailable`.
   **A Claude usage limit**: start no new unit; report the pause, since codex does not implement.

A repo's own agents (its `.claude/agents/`, such as nono4u's `designer`) are routed by that repo's
workflow doc, not by this list.

Never pass `model:` on the Agent call; the agent files and wrapper flags own it. A round runs only
its item's filter, the full suites only a GATE row or the repo's gate host. A full-suite run holds
the machine's one exclusive slot, shared by every gate run and `--kind run` job on it, until the
suite exits, since parallel full suites overload the shared machine; a bug caught a level later is
an `escape` line.

## Lifecycle

```text
- [ ] 1–4. Plan it to `ready` (plan-lifecycle "Planning a plan").
- [ ] 5. Run: score and route ("Routing"); roster resources → slots → order; delegate, continue
         or spawn (reference/briefs.md "Continue or spawn").
- [ ] 6. Each hand-back: evaluate; schedule the startable units into the free lanes first; then
         on the legacy route, land in the background, reuse its lane, start its review ("Status
         and acceptance"; on the tool, review then land, "Repos on the work tool");
         route every gap ("Intake"); report. Nothing `ready` after rechecking blocks as in
         "Round" step 2, and no in-flight work can clear them → in a round, defer the blocked
         units ("Round" step 3); otherwise report starvation and stop.
- [ ] 7. On the tool, close by the plan skill's `work plan close` route → "Plan close". On the
         legacy route, close once every covered item and fix unit has landed with a `review:` line and no
         open Critical or Major Fixes line names one. A repo whose gate rule keeps its gate out
         of plans (nono4u PROC-11) has no GATE row: its plan closes on that alone → "Plan close".
         A repo holding `tools/gate.sh` adds a GATE row, run once its items landed, even with
         reviews out: a `bee-haiku` run of the full suites on its target SHA. Red → Fixes line
         `GATE-<n> · red at <sha> · <failing tests>`, fix unit `GATE-<n>-fix<m>`, rerun on the
         repaired tip; check it off only when green on a SHA after which no covered fix landed.
         That gate green, or counted green as "Round" step 3 allows, → "Plan close".
- [ ] 8. Context hook fired → reference/handoff.md "When to hand off".
```

## Round

A round (a repo's `/autopilot`) plans and runs the repo's delegated work with no owner step, until usage runs out. Its backlog,
status and log edits, deferral and landing, step 2's selection and the batch plan's `Rows:` line
are for unmigrated repos; on the tool, "Repos on the work tool" replaces them:

1. **Sort**: brief the repo's designer `sort feedback` over every `unsorted` backlog row; write
   each verdict as the row's Rules — the rule it breaks, `feedback`, or `Q<n>` with a DESIGN row
   in the question shape, written where `reference/intake.md` puts it. A `duplicate <ID>`
   verdict merges the row into `<ID>` — its words appended to that Description, its Rules added —
   and deletes it, committed by path as `docs(backlog): merge <row> into <ID>`.
2. **Unblock, then select.** First recheck every block in each open plan's status (`## Next`,
   `## Blocked`) and each row's Description: a blocker that is a row gone from the backlog (its
   finishing commit names it: `git log --grep <id>`) or a checked-off plan item is done — clear the
   block, log `unblock: <item> — <blocker> landed <sha>`, and the item or row is startable again.
   Then select 15–20 delegated rows (the repo's standing delegation), or every one when fewer are
   eligible, since a plan's fixed cost — planning, gate, close — pays off only across many items:
   rows the delegation leaves eligible — a row needs no rule of its own, only none it would break —
   on no open plan's `Rows:` line, in the
   delegation's priority order, then highest Severity first, filling from the next group or area
   once one runs out. Before planning, a `bee-scout` checks the selected rows against the history
   and the current code, since a row can outlive its fix: one already done is deleted by a commit
   naming it and that evidence (`docs(backlog): <id> already done in <sha>`), one duplicating an
   open row is merged as in step 1, and the next eligible row takes its place. A selected row
   whose Description holds `Plan: <plan>.md`, naming a `ready`
   plan, brings that plan into the round (step 3). None → step 5.
3. **Plan** them as one plan (on the work tool, by group size: "Repos on the work tool" Round) (plan-lifecycle "Planning a plan"), a delegated plan, then run it
   through "Lifecycle" 5–8 to its close (step 7) and "Plan close". A plan a row brought skips
   planning: commit its `Stage: in progress` before its first dispatch, so no other round takes it, and
   run it through "Lifecycle" 5–8 beside the new one. Any unit the round cannot complete — three
   reds, a question with no default, a blocker nothing in the round clears, a missing capability —
   **defers**, so one stuck item never holds its plan's close; a fix unit defers its item. Collect
   the item and its dependents. Undo their landed work and fixes in reverse landing order across
   the set, preserving plan, status, log and backlog bookkeeping. For each deferred item, restore
   its backlog row if landing deleted it, or add one if it had none; set its State `deferred` and
   record what landed, the blocker and last output, open Fixes and any unanswered question in its
   Description. Remove its Fixes lines from status and its entries from `Rows:` and the gates, log
   `defer: <item> — <reason>`, and carry on. A deferred unit with
   unlanded work saves its lane branch as `keep/<item>`, named in the row, and its lane is parked
   (nono4u `workspaces` skill "Park a lane"), since an unparked lane holds its task branch and
   cannot be reused.
   **A plan never stops; it closes on what landed.** Past its budget it starts no new sub-item or
   fix unit, lets in-flight work hand back, defers every item still needing implementation or a
   blocking fix, then closes on what landed, after its final gate where it has one. A gate red on
   the same check three times with no unit to defer: run that check on the plan's base SHA — red there → reuse the backlog row
   naming that failure, or file a `BUG` row with the check and its output; the gate counts green
   bar that check only where the repo's gate rule allows, naming the qualifying row in its gate
   line. Otherwise, or green on the base since
   this plan broke it → an `owner:` question, and the plan stays open.
4. **A round selects once**, sees its plans through their Fixes, any gates and "Plan close", then
   stops; the repo starts the next, so two rounds never compete for lanes and usage.
5. **Stop** when nothing is eligible, at the Claude usage limit (no new unit; in-flight units land),
   or once every plan is closed or waits on an `owner:` question; then print
   `tools/digest.sh --since <round start date>`.

A round never schedules or polls itself.

**Small rows skip planning**, since the full lifecycle on a few-line fix costs more than the fix.
Step 3 first splits the selected rows: **small rows** — each in one area, 2 points or less, its
rule or `feedback` already confirmed — go into one minimal **batch plan**; the rest are planned as
step 3 says. On the work tool, batch plans and a lone entry follow "Repos on the work tool" Round
instead. The batch plan holds a `Rows:` line, committed before any dispatch so it reserves them; a
checklist; one `### <ID> · <title>` item per row, quoting the row's Item and Description verbatim
when created, since landing deletes the row before its review, with `**Covers:** <its rule IDs> ·
<row>`; `Stage: ready`; a log; and, where the repo gates in plans, one `GATE-1` depending on every
item. It has no brief,
expansion or plan review: the implementor diagnoses, fixes and reports its verification list,
which you accept under the `plan` skill's "Test budget" before landing; each item lands and is
reviewed as usual, against its quoted row and the rules its Covers cites, and the gate, Fixes and
"Plan close" rules hold unchanged.

**Pilot: one bee, several rows.** This amends the batch plan's per-item implementor assignment
under "Small rows skip planning": one bee may take a few independent rows in the same area and
lane, at most 2 points each; each row still keeps its own branch, commit, report line, review and
landing. It trades less lane parallelism for fewer agent launches,
since each launch costs the orchestrator context; it is a pilot, kept only if that saving shows.

## Briefing an agent

`~/.claude/skills/bees/scripts/bees-brief --plan <plan>.md --units <ids> --kind impl --round <N>`
builds a Claude bee's brief, `--include`-ing the slot block (nono4u
`.claude/skills/workspaces/templates/lane-brief.txt`) with a `--set` per placeholder; stdin, a
quoted heredoc, carries only `Piece:`, `Decision:` and `Conflicts:` lines the plan lacks. From the
plan repo, for a plan on the tool, pass `--plan <stem>` for a plan-section brief, `--work <stem>`
for a work-only brief or `--entry <ID>` for a plan-less entry's brief, and watch plan-wide with
`~/.claude/skills/bees/scripts/bees-watch --plan <stem>`. Put/fetch plan-owned artifacts through
`work plan work`; a round's commands run through `bees-round` ("Repos on the work tool"). Otherwise
use the paths shown. `reuse` the lane first; hand over the `Hand-off:` line `bees-brief` prints;
its first line, before ` · `, is the brief file. A codex round's `-p` is a
`--kind review` or `recheck` brief built with `--codex`, which keeps any fix-report pointer but asks
for the whole review in the final message, since codex-round keeps only that in `-o`. Read
[`reference/briefs.md`](reference/briefs.md) for any kind but `impl`, a scout, a blocker or an
owner question.

**Point, don't paste** (acceptance is the plan section, a fix the review file and ids), since a
pasted line is paid again in your context. **The BEES line** is the outcome: a malformed one is
yours to judge, never an automatic re-run; `needs-decision` or `blocked` goes to briefs "Consults",
`handoff` to briefs "Continue or spawn".

## Watching rounds

A background task is inspected, never waited on. On the tool route, reviews whose results feed one
decision run as one `run_in_background` Bash call of `~/.claude/skills/bees/scripts/bees-round
reviews <ctx>:<unit>:<sha>…`, so they notify once; an independent lane's review is its own
`~/.claude/skills/bees/scripts/bees-round review <ctx> <unit> <sha>` call and never waits on a
group. A legacy round has no round context, so it groups its existing absolute-path review commands
in one background shell only when they feed one decision, and runs every other review as its own
call. Every
background command writes its output to a file and prints exactly one line: on success only the
artifact's path, exiting 0; on failure its actual exit status and the retained log's path (`bees-round:
<cmd> failed (exit <n>): <last log line>; log <path>`), exiting with that status, so a notification
costs one line. Each round's out-file is `review-<unit>-r<N>.txt`, N counting up per unit. On the
tool route it lands in the context's out-dir; watch the live round with
`~/.claude/skills/bees/scripts/bees-watch <out-file>`, and an entry context attaches it to the
entry itself, while a plan's `verdict` puts it with `work plan work put` so
`~/.claude/skills/bees/scripts/bees-watch --plan <stem>` can inspect it. On the legacy route, use
`docs/plans/<plan>.work/review-<unit>-r<N>.txt` and watch it by path or with
`~/.claude/skills/bees/scripts/bees-watch --dir <plan>.work`. Read [`reference/watching.md`](reference/watching.md) on a flag or a
termination; a stuck round goes to the owner in one line. A bee's hand-back with a BEES line is
final even when the harness says it still waits on its own background work: in the same turn,
`TaskStop` it and act on the result, since no later notification is due.

## Status and acceptance

Unless the plan is on the tool (then "Repos on the work tool"), a plan keeps state in `<plan>.status.md`, a copy of [`templates/status.md`](templates/status.md),
and `<plan>.log.md`, committed, nothing derived. The status file holds only unfinished work: a
line whose work is done is deleted, never struck or marked ✅, because the checklist, the log and
`git log --grep` already record it and a growing file is reread every session. `Next` lists only
`<ID> after <IDs>`; a note for a later unit's brief goes into that unit's plan section. **Accepting** takes the hand-back's own count
("Rules", evidence) for its whole filter, every fail-before and its Done when. Then land it,
as a `run_in_background` Bash call since its reruns take minutes and a foreground landing idles every slot,
by the repository's landing procedure (nono4u: `workspaces` "Integrate a lane", marking
`<ID>=✅ <count>` and folding `<plan>.status.md`), log `[<ID>] accept: <sentence> — <count> green, <filter>, landed <new>, covers <IDs>`, write
`<ID> · landed <new> · review <out-file>` in Now until its `review:` line is logged, and `reuse` the lane at once.
A plan whose status Rules set a token or point budget updates its Resources `Budget:` line at each hand-back — the new
`.usage` totals and report `Cost:` figures, each counted once by name — and starts no new unit once
the budget is spent (a `stop:` line); a round's plan follows "Round" step 3 instead. A sub-item
(`plan` skill "Scoring") is accepted without landing: mark its row and log its `accept:` line, without `landed`, in
integration, and, unless the budget stopped dispatch, brief the next sub-item into the same lane and branch; after the last, `land` the
item with `--message` naming it and its sub-items.

**The review**, once per item, by codex in the background, needs no lane: run
`~/.claude/skills/bees/scripts/bees-review-worktree --key <stem>/<ID> <repo> <new> codex-review -C {} …` (a skill's
repo is its `~/.config`), which reviews `git show <new>` minus `docs/plans/<plan>.*` against the
item's section over a detached worktree it removes however the review ends, at one path per `--key` so a recheck resumes its session and another plan's same item ID does not collide
([`reference/review.md`](reference/review.md) to choose or brief a reviewer); log `[<ID>] review:
<new> <clean | findings <ids> → Fixes> (<file>)`. On the tool, the context's `review` and `verdict`
record the pre-landing review. After landing, use the detached-worktree `git show <new>` procedure above to review the landed commit.

Log lines, their kinds (`accept`, `review`, `gate`, `decision`, `default`, `stop`, `escape`,
`handoff`) and the owner-event markers follow the `plan` skill "Log"; `tools/digest.sh` reads them
for the owner. **Commit cadence**: one commit per item, plan files
folded into its landing by `land`. A docs-only commit, by path, happens only when the session
stops: an owner wait, `ready` or the close. A handoff, dispatch, review line, decision, Resources
or Now/Next edit stays uncommitted in integration and rides the next commit, since a commit per
edit buries the landings in the history.

## Fixes

Each Critical or Major finding is one status-file line on the legacy route, `- [ ] <id> · <item> · <severity> ·
<reviewer's exact fix> (<review file>)`, deleted once its fix lands (on the work tool: a `fixes` line
through `work plan state put`, removed only after `work plan fix <stem> <id> --sha <sha>` records its commit); never a checklist row. Critical and Major take the next free lane before any new item, and a Critical blocks every
not-started item depending on the faulty one; a Minor runs only in an idle lane, else is routed
like any gap ("Intake"); a Nit rides with a fix unit. No exact fix: a diagnosis first.
One review's lines are one fix unit `<item>-fix<n>`: `reuse <lane> --unit <item>-fix<n> --base
<target tip> --target <target>`, `~/.claude/skills/bees/scripts/bees-brief --kind fix` (briefs
"Composing a brief"); once it hands back, codex `--kind recheck` (on the tool,
`~/.claude/skills/bees/scripts/bees-round recheck <ctx> <item>-fix<n> <sha> <ids>`) on `git diff <base>..HEAD` until every id is Fixed
([review.md "Once per unit"](reference/review.md#once-per-unit)); then land it
(nono4u: `workspaces` "Integrate a lane") with the subject `fix(<scope>): <item> <ids> — <summary>`
and no mark; a rebase conflict returns to the implementor, and its resolution diff is rechecked
before landing again; then the repository's landing-review rule (nono4u PROC-10). Legacy: log each recheck as `[<item>-fix<n>] review: <sha> recheck
<APPROVE | ids open> (<file>)`. Tool: store each pre-landing recheck artifact with `work plan work put <stem> <file>`. After a clean recheck and landing, for each resolved finding run `work plan fix <stem> <finding-id> --sha <landed-fix-sha>`, then record the landing review with `work plan review <stem> <finding-id> --sha <landed-fix-sha> --verdict <clean|findings> --file <review-artifact-name>`, then write a JSON object containing only `fixes`, with the resolved line removed and all remaining lines retained, and run `work plan state put <stem> --from <file>`. A finding closed by evidence or a reasoned disposition, changing
nothing in the reviewed artifact, is no fix unit and gets no recheck, since there is no delta to
check: delete its line and log `[<item>] decision: <id> closed — <the evidence or reason>`.

An implementation-time blocker of approved acceptance stays in its current unit: record it as
`Fixes: <blocker and correction>` and return it to that unit's implementor with its existing test
filter. This is execution state, not a review/gate fix unit: no `--kind fix`, no recheck.

## Intake

Agents report gaps and frictions — a missing capability, a confusing command, an unhelpful
error, a step that took several tries — and you file each as a finding, never only a chat line,
since an unfiled friction recurs in every session; **only you write** work state — in an unmigrated repo the status files, `docs/backlog.md` and the repo's findings file, else through `scripts/work` ("Repos on the work tool") — since two lanes appending to one table conflict. A commit deleting a backlog row names its ID, so
`git log --grep <ID>` finds where it went (nono4u's `tools/hooks/commit-msg` refuses one that does not). Route each by
[`reference/intake.md`](reference/intake.md) at its hand-back and stop; never keep an independent gap queue in a status file. A rule failure enters the backlog through `tools/rules-status.sh <area>` (nono4u): file each of its
proposals by the same table. Owner questions follow the table's active-plan/no-plan route;
only the owner starts a plan, bar an item's replan (`plan` skill "Replanning an item mid-run") and a
standing delegation in the repo's rules (nono4u's PROC-09: delegated rows count as confirmed, a plan
built from them as owner-started), which "Round" runs.
No row is ever added to a plan already past `ready` ([plan-lifecycle "Planning a plan"](reference/plan-lifecycle.md#planning-a-plan)).

## Repos on the work tool

A repo is on the tool unless `~/.claude/skills/bees/scripts/work` answers `not on the tool`; a
concern (backlog, specs, plans) is on it when `~/.claude/skills/bees/scripts/bees-route <concern>`
prints `tool`, read from the pinned stage's `work commands`. Every `work …` in this skill runs as
`~/.claude/skills/bees/scripts/work …`, from the work repo's checkout. For a concern on the tool these rules replace the
text this skill scopes to unmigrated repos — backlog writes, status and log edits, `Q<n>` owner
questions, deferral and landing — since a rule the tool enforces and a skill restates drifts:

- **Work state only through `scripts/work`**: every read and write of backlog entries, specs,
  journeys and plan state (`work plan show`, `plan log`, `plan review`, `plan defer`, `defer`,
  `land`), never a file edit or a storage path, since the tool owns the storage and refuses a
  transition whose preconditions fail. A refusal states the rule; act on its message.
- **Shape specs with the owner** on a new project or feature, and offer it unprompted when work
  first reaches an area where `work list specs --area <area>` is empty, since rules otherwise
  arrive only when a decision blocks work. Talk the feature through casually — what the owner
  does, wants and worries about, in their words — and draw the specs from that conversation, not
  from direct or multiple-choice questions, which steer the answer. Play back what you heard, ask
  a follow-up only where a rule is still unclear, and give a concrete example (a number, a screen,
  a player's move) whenever you suggest a rule. File the specs as proposals (`work file proposal
  '<json>'`), each new spec listing its journeys inline in `after.journeys` as `{title, body}`
  (an existing journey by its ID); file `journey:new:<AREA>` only for a journey of specs that
  already exist. Show them as one batch with `work proposal show-batch <ids>`, and accept on the
  owner's yes with `work proposal accept <ids> --batch <token>`; one yes creates each spec with
  its journeys.
- **Owner decisions are proposals**, in place of `Q<n>` lines and DESIGN rows. File each owner
  decision as a proposal with its home, Why and default. Write the Why in plain words and give a
  concrete example of the problem this proposal solves, so the owner can decide without following
  references. IDs can back up the explanation; they cannot replace it. Show every proposed edit together with
  `work proposal show-batch <ids>` and accept that batch on the owner's yes. Check each owner
  request against the specs it touches when it arrives, since a rule the specs contradict is
  breached by the very work it asks for: play a contradiction back once. A request in the
  owner's own words, or confirmed after that playback, already has its yes for every spec edit it
  forces — an amended statement, or a Check swapped off an entry the requested fix closes: file,
  accept and report them without asking again, since re-asking only repeats their request. When work needs a
  decision before then, run `work default use <proposal> --on <entry|stem:item> [--step <step>]`;
  use the emitted trailers when proceeding, and stop that step if the tool files an owner action or
  refuses the default. A skill-home answer is committed to the skill repo (`~/.config`) first and
  accepted with `--skill-commit <sha>`, since the tool checks that commit makes the edit.
- **Planning and landing on the tool**: update the plan with `work plan doc put <stem> --from
  <file>` and move it with `work plan stage <stem> <stage>`; record the group in item Covers, not
  `Rows:`. A plan's or entry's round runs through one context, made once by `new` and named by
  every later call, so no call repeats the repo, plan or entry, branch or out-dir; a successor
  reuses it. Its commands, in order (others: `--help`):

  ```sh
  ~/.claude/skills/bees/scripts/bees-round new <ctx> --work-repo <dir> (--plan <stem> | --entry <ID>) --branch <prefix> --out <dir>
  ~/.claude/skills/bees/scripts/bees-round start <ctx> <item> <lane>
  ~/.claude/skills/bees/scripts/bees-round review <ctx> <item> <sha>
  ~/.claude/skills/bees/scripts/bees-round verdict <ctx> <item> <tip> clean
  # Plan
  ~/.claude/skills/bees/scripts/bees-round land <ctx> <tip> <item>
  # Entry
  ~/.claude/skills/bees/scripts/bees-round land <ctx> <tip>
  ```

  Pass `--effort high` to `new` when Routing calls for high; otherwise omit it to use codex-round's
  `medium` default. The context keeps that effort for rechecks. Add `--default <commit>:<proposal>` to `verdict` when a reviewed commit relies on an
  open proposal's default, and `--check-filter <filter>` to `land` when the landing closes an
  entry a spec's Check names. `verdict` and `land` replace a typed `work plan review` or `work
  land`; then review the landing. Status-file stage moves, `Rows:` reservations and
  land-before-review are the legacy route.
- **Round** steps 2–3 select by `work overlaps`, each pair settled (`work settle`), then whole
  `work next --groups` groups in order, replacing the 15–20-row selection, and dispatch them by
  size. A group of more than five entries gets a planner, who may split it. Groups of five or
  fewer combine whole, in `next` order, into batch plans ("Small rows skip planning") of up to
  `plan_size` entries, the overflow starting the next, that you write, one item per entry with
  its Covers, since a planner and a plan's fixed cost outweigh so few fixes. A batch candidate
  holding one entry — the round's only eligible entry, or a `batch: groups <n> (1 entries)` line
  of `work next --groups` after a planner group or an overflow — gets no plan, since a plan's
  fixed cost buys nothing for one fix: run it by ID through an entry context, which runs `work
  start`, `work review` and `work land` by ID:

  ```sh
  ~/.claude/skills/bees/scripts/bees-round new <ID> --work-repo <dir> --entry <ID> --branch <prefix> --out <dir> [--repo <dir> --repo-name <name>]
  ```

  then `start`, `attach` (the bee's report, before a recheck), `review`, `verdict` and `land`,
  each by the same absolute path (`--help` gives their arguments). Done when: `work land` closed the entry. Remove each planned drop during drafting, before
  staging the plan ready, with `work plan cover <stem> <item> --remove <id>`, so approval never
  reserves it; the removal releases only this plan's reservation, and the entry is eligible for
  `work next` only if no other plan or lane holds it.

## What you say to the user

The **delta**, each fact once: a wait in one line; a report in 2–3 (unit · pts · route · who ·
outcome · commit/suite · kept or retired); a deferred `owner:` line in ≤ 6, in the question
shape (`reference/briefs.md` "Consults"), only in a pause or end report; a pause or end in ≤ 10 (changed rows, `Next`, uncommitted state).
