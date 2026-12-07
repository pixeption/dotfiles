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

Read, in order, nothing else: each plan the owner names and its `<plan>.status.md`, whole (`plan`
skill "Checklist"), then the lanes — `tools/workspace.sh list` where the repo has it, else the
status file's Resources lanes, each checked with `git -C <lane> status` — and, on the work tool,
`work find --claimed`:
the whole state, committed or stored at every landing and every stop, so any machine resumes from
it. Open one section only when a decision of yours turns on it, by
`awk -v id='<ID>' '/^#+ /{ if (d && length($1) <= d) exit; if ($2 == id) d = length($1) } d' <plan>.md`,
which matches `<ID>` literally at any depth and stops before the next peer or ancestor heading. A
helper is read only by its `--help`, never `cat` or Read, since a dump stays in your context every
turn. The plan's Rules override the defaults. Every decision takes the first row that fits; a
run never waits on the owner, since a question would stall it on them:

| row | do |
|---|---|
| a rule covers it | follow it |
| only a prefer rule applies | decide and write why |
| no rule, reversible | decide it yourself, choosing the option that changes the fewest rules' meanings, and log it as a `decision:` line; one you cannot settle goes to an advisor (briefs "Consults"), and only what neither of you can settle becomes a blocking ASK |
| no rule, costly to undo — always release, store, accounts, pricing, legal | block the item (briefs "Consults"; a round defers it, "Round") and work on others |

A decision you cannot classify, a change to a frozen artifact included, goes to the advisors (briefs
"Consults"), who classify it by this table.

