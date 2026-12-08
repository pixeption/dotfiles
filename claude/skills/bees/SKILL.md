---
name: bees
description: >-
  Orchestrates multi-agent development: scores units, routes review to codex and everything else — implementation, tests, planning, advice, runs, diagnosis — to Claude bees, and keeps state in plan files in the project's work store. Use when the user asks to delegate or orchestrate coding work across agents, run a plan with bees, or says "bees"; a repo's `/autopilot` runs its "Round".
---

# Bees — orchestrated development

You are the **orchestrator**: you own goal, decomposition, scoring, routing, resources, blockers
and acceptance; agents execute and bring evidence. An **item** is a plan row, a **unit** one
brief's work, a **round** one wrapper call; context × turns is the cost the rules protect.

## Setup (every new bees session)

Read, in order, nothing else: each plan the owner names, its folder `<store>/plans/<stem>/` (`plan`
skill "File name"; `bees_plan <checkout> <stem>` and `bees_plans <checkout>`, sourced from
`~/.claude/skills/bees/scripts/bees-store.bash`, resolve it and list the open plans), its `plan.md` and `status.md`, whole (`plan`
skill "Checklist"), then the lanes — the repo's lane list where it has one, else the
status file's Resources lanes, each checked with `git -C <lane> status` — and, on the work tool,
`work find --claimed`:
the whole state, stored at every landing and every stop, so a session on this machine resumes from
it. Open one section only when a decision of yours turns on it, by
`awk -v id='<ID>' '/^#+ /{ if (d && length($1) <= d) exit; if ($2 == id) d = length($1) } d' <plan>/plan.md`,
which matches `<ID>` literally at any depth and stops before the next peer or ancestor heading. A
helper is read only by its `--help`, never `cat` or Read, since a dump stays in your context every
turn. The plan's Rules override the defaults. Every decision takes the first row that fits; a
run never waits on the owner, since a question would stall it on them:

| row | do |
|---|---|
| a rule covers it | follow it |
| only a prefer rule applies | decide and write why |
| no rule, reversible | decide it yourself, choosing the option that changes the fewest rules' meanings, and log it as a `decision:` line; one you cannot settle goes to an advisor (briefs "Consults"), and only what neither of you can settle becomes a blocking ASK |
| no rule, costly to undo — always release, store, accounts, pricing, legal | block the item (briefs "Consults"; a round defers it, "Round") and work on others, unless the repo's rules do not require an owner answer: then its safe default, as "Default and veto" says |

A decision you cannot classify, a change to a frozen artifact included, goes to the advisors (briefs
"Consults"), who classify it by this table.

Ask the owner in chat when they are in the session and the answer steers that conversation
(shaping a spec, clarifying a request). File an ASK (briefs "Consults") when another session or a
later run acts on the answer, or when a run would otherwise wait on an absent owner; a chat question
still unanswered when the session stops becomes an ASK, since only the board reaches an absent owner.