Ask the owner in chat when they are in the session and the answer steers that conversation
(shaping a spec, clarifying a request). File an ASK (briefs "Consults") when another session or a
later run acts on the answer, or when a run would otherwise wait on an absent owner; a chat question
still unanswered when the session stops becomes an ASK, since only the board reaches an absent owner.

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
         land in the background, reuse its lane and start its review ([markdown-route.md
         "Status file, log and landing"](reference/markdown-route.md#status-file-log-and-landing));
         route every gap ("Intake"); report. Nothing `ready` after rechecking blocks as in
         "Round" step 2, and no in-flight work can clear them → in a round, defer the blocked
         units ("Round" step 3); otherwise report starvation and stop.
- [ ] 7. Close once [markdown-route.md "Close"](reference/markdown-route.md#close) allows. A
         repo whose gate rule keeps its gate out of plans (nono4u PROC-11) has no GATE row: its plan closes on that alone → "Plan close".
         A repo holding `tools/gate.sh` adds a GATE row, run once its items landed, even with
         reviews out: a `bee-haiku` run of the full suites on its target SHA. Red → Fixes line
         `GATE-<n> · red at <sha> · <failing tests>`, fix unit `GATE-<n>-fix<m>`, rerun on the
         repaired tip; check it off only when green on a SHA after which no covered fix landed.
         That gate green, or counted green as "Round" step 3 allows, → "Plan close".
- [ ] 8. Context hook fired → reference/handoff.md "When to hand off".
```

A plan reserves its work by its plan task on the work tool ("The work tool"), else by its
[Rows line](reference/markdown-route.md#rows-line).

## Round

A round (a repo's `/autopilot`) plans and runs the repo's delegated work with no owner step, until usage runs out. On the tool,
"The work tool" replaces its sort, selection and backlog deferral; off it, each step names its
procedure in [`reference/markdown-route.md`](reference/markdown-route.md):

1. **Sort** every `unsorted` backlog row: [markdown-route.md "Sort"](reference/markdown-route.md#sort).
2. **Unblock, then select**: [markdown-route.md "Unblock and select"](reference/markdown-route.md#unblock-and-select).
   None selected → step 5.
3. **Plan** them as one plan (plan-lifecycle "Planning a plan"), a delegated plan, then run it
   through "Lifecycle" 5–8 to its close (step 7) and "Plan close". A plan a row brought skips
   planning: commit its `Stage: in progress` before its first dispatch, so no other round takes it, and
   run it through "Lifecycle" 5–8 beside the new one. Any unit the round cannot complete — three
   reds, an open ASK, a blocker nothing in the round clears, a missing capability —
   **defers**, so one stuck item never holds its plan's close; a fix unit defers its item. Collect
   the item and its dependents. Undo their landed work and fixes in reverse landing order across
   the set, keeping its bookkeeping ([markdown-route.md "Deferral bookkeeping"](reference/markdown-route.md#deferral-bookkeeping)),
   and carry on. A deferred unit with
   unlanded work saves its lane branch as `keep/<item>` and its lane is parked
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

### Small rows skip planning

Small rows skip planning, since the full lifecycle on a few-line fix costs more than the fix.
Step 3 first splits the selected rows: **small rows** — each in one area, 2 points or less, its
rule or `feedback` already confirmed — go into one minimal **batch plan**; the rest are planned as
step 3 says; on the work tool, a lone ticket gets no plan ("The work tool"). The batch plan holds a checklist; one `### <ID> · <title>` item per row, with
`**Covers:** <its rule IDs> · <row>`; and, where the repo gates in plans, one `GATE-1` depending
on every item; and its row quotes, stage and log, off the tool also its `Rows:` line ([markdown-route.md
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
`~/.claude/skills/bees/scripts/bees-brief --plan <plan>.md --units <ids> --kind impl --round <N>`
builds a Claude bee's brief, `--include`-ing the slot block (nono4u
`.claude/skills/workspaces/templates/lane-brief.txt`) with a `--set` per placeholder; stdin, a
quoted heredoc, carries only `Piece:`, `Decision:` and `Conflicts:` lines the plan lacks. Pass
`--work <plan>.work` for a work-only brief and `--entry <ID>` for a plan-less ticket's. `reuse` the
lane first; hand over the `Hand-off:` line `bees-brief` prints; its first line, before ` · `, is
the brief file. A codex round's `-p` is a
`--kind review` or `recheck` brief built with `--codex`, which keeps any fix-report pointer but asks
for the whole review in the final message, since codex-round keeps only that in `-o`. Read
[`reference/briefs.md`](reference/briefs.md) for any kind but `impl`, a scout, a blocker or an
owner question.

**Run a round's steps through `~/.claude/skills/bees/scripts/bees-round`** (its reference is
`bees-round --help`), never by hand, since each call then reads the repo, plan or entry, branch
and out-dir from one context: `bees-round new <ctx>` writes that context once per plan or entry,
and `bees-round start <ctx> <item> <lane>` switches the lane to the unit's branch, claiming an
entry's ticket. Its `review`, `recheck` and `attach` belong to "Status and acceptance" and
"Singleton fix-to-land".

**Point, don't paste** (acceptance is the plan section, a fix the review file and ids), since a
pasted line is paid again in your context. **The BEES line** is the outcome: a malformed one is
yours to judge after "Watching rounds" checks whether it is final, never an automatic re-run; `needs-decision` or `blocked` goes to briefs "Consults",
`handoff` to briefs "Continue or spawn".

## Watching rounds

A background task is inspected, never waited on. Reviews whose results feed one decision run as
one `run_in_background` Bash call, so they notify once; every other review is its own call and
never waits on a group. Every background command writes its output to a file and prints exactly
one line: on success only the artifact's path, exiting 0; on failure its actual exit status and
the retained log's path (`<cmd> failed (exit <n>): <last log line>; log <path>`), exiting with that
status, so a notification costs one line. Each round's out-file is
`docs/plans/<plan>.work/review-<unit>-r<N>.txt`, N counting up per unit (a plan-less ticket's in
its scratch dir, attached to the ticket with `work attach` once read); watch it with
`~/.claude/skills/bees/scripts/bees-watch <out-file>` or `--dir <plan>.work`. Read [`reference/watching.md`](reference/watching.md) on a flag or a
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
item with `--message` naming it and its sub-items.

**The review**, once per item, by codex in the background, needs no lane: run
`~/.claude/skills/bees/scripts/bees-round review <ctx> --from <new>^ <ID> <new>` (without a round context,
`~/.claude/skills/bees/scripts/bees-review-worktree --key <stem>/<ID> <repo> <new> ~/.claude/skills/codex-implementor/scripts/codex-round review -C {} -p <prompt> -o <output> -u <ID> -m <model> -e <effort>`;
a skill's repo is its `~/.config`), which reviews `git show <new>` minus `docs/plans/<plan>.*` against the
item's section over a detached worktree it removes however the review ends, at one path per `--key` so a recheck resumes its session and another plan's same item ID does not collide
([`reference/review.md`](reference/review.md) to choose or brief a reviewer).

For a recheck without a round context, append `--no-subagents` to the `codex-round review` command.

Log lines, their kinds (`accept`, `review`, `gate`, `decision`, `stop`, `escape`,
`handoff`) and the owner-event markers follow the `plan` skill "Log"; `tools/digest.sh` reads them
for the owner.

## Fixes

For a plan-less ticket, follow [Singleton fix-to-land](#singleton-fix-to-land) instead of the plan-backed route below.

Each Critical or Major finding is one Fixes line, never a checklist row: a status-file line ([markdown-route.md "Fixes lines"](reference/markdown-route.md#fixes-lines)). Critical and Major take the next free lane before any new item, and a Critical blocks every
not-started item depending on the faulty one; a Minor runs only in an idle lane, else is routed
like any gap ("Intake"); a Nit rides with a fix unit. No exact fix: a diagnosis first.
One review's lines are one fix unit `<item>-fix<n>`: `reuse <lane> --unit <item>-fix<n> --base
<target tip> --target <target>`, `~/.claude/skills/bees/scripts/bees-brief --kind fix` with `--work <plan>.work` (briefs
"Composing a brief"); once it hands back, recheck `git diff <base>..HEAD` with `bees-round recheck` until it returns APPROVE
([review.md "Once per unit"](reference/review.md#once-per-unit) names the command); then land it
(nono4u: `workspaces` "Integrate a lane") with the subject `fix(<scope>): <item> <ids> — <summary>`
and no mark; a rebase conflict returns to the implementor, and its resolution diff is rechecked
before landing again; then the repository's landing-review rule (nono4u PROC-10). Log each recheck as "Fixes lines" says. A finding closed by evidence or a reasoned disposition, changing
nothing in the reviewed artifact, is no fix unit and gets no recheck, since there is no delta to
check: delete its line and log `[<item>] decision: <id> closed — <the evidence or reason>`.

An implementation-time blocker of approved acceptance stays in its current unit: record it as
`Fixes: <blocker and correction>` and return it to that unit's implementor with its existing test
filter. This is execution state, not a review/gate fix unit: no `--kind fix`, no recheck.

## Intake

Agents report gaps and frictions — a missing capability, a confusing command, an unhelpful
error, a step that took several tries — and you file each as a finding, never only a chat line,
since an unfiled friction recurs in every session; **only you write** work state — the status files, and the backlog through `~/.claude/skills/bees/scripts/work` on the work tool ("The work tool"), else `docs/backlog.md` and the repo's findings file — since two lanes appending to one table conflict. A commit deleting a backlog row names its ID, so
`git log --grep <ID>` finds where it went (nono4u's `tools/hooks/commit-msg` refuses one that does not). Route each by
[`reference/intake.md`](reference/intake.md) at its hand-back and stop; never keep an independent gap queue in a status file. A rule failure enters the backlog through `tools/rules-status.sh <area>` (nono4u): file each of its
proposals by the same table. Owner questions follow the table's active-plan/no-plan route;
only the owner starts a plan, bar an item's replan (`plan` skill "Replanning an item mid-run") and a
standing delegation in the repo's rules (nono4u's PROC-09: delegated rows count as confirmed, a plan
built from them as owner-started), which "Round" runs.
No row is ever added to a plan already past `ready` ([plan-lifecycle "Planning a plan"](reference/plan-lifecycle.md#planning-a-plan)).

## The work tool

A repo is on the work tool when it holds `.bees/config.json`: its tickets (tasks, bugs, findings),
specs and owner questions live in the tool's store, read and written only through
`~/.claude/skills/bees/scripts/work` (`work help` lists every command), never a file, since every
lane sees each write at once. Off the tool the backlog is Markdown
([`reference/markdown-route.md`](reference/markdown-route.md)). The tool has no plans: every plan
is a Markdown doc with its status file and log, whose only writer is you
([markdown-route.md "Status file, log and landing"](reference/markdown-route.md#status-file-log-and-landing)).
The tool refuses only what would corrupt its data and warns on the rest, so these rules are yours:

- **Search before filing**: `work find <regex>` first, and merge a duplicate the filing echo shows
  with `work close <dup> --dup <kept>`, since two tickets split one problem's evidence.
- **Link specs**: file with `--link` every spec a ticket touches (and any related ticket), since the echo and
  "linked from" read them. Read the specs the echo shows: work contradicting one, or that no spec
  covers, asks the owner. After changing a spec, `work find` what links it.
- **A spec's statement is a bullet list**, one rule per line (`- …`), each a plain sentence of what
  is true now, since a paragraph of rules is unreadable on the board; a change rewrites its line.
- **Batch a ticket's questions**: `work file ask "<decision>" --for <ID> --questions …` batches
  all known questions for `<ID>` in one ASK using the [question shape in Consults](reference/briefs.md#consults).
  If a distinct question arises while that ASK is open, file
  another ASK for the same ticket; reuse a matching open question. An active plan asks for its
  plan task. Filing it blocks `<ID>`, so it leaves Ready until the last answer; an answer the
  owner gives in chat is recorded with `work reply <ASK-ID> … --owner`. An answer that binds later
  work becomes a spec (`work file spec`, `work update`).
- **Approval**: play back once any spec an owner's request contradicts; the request, in their own
  words or confirmed after that, is its yes, also for every spec edit it forces: file and report
  them without asking again, since re-asking only repeats the request. A plan for delegated tickets
  records `**Brief approved:** delegated` and starts (plan-lifecycle "Planning a plan"). Anything else asks first: work
  breaking a spec, or an agent's own idea outside the backlog.
- **Owner jobs**: a job only the owner can do is a task plus an ASK for it,
  `work file ask "<job>" --for <ID> --questions …`, whose question asks them to do it (done, or
  drop it), so it shows in the board's Owner lane.
- **Findings**: what is not certain is a finding, filed by you after review and replay, never by a
  tester or bee, since only you see every report. Triage turns it into a bug or task
  (`work update <ID> --kind`), merges it (`--dup`), asks the owner, or drops it (`--drop`).
- **Claims**: every writer sets `WORK_ACTOR` to its session's name, the one `ListAgents` gives it,
  then its model or, for a bee, its lane (`bees-work-d2/opus`, `bees-work-d2/lane-2`), since a
  claim then names the session to message about the ticket, and bees answer through that
  session. It claims with a note on what it does and updates it (`work update <ID> --note`) as it goes.
  A claim the board shows red may be forgotten. Release it only after confirming its lane no longer
  exists: use `tools/workspace.sh list` where available, otherwise run `git worktree list --porcelain`
  in the claim's repository. If you cannot identify the claim's lane, leave the claim in place, since
  a live lane may still be working.
- **Plans are tickets**: a plan is one task whose body is a goal line and
  `Plan: docs/plans/<stem>.md`; a plan of existing tickets holds them as sub-tasks (`--sub`), which
  reserves them while you hold its claim.
- **Close after landing**: close each ticket yourself (`work close <ID>`) once its work has landed,
  and a plan's task at its close (plan-lifecycle "Plan close"), since the tool closes nothing itself.
- **Shape specs with the owner** on a new project or feature, and offer it unprompted when work
  first reaches an area `work find --kind spec` shows no spec for, since rules otherwise arrive
  only when a decision blocks work. Talk the feature through casually — what the owner does, wants
  and worries about, in their words — and draw the specs from that conversation, not from direct
  or multiple-choice questions, which steer the answer. Play back what you heard, ask a follow-up
  only where a rule is still unclear, give a concrete example (a number, a screen, a player's move)
  whenever you suggest a rule, and file the specs (`work file spec`) on the owner's yes.

**Round** on the tool: no sort step, since an unsorted report is a finding triaged as above. Select
from `work find --ready`, in its order (the config's priority field), the tickets under no claimed
plan task, as many as [markdown-route.md "Unblock and select"](reference/markdown-route.md#unblock-and-select)
says, with its scout check (one already done → `work close <ID> --drop "done in <sha>"`); a ticket
whose question is open, or deferred, is off that list until answered or undeferred. In an open plan,
an item is startable once its Depends rows are ✅. File the round's plan task with `--sub` of the
selection and claim it before planning. A lone eligible ticket gets no plan: use an `--entry <ID>` context and follow
"Briefing an agent" to start it, then land, review and close it; a decision or draft it needs goes to an
advisor briefed with `bees-brief --entry <ID> --kind advise`. A deferred ticket is
`work release <ID> --defer "<what landed, the blocker, its keep/ branch>"`, the plan files kept as
markdown-route.md "Deferral bookkeeping" says.

### Singleton fix-to-land

After a findings review, record the Fixes lines on the ticket. Reuse the lane at the target tip and run `~/.claude/skills/bees/scripts/bees-brief --kind fix --entry <ID>` for a worker fix. Before rechecking, run `~/.claude/skills/bees/scripts/bees-round attach <ctx> <worker-report>`. Run `~/.claude/skills/bees/scripts/bees-round recheck <ctx> --from <base> <item>-fix<n> <fixed-tip-sha> <id>[,<id>…]`; it picks up the newest fix report. If you committed the fix yourself, append `--fix-commits <sha>[,<sha>…]`. Record each verdict on the ticket as `[<item>-fix<n>] review: <fixed-tip-sha> recheck <APPROVE | ids open> (<file>)`. Land only after recording `APPROVE` for the exact tip being landed; if conflict resolution changes that tip, recheck and record the new verdict first. After landing, remove the resolved Fixes lines, commit `docs/attachments/<ID>/` in the work repo, and close the ticket; the recheck already attached its output.

## What you say to the user

The **delta**, each fact once: a wait in one line; a report in 2–3 (unit · pts · route · who ·
outcome · commit/suite · kept or retired); a deferred `owner:` line in ≤ 6, in the question
shape (`reference/briefs.md` "Consults"), only in a pause or end report; a pause or end in ≤ 10 (changed rows, `Next`, uncommitted state).