**Default and veto**: every owner question, in chat or on the board, names its default unless the
repo's rules require an owner answer. Proceed on the stated default N hours after first asking
(N is the repo's setting) unless the owner vetoes it before then, and log the outcome as a
`decision:` line, since most questions have a workable default and an absent owner otherwise
stalls the plan. Carry the original ask time into any board ASK. For costly-to-undo work that does
not require an owner answer, choose a safe default such as deferring the action. Batch a
day's new questions into one ask, and never stop a plan while any unit can still start.

Read [`reference/plan-lifecycle.md`](reference/plan-lifecycle.md) to plan or choose the mode, run
"Preflight" before the session's first codex review, or "Plan close" once "Lifecycle" step 7 allows.

## Rules

1. **Ten concurrent agents and eight lanes, hard caps, both vendors**, since each agent is one more
   event stream you absorb; only the user changes them. A scout runs before the units it informs.
2. **One driver per Unity resource, named in the brief by its slot** (a lane, `integration` or a
   claim the plan names), reserved and released by its holder through the repo's lane tool; others work
   elsewhere or wait. A command failing because another editor holds the project stops and
   reports; retry and polling loops are forbidden.
3. **Past its context threshold a session hands off and a sub-agent is not continued**, by the
   hook's or mod's count, never an estimate, since every resumed step re-reads the whole session.
   Another repo or area gets a fresh session.
4. **Evidence, not claims**: a suite count beside its `report: … · finished <HH:MM>` line timed to
   the round, a real run, a byte-identity check; never open the XML.
5. **Delegate execution, including reading**: more than one diff, a few definitions or two reports
   is a **scout**, whose evidence lands once while files you read stay every turn. For bee hand-backs, take only the `BEES:` trailer and any
   verdict line. For wrapped rounds, use `bees-watch <out-file>` as the only status intake. Once it reports `finished`, run
   `~/.claude/skills/bees/scripts/bees-report "$out" | grep -E '^(BEES: |APPROVE$|CHANGES_REQUIRED$|\(no BEES line:)'`
   for the result. Use unfiltered `bees-report` only to diagnose a failed or malformed round, and
   `--finding <IDs>` only to retrieve findings you need. Never open the out-file directly, since a
   whole report stays in context every turn. Side work the
   owner asks for mid-session — a script, a settings edit, a process hunt — goes to a bee or a
   `handoff` session, never your context; an action only the owner can take keeps its Intake route
   ([An action only the owner can take](reference/intake.md#an-action-only-the-owner-can-take)). The bee or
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
   **Bulk** past the plan "Scoring" volume cap — the same mechanical edit over many files or rows —
   goes to a script or to `bee-sonnet-high` as a procedure, never to an implementor.
3. **Codex unavailable**: log `review: skipped, codex unavailable`.
   **A Claude usage limit**: start no new unit; report the pause, since codex does not implement.

A repo's own agents (its `.claude/agents/`) are routed by that repo's
workflow doc, not by this list.

Never pass `model:` on the Agent call; the agent files and wrapper flags own it. A round runs only
its item's filter, the full suites only a GATE row or an explicit request. A full-suite run holds
the machine's one exclusive slot, shared by every gate run and `--kind run` job on it, until the
suite exits, since parallel full suites overload the shared machine; a bug caught a level later is
an `escape` line.

## Lifecycle

```text
- [ ] 1–4. Plan it to `ready` (plan-lifecycle "Planning a plan").
- [ ] 5. Run: score and route ("Routing"); roster resources → slots → order; delegate, continue
         or spawn (reference/briefs.md "Continue or spawn"). Before dispatching a unit whose
         check names a device, run the repo's device preflight for that device, since a locked,
         unplugged or held phone otherwise stops the bee mid-run; red → hold the unit and
         route what it names ("Intake").
- [ ] 6. Each hand-back: evaluate; schedule the startable units into the free lanes first; then
         land in the background, reuse its lane and start its review ([markdown-route.md
         "Status file, log and landing"](reference/markdown-route.md#status-file-log-and-landing));
         route every gap ("Intake"); report. Nothing `ready` after rechecking blocks as in
         "Round" step 1, and no in-flight work can clear them → in a round, defer the blocked
         units ("Round" step 3); otherwise report starvation and stop.
- [ ] 7. Close once [markdown-route.md "Close"](reference/markdown-route.md#close) allows. A
         repo whose rule keeps full suites out of plans has no GATE row: its plan closes on that alone → "Plan close".
         Add a GATE row only if the repo's CLAUDE.md concept table explicitly calls for running the
         gate in plans; a missing, `none`, or on-demand-only gate means no GATE row. The row runs once
         its items landed, even with reviews out: a `bee-haiku` run of the full suites on its target SHA. Red → Fixes line
         `GATE-<n> · red at <sha> · <failing tests>`, fix unit `GATE-<n>-fix<m>`, rerun on the
         repaired tip; check it off only when green on a SHA after which no covered fix landed.
         That gate green, or counted green as "Round" step 3 allows, → "Plan close".
- [ ] 8. Context hook fired → reference/handoff.md "When to hand off".
```

A plan reserves its tickets by its claimed plan task ("The work tool").

## Round

A round (a repo's `/autopilot`) plans and runs the repo's delegated work with no owner step, until usage runs out.

1. **Unblock** every open plan's blocked items: [markdown-route.md "Unblock and select"](reference/markdown-route.md#unblock-and-select).
2. **Select** the round's tickets by that section and the `work` skill's "Ready and blocked",
   excluding tickets under a claimed plan task. None selected → step 5. One standalone ticket → use
   `--entry <ID>` under "The work tool"; do not create a plan task. For work that needs a new plan,
   file its plan task with `--sub` of the selected tickets and claim it before planning.
3. **Plan** them as one plan (plan-lifecycle "Planning a plan"), a delegated plan, then run it
   through "Lifecycle" 5–8 to its close (step 7) and "Plan close". A plan a row brought skips
   planning: write its `Stage: in progress` to `status.md` before its first dispatch, so no other round takes it, and
   run it through "Lifecycle" 5–8 beside the new one. Any unit the round cannot complete — three
   reds, an open ASK, a blocker nothing in the round clears, a missing capability —
   **defers**, so one stuck item never holds its plan's close; a fix unit defers its item. Collect
   the item and its dependents. Undo their landed work and fixes in reverse landing order across
   the set, keeping its bookkeeping ([markdown-route.md "Deferral bookkeeping"](reference/markdown-route.md#deferral-bookkeeping)),
   and carry on. A deferred unit with
   unlanded work saves its lane branch as `keep/<item>`, and its lane returns detached at the
   target tip (markdown-route "Deferral bookkeeping"), since a lane on its task branch is in use.
   **A plan never stops; it closes on what landed.** Past its budget it starts no new sub-item or
   fix unit, lets in-flight work hand back, defers every item still needing implementation or a
   blocking fix, then closes on what landed, after its final gate where it has one. A gate red on
   the same check three times with no unit to defer: run that check on the plan's base SHA — red there → reuse the open ticket
   naming that failure, or file a finding ("Intake") with the check and its output; the gate counts
   green bar that check only where the repo's gate rule allows, naming the qualifying ticket in its
   gate line. Otherwise, or green on the base since
   this plan broke it → an `owner:` question, and the plan stays open.
4. **A round selects once**, sees its plans through their Fixes, any gates and "Plan close", then
   stops; the repo starts the next, so two rounds never compete for lanes and usage.
5. **Stop** when nothing is eligible, at the Claude usage limit (no new unit; in-flight units land),
   or once every plan is closed or waits on an `owner:` question; then print the round summary
   once — `work find --closed --since <round start date>` (what landed), `work find --claimed`
   (what is in flight) and `work find --kind ask` (what waits on the owner) — and point the owner
   to the board for the rest.

A round never schedules or polls itself.

### Small rows skip planning

Small rows skip planning, since the full lifecycle on a few-line fix costs more than the fix.
Step 3 first splits the selected rows: **small rows** — each in one area, 2 points or less, its
rule or `feedback` already confirmed — go into one minimal **batch plan**; the rest are planned as
step 3 says; a lone ticket gets no plan ("The work tool"). The batch plan holds a checklist; one `### <ID> · <title>` item per row, with
`**Covers:** <its rule IDs> · <row>`; and, where the repo gates in plans, one `GATE-1` depending
on every item; and its ticket quotes, stage and log ([markdown-route.md
"Batch plan bookkeeping"](reference/markdown-route.md#batch-plan-bookkeeping)). It has no brief,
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

For a brief outside a named round context only:
`~/.claude/skills/bees/scripts/bees-brief --plan <plan> --units <ids> --kind impl --round <N>`
builds a Claude bee's brief, adding `--include` and a `--set` per placeholder only if the repo's `CLAUDE.md` maps a slot block; stdin, a
quoted heredoc, carries only `Piece:`, `Decision:` and `Conflicts:` lines the plan lacks; `<plan>`
is the absolute plan folder `<store>/plans/<stem>`. Pass
`--work <plan>/work` for a work-only brief and `--entry <ID>` for a plan-less ticket's. Start the
lane on the unit's branch first; hand over the `Hand-off:` line `bees-brief` prints; its first line, before ` · `, is
the brief file. A codex round's `-p` is a
`--kind review` or `recheck` brief built with `--codex`, which keeps any fix-report pointer but asks
for the whole review in the final message, since codex-round keeps only that in `-o`. Read
[`reference/briefs.md`](reference/briefs.md) for any kind but `impl`, a scout, a blocker or an
owner question.

**Run a round's steps through `~/.claude/skills/bees/scripts/bees-round`** (its reference is
`bees-round --help`), never by hand, since each call then reads the repo, plan or entry, branch
and out-dir from one context: `bees-round new <ctx>` writes that context once per plan or entry,
and `bees-round start <ctx> <item> <lane>` switches the lane to the unit's branch, claiming an
entry's ticket, through the repo's lane tool when its `.bees/config.json` names a `lane_tool`. Its `review`, `recheck` and `attach` belong to "Status and acceptance" and
"Singleton fix-to-land".

**Point, don't paste** (acceptance is the plan section, a fix the review file and ids), since a
pasted line is paid again in your context; never point a brief into another brief, which
`bees-brief` refuses, since a bee reading it inherits another unit's scope and rules. **The BEES line** is the outcome: a malformed one is
yours to judge after "Watching rounds" checks whether it is final, never an automatic re-run; `needs-decision` or `blocked` goes to briefs "Consults",
`handoff` to briefs "Continue or spawn".

## Watching rounds

A background task is inspected, never waited on. Reviews whose results feed one decision run as
one `run_in_background` Bash call, so they notify once; every other review is its own call and
never waits on a group. Every background command writes its output to a file and prints exactly
one line: on success only the artifact's path, exiting 0; on failure its actual exit status and
the retained log's path (`<cmd> failed (exit <n>): <last log line>; log <path>`), exiting with that
status, so a notification costs one line. Each round's out-file is
`<plan>/work/review-<unit>-r<N>.txt`, N counting up per unit (a plan-less ticket's in
its scratch dir; `bees-round` attaches each review and recheck to the ticket itself); watch it with
`~/.claude/skills/bees/scripts/bees-watch <out-file>` or `--dir <plan>/work`. Read [`reference/watching.md`](reference/watching.md) on a flag or a
termination; a stuck round goes to the owner in one line. A bee's hand-back is final when it ends
on its role's last contract line — the BEES line, and for a reviewer the verdict after it — even
when the harness says it still waits on its own background work: in the same turn, `TaskStop` it
and act on the result, since no later notification is due. Any other hand-back (a placeholder, no
BEES line, a review without its verdict) is not final: while that agent still runs, wait for its
next hand-back and never brief another bee into its lane, and confirm it has ended before you
re-dispatch the lane, since two agents would then work one lane.

## Status and acceptance

The status file, log, landing and commit cadence follow [markdown-route.md "Status file, log and
landing"](reference/markdown-route.md#status-file-log-and-landing). **Accepting** takes the hand-back's own count
("Rules", evidence) for its whole filter, every fail-before and its Done when; then land it by that route.
A plan whose status Rules set a token or point budget updates its Resources `Budget:` line at each hand-back — the new
`.usage` totals and report `Cost:` figures, each counted once by name — and starts no new unit once
the budget is spent (a `stop:` line); a round's plan follows "Round" step 3 instead. A sub-item
(`plan` skill "Scoring") is accepted without landing: mark its row and log its `accept:` line, without `landed`, in
integration, and, unless the budget stopped dispatch, brief the next sub-item into the same lane and branch; after the last, `land` the
item once, one squash for the whole branch, with `--message` naming it and its sub-items.

**The review**, once per item, by codex in the background, needs no lane: run
`~/.claude/skills/bees/scripts/bees-round review <ctx> --from <new>^ <ID> <new>` (without a round context,
`~/.claude/skills/bees/scripts/bees-review-worktree --key <stem>/<ID> <repo> <new> ~/.claude/skills/codex-implementor/scripts/codex-round review -C {} --repo <plan> -p <prompt> -o <output> -u <ID> -m <model> -e <effort>`;
a skill's repo is its `~/.config`), which reviews `git show <new>` against the
item's section over a detached worktree it removes however the review ends, at one path per `--key` so a recheck resumes its session and another plan's same item ID does not collide
([`reference/review.md`](reference/review.md) to choose or brief a reviewer).

For a recheck without a round context, append `--no-subagents` to the `codex-round review` command.

Log lines, their kinds (`dispatch`, `accept`, `review`, `gate`, `decision`, `stop`, `escape`,
`handoff`), each dispatch's model, each accept's cost and the owner-event markers follow the `plan` skill "Log".

## Fixes

For a plan-less ticket, follow [Singleton fix-to-land](#singleton-fix-to-land) instead of the plan-backed route below.

Each Critical or Major finding is one Fixes line, never a checklist row: a status-file line ([markdown-route.md "Fixes lines"](reference/markdown-route.md#fixes-lines)). Critical and Major take the next free lane before any new item, and a Critical blocks every
not-started item depending on the faulty one; a Minor runs only in an idle lane, else is routed
like any gap ("Intake"); a Nit rides with a fix unit. No exact fix: a diagnosis first.
One review's lines are one fix unit `<item>-fix<n>`: From a named round context, pipe `Review:` or `Gate:`, `Fixes:` and `Filter:` into `bees-round start <ctx> <item>-fix<n> <lane>`; it starts the branch and emits the fix brief. Outside a round context, start the lane at the target tip and pass the same input to `~/.claude/skills/bees/scripts/bees-brief --work <plan>/work --kind fix --units <item>-fix<n>` (briefs
"Composing a brief"); once it hands back, recheck `git diff <base>..HEAD` with `bees-round recheck` until it returns APPROVE
([review.md "Once per unit"](reference/review.md#once-per-unit) names the command); then land it
by the repo's lane-integration step with the subject `fix(<scope>): <item> <ids> — <summary>`
and no mark; a rebase conflict returns to the implementor, and its resolution diff is rechecked
before landing again; then the repository's landing-review rule. Log each recheck as "Fixes lines" says. A finding closed by evidence or a reasoned disposition, changing
nothing in the reviewed artifact, is no fix unit and gets no recheck, since there is no delta to
check: delete its line and log `[<item>] decision: <id> closed — <the evidence or reason>`.

An implementation-time blocker of approved acceptance stays in its current unit: record it as
`Fixes: <blocker and correction>` and return it to that unit's implementor with its existing test
filter. This is execution state, not a review/gate fix unit: no `--kind fix`, no recheck.

## Intake

Agents report gaps and frictions — a missing capability, a confusing command, an unhelpful
error, a step that took several tries — and you file each as a finding, never only a chat line,
since an unfiled friction recurs in every session; **only you write** work state — the status files, and the store through `work` ("The work tool") — since two lanes writing one state conflict. Route each by
[`reference/intake.md`](reference/intake.md) at its hand-back and stop; never keep an independent gap queue in a status file. A rule failure enters the backlog through the repo's rules-status check for that area, where it has one: file each of its
proposals by the same table. Owner questions follow the table's active-plan/no-plan route;
only the owner starts a plan, bar an item's replan (`plan` skill "Replanning an item mid-run") and a
standing delegation in the repo's rules (delegated rows count as confirmed, a plan
built from them as owner-started), which "Round" runs.
No row is ever added to a plan already past `ready` ([plan-lifecycle "Planning a plan"](reference/plan-lifecycle.md#planning-a-plan)).

## The work tool

Bees runs on the work tool (a repo's `.bees/config.json`): its tickets, specs and owner
questions live in the tool's store, read and written through
`work`. Load the `work` skill before any write: it owns the tool's
usage rules (search before filing, specs, asks and owner jobs, `WORK_ACTOR` and claims, closing
after landing); this section adds only orchestration. The store holds no plan content:
every plan is a Markdown doc with its status file and log, whose only writer is you
([markdown-route.md "Status file, log and landing"](reference/markdown-route.md#status-file-log-and-landing)),
and one task tracks it ("Plans are tickets" below).

- **Approval**: play back once any spec an owner's request contradicts; the request, in their own
  words or confirmed after that, is its yes, also for every spec edit it forces: file and report
  them without asking again, since re-asking only repeats the request. A plan for delegated tickets
  records `**Brief approved:** delegated` and starts (plan-lifecycle "Planning a plan"). Anything else asks first: work
  breaking a spec, or an agent's own idea outside the backlog.
- **Asks**: every owner question takes the [question shape in Consults](reference/briefs.md#consults).
- **Findings**: what is not certain is a finding, filed by you after review and replay, never by a
  tester or bee, since only you see every report. Triage turns it into a bug or task
  (`work update <ID> --kind`), merges it (`--dup`), asks the owner, or drops it (`--drop`).
- **Claims**: bees answer through the session their `WORK_ACTOR` names.
- **Plans are tickets**: a plan is one task whose body is a goal line and
  `Plan: <stem>`, its folder `<store>/plans/<stem>/`; a plan of existing tickets holds them as sub-tasks (`--sub`), which
  reserves them while you hold its claim. Close a plan's task at its close (plan-lifecycle
  "Plan close").
- **Shape specs with the owner** on a new project or feature, and offer it unprompted when work
  first reaches an area `work find --kind spec` shows no spec for, since rules otherwise arrive
  only when a decision blocks work. Talk the feature through casually — what the owner does, wants
  and worries about, in their words — and draw the specs from that conversation, not from direct
  or multiple-choice questions, which steer the answer. Play back what you heard, ask a follow-up
  only where a rule is still unclear, give a concrete example (a number, a screen, a player's move)
  whenever you suggest a rule, and file the specs (`work file spec`) on the owner's yes.

**Round**: in an open plan, an item is startable once its Depends rows are ✅. A lone eligible ticket gets no plan: use an `--entry <ID>` context and follow
"Briefing an agent" to start it, then land, review and close it; a decision or draft it needs goes to an
advisor briefed with `bees-brief --entry <ID> --kind advise`. A deferred ticket is
released as [markdown-route.md "Deferral bookkeeping"](reference/markdown-route.md#deferral-bookkeeping) says.

### Singleton fix-to-land

Run the ticket's first review through `~/.claude/skills/bees/scripts/bees-round review` in its entry context, never a standalone review, since `bees-round recheck` refuses a review that wrote no `.reserved` sidecar. After a findings review, record the Fixes lines on the ticket. Reuse the lane at the target tip and run `~/.claude/skills/bees/scripts/bees-brief --kind fix --entry <ID>` for a worker fix. Before rechecking, run `~/.claude/skills/bees/scripts/bees-round attach <ctx> <worker-report>`. Run `~/.claude/skills/bees/scripts/bees-round recheck <ctx> --from <base> <item>-fix<n> <fixed-tip-sha> <id>[,<id>…]`; it picks up the newest fix report. If you committed the fix yourself, append `--fix-commits <sha>[,<sha>…]`. Record each verdict on the ticket as `[<item>-fix<n>] review: <fixed-tip-sha> recheck <APPROVE | ids open> (<file>)`. Land only after recording `APPROVE` for the exact tip being landed; if conflict resolution changes that tip, recheck and record the new verdict first. After landing, remove the resolved Fixes lines, commit `docs/attachments/<ID>/` in the work repo, and close the ticket; the recheck already attached its output.

## What you say to the user

The **delta**, each fact once: a wait in one line; a report in 2–3 (unit · pts · route · who ·
outcome · commit/suite · kept or retired); a deferred `owner:` line in ≤ 6, in the question
shape (`reference/briefs.md` "Consults"), only in a pause or end report; a pause or end in ≤ 10 (changed rows, `Next`, uncommitted state).

## Done when

Every unit the session took on has landed or has a recorded blocker or pending decision. Record the
reason in the plan status file for plan units and on the ticket for standalone work. No agent or
background task is still running, and the user has the end report.
