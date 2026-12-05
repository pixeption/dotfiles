---
name: plan
description: >-
  Formats structured Markdown plans, audits and reviews with a checklist table, stable item IDs, scoring, staged items, sub-items, source links and the companion status file and log a fresh session resumes from. Use when writing, restructuring or deleting a structured Markdown deliverable with enumerated items, or when bees runs a plan.
---

# Plan and audit format

One format for plans, audits and design reviews, so any session (or machine) can pick one up
from the committed files alone.

## File name

`<MM-DD>-<slug>.md`, the date the plan is created (`10-30-backlog-clear.md`), so a folder listing
reads in creation order; its companions share the stem (`<MM-DD>-<slug>.status.md`, `.log.md`, `.work/`).

## Header

Right under the title:

```markdown
**Date:** 2026-09-24
**Scope:** what is covered (repos, areas)
**Focus:** why now, what the document is for
**By:** claude-opus-5-5 · reasoning: high (name any subagent used)
**Method:** real verification done — compile check, call-site tracing, a build/test run, a review loop
**Brief approved:** 2026-09-25
```

`Method` only when something was actually verified. Stage lives in `work plan show <stem> --state` if `bees-route plan` prints `tool`, otherwise only in
`<plan>.status.md` (bees `reference/unmigrated.md` "Status file, log and landing"). `Brief approved` appears once the owner approves the brief and never
changes after: the brief is the only owner-approved part of a plan and is frozen from then on. A
plan the owner shaped in conversation records that provenance in its header; a direct
request for one task is a task plan ("Other plan formats"), with no brief to approve.

## Checklist

The checklist table, right after the header — **never at the end**, even if a project's own
`CLAUDE.md` says to end with a checklist. It is the plan's only table of items: no summary table
repeats it, and what an item serves is its Covers, not a column.

Checklist columns for a plan:

| column | holds |
|---|---|
| `ID` | anchor link to the item's heading: `[STEP-01](#step-01--title-slug)` |
| `Item` | one line |
| `Pts` | score (below) |
| `Depends` | hard dependencies only — IDs, or `-` — so scheduling does not serialize independent work |
| `Status` | ☐ queued · 🟡 in progress · 🔴 blocked · ✅ `<count>` done — its filter's green count; the landed SHA is in the status file |

An audit or review may use `ID | Severity | Item | Status` instead; the ID/anchor rules still hold.

A plan aims at about 20 items, so a fresh session reads its checklist and status file whole — a
guideline, not a cap; sub-item rows do not count toward it. Work is never split into several plans:
a larger plan groups its work into items with sub-items ("Scoring").

**Replanning an item mid-run** is the orchestrator's, on an advisor's decision: the item gets new
sub-items in place, numbered after any it has, so the plan stays one file.

## IDs and headings

- Stable, category-prefixed, sequential: `BUG-01`, `PERF-01`, `STEP-01`. Never renumber; a new
  item takes the next free number; an item's sub-items are `STEP-08.1`, `STEP-08.2` ("Scoring").
- Each item is a `### <ID> · <title>` heading, each sub-item a `#### <ID> · <title>` under it. The checklist link targets GitHub's auto-slug:
  lowercase, spaces → `-`, most punctuation dropped, ` · ` and ` — ` each become `--`; the dot
  goes too, so `#### STEP-08.1 · Title` is `#step-081--title`.
- Done: `✅` in the checklist's Status cell, nowhere else. The heading never changes, so its
  anchor link stays valid.
- A re-run of an audit adds a compact "Resolved since previous" table instead of rewriting history.

## Scoring

Score each item by judgment, one number for how hard and how big it is together (Fibonacci):

| Pts | Item |
|---|---|
| 1 | mechanical: a fully specified change, a suite run, a rename, a given diff |
| 2 | routine: a known pattern in known files, nothing to design |
| 3 | one design choice inside one area, or routine work across many files |
| 5 | several interacting parts or a non-obvious invariant, or a large change in one area |

An item that scores 8 or 13 — an unknown cause, cross-area trade-offs, new architecture, or more
than one agent can hold — keeps its row and score and is broken at planning into sub-items scored 5
or less, `STEP-08.1`, `STEP-08.2` …, because a sub-item, not the item, is what one agent builds and
one commit holds:

- **Checklist:** an indented row under its item's, `| ↳ [STEP-08.1](#step-081--title) | … |`, with
  its own `Pts`, `Depends` and `Status`. Its `Depends` names only what it waits on beyond its item's
  row: a sibling or another item. The item is 🟡 once a sub-item starts and ✅ when it lands.
- **Body:** a `#### STEP-08.1 · <title>` section under the item's: one line on what it delivers,
  then its own Approach, Tests, Score and Done when. A sub-item inherits its item's Covers; the
  item's section keeps its Covers and the context its sub-items share.
- Each sub-item is built and accepted on its own, as one commit on its item's branch in the item's
  lane, in order: it compiles and its filter is green there, while the item's own checks (such as
  an unchanged corpus) need hold only when the item lands. The item lands once, squashed, after its
  last sub-item, and is reviewed like any item, so a transition can span sub-items without
  temporary bridges on the target.

Break along a seam — contract or model first, then its callers; one screen, case or area at a time;
a read-only diagnosis before the fix it scopes — keep code and its tests in one sub-item, and never
into sub-items that need each other's uncommitted work. An item whose score you cannot name starts
with a read-only diagnosis sub-item (3) that returns the rest.

## Item fields by stage

A plan's `Stage:` takes a value from bees `templates/status.md`; bees plan-lifecycle "Planning a
plan" holds who runs each stage, the round caps and when a review is skipped. Each stage has a
template to copy:
`cat ~/.claude/skills/plan/templates/requirements.md` for the brief,
`cat ~/.claude/skills/plan/templates/item-expand.md` for each item.

### The brief: requirements

The brief is the owner's requirements and nothing else: a `## Requirements` section after the
tables, one row per requirement, and no items, scores or code, because the owner says what and the
planner works out how.

| column | holds |
|---|---|
| `ID` | `R<n>`, local to the plan |
| strength | `must` or `prefer` |
| `Requirement` | what the owner wants, in plain words; it may cite the repo rules it must respect. One about state that must survive failure (saves, ads, purchases, sync) names the failures it covers, e.g. "a kill mid-ad: yes; two taps inside one save: no", so review has a bar |
| `Why` | one line |
| `Check` | its evidence: existing coverage, `test`, `command` (the invocation and its passing result, a render gate included), `device: <phone> — <what to observe>` (the item's implementor observes it through the repo's device harness before landing, only for what nothing else can see — a platform API such as a real app kill or a native picker; shots and transcript are its evidence) or `review: owner`, kept for what only the owner can judge — intent, taste, feel, sound, or whether text says what they meant. What a player finds by playing — reach, scrolling, a tap, Back, a whole flow — is no plan Check: it goes to the area's playtest journeys (nono4u `docs/rules/<area>.journeys.md`), since playtesters and auditors play it |

- **Requirements stay in the plan** and end with it; they are never copied into the repo's rules
  folder (nono4u `docs/rules/`), because a plan's wants are temporary and the rules are the
  lasting constraints.
- **Frozen once approved.** Nothing edits an approved requirement: a change forced by
  infeasibility or a repo-rule conflict goes to the plan's status file as an `owner:` line with the
  reason and a proposed edit; every other question is settled by planner, codex and orchestrator.

### Expand: items from the requirements and the code

Expansion runs once per plan, once the work it builds on has landed, and creates the items from the
requirements and the tree they will change: one item may cover several requirements, one
requirement may span several items. It writes the checklist, each item's section, and a coverage
table after the Requirements, `| Requirement | Items |`, one row per R. GATE rows keep their
checklist-only format. An incomplete expansion cannot become `ready`. Each item, in about 150 words
or fewer, since the implementor reads the decision, not a second diagnosis:

| Field | Holds |
|---|---|
| **Covers** | the R IDs it serves, the repo rule IDs it touches, then ` · ` and the backlog rows it takes (`R1, R3, DEMO-01 · TASK-199`; a parenthesised id is named, not taken); a non-GATE item serving no requirement is rejected |
| **Approach** | the decided change and where it goes — when expand found the cause, the fix ("change X at Y, keep Z"), a bug's symptom in one line — the invariants it must not break, and the guidance sections that apply, by heading. A planner that cannot settle it from the code makes the item a diagnosis first |
| **Tests** | each planned addition under "Test budget", or the existing coverage or command that proves its requirements' Checks; then the `--filter` of those classes and their callers' (`--filter` matches classes, never a file name) |
| **Score** | the item's points ("Scoring") |
| **Done when** | the item's last line: its Tests pass and every named non-test acceptance check holds; an ordinary item's landed review is tracked separately in the status file and final gate, while a fix unit requires its clean recheck before landing (bees "Fixes") |

**Test budget**, the one statement of it, since agents added too many tests: new persistent
coverage meets the global CLAUDE.md "Tests" and the repo's test scope; at most one new test or case
per requirement, each Tests bullet naming how it is proven, cheapest first — `existing <Class>`,
`case in <Class>` (preferred), `new <Class>` with a one-line justification (an Integration one
stating what a plain test cannot observe), or a command where no test fits. A requirement's Check
combines kinds only when they observe different behaviour. The Tests field lists every planned
addition: an implementor proposes an unlisted one in its report instead of adding it, and only the
orchestrator amends the list or the one-test budget, logging the reason as `decision:`, for a
concrete uncovered behaviour defect or a repo-required check — fix units included.

The budget covers live checks too: a render gate, a harness or Play Mode check, a device run or a
measurement. An item names one only for a behaviour it changes that its filter cannot observe, or
where a repo rule requires one for that change, because each one costs a lane far more than a
filter. Whole player journeys, checks that span items and before/after timings run once, in one
final end-to-end item, or in the plan's GATE where the repo has one. Plan review flags a duplicate
or inadmissible test, or a check outside its item's own change, as hard as a missing one.

No field restates a requirement. Plan review (codex-review "Planning reviews under bees") checks
coverage both ways, each item's Tests against its requirements' Checks, Approach against the source
and the repo rules, and scores and splits.

- **An item holds everything its implementor needs**, never "detail in report-…", because a pointer
  makes every implementor reread what the planner already read.
- **Named files are a starting point, not a limit**: the implementor changes what the work needs and
  names any file outside the Approach in its report.
- For convergence tasks, freeze the metric, threshold, reference set and known floor in Tests
  before the loop, so acceptance cannot move; collect open owner questions in one decision packet
  with costs.

Two items may run in parallel when the files their Approach names are disjoint and neither's Tests
read output the other changes.

### Other plan formats

- **A legacy plan**, one whose `## Brief` with per-item Outcome was approved before requirements
  briefs, finishes in that format, never migrated half-way: its items keep Outcome, Right, Wrong,
  `**Rules:** <rule IDs> · <rows>`, Today, Approach and Tests as acceptance, and the rule-backed
  scope check (an item serving no rule is rejected); it has no R IDs, Requirements or coverage
  table.
- **A batch plan** of small rows (bees "Round") has no Requirements or coverage table: each item
  quotes its backlog row and names it in Covers.
- **A task plan** is what a direct owner request for one task gets — "do TASK-588", "improve X" —
  however many items it needs, because the request is already the approved brief and the full
  lifecycle costs more than the task. Its header's Focus quotes the request and names the rows it
  takes on a `Rows:` line. It has no Requirements, coverage table, brief review, expansion or plan
  review: the session writes the checklist and items itself, starts at `Stage: in progress`, and
  reshapes items as measurements come in. Items still land on green as one commit each and are
  reviewed after landing, and it closes as "Review, landing and the gate" says. The full lifecycle runs only
  when the owner asks for a plan, or a round selects the work (bees "Round").

## Review, landing and the gate

An item lands on green as **one commit** whose subject names its id (and whose body lists its
sub-items), found with `git log --grep '<ID>'`; its landed commit is then reviewed (bees "Status and acceptance"). If `bees-route plan` prints `tool`, the
tip's clean review comes first and `work land` lands it (bees "Repos on the work tool"), then the
landing is reviewed.
Review and landing are never their own rows. Otherwise, plan, status and log edits ride in an item's landing
or a docs-only commit when the session stops (bees `reference/unmigrated.md` "Status file, log and landing"); log lines are never
committed alone.

Where the repo runs its gate in plans (its checkout holds `tools/gate.sh`), a plan ends with a
final `GATE-<n>` row (1 pt, `Depends` listing every item ID). In a plan of
large items the planner may place more `GATE-<n>` rows between items, each depending on the items
before it, so a break is caught while it is a few commits old.

If `bees-route plan` prints `tool` (bees "Repos on the work tool"), `work plan close <stem> --target <sha>` enforces
the close checklist and refuses, naming each missing piece, a close that fails it, so it is not
restated; record the pieces with `work plan gate`, `plan review`, `plan fix`, `plan defer`,
`plan requirement` and `plan alignment`. Otherwise, a gate's section is only a
checklist; the final gate's closes the plan, so it cannot close on a green suite alone:

```text
- [ ] Full suites green on the named target SHA, or counted green under bees "Round" step 3; counts logged
- [ ] Every covered item's review verdict, or `review: skipped, codex unavailable`, in the log
- [ ] No open Critical or Major Fixes line
- [ ] Every must requirement's Check holds for retained work; each prefer is met or its deviation recorded; the close report names the deferred row (bees "Round" step 3) for each requirement left unmet
- [ ] Alignment audit's findings routed (bees "Plan close")
- [ ] Plan close (bees "Plan close"): report sent, `Stage: closed` committed, OpenCode server stopped or the reason it remains running reported
Done when: the close report is sent.
```

On that legacy route, a red gate becomes a Fixes line (bees `reference/unmigrated.md` "Fixes lines"), then a rerun on the repaired SHA. A repo whose gate
rule keeps its gate out of plans (nono4u PROC-11) has no GATE row; its plan closes on this checklist
without the first box (bees "Lifecycle" step 7). The plan closes once, when it meets the checklist.

## Sources and snippets

- Source references are clickable relative links to the exact line: `[World.cs:92](../../Game/Assets/World.cs#L92)`,
  ranges `#L84-L112`. Paths outside the repo (e.g. `~/.claude/skills/...`) stay inline code.
- Code in a plan uses a language-tagged fence (` ```csharp `, ` ```sh `), never a bare one.

## Status file and log (plans that span sessions)

If `bees-route plan` prints `tool`, a plan's state and log are the tool's, and this section and its Log apply
only otherwise (`unmigrated` or `unsupported`, even in a pinned repo): read them with `work plan show <stem> --state` or `--events`, set the stage with
`work plan stage`, write unfinished work and Rules with `work plan state put`, and log with the
transition that records the event (`work land`, `plan review`, `plan gate`, `plan defer`) or
`work plan log <kind>` for the rest; the tool stamps the time and never rewrites an event.

A fresh session resumes from the checklist, `<plan>.status.md` and `tools/workspace.sh list`, and
reads nothing else. The status file (bees `reference/unmigrated.md` "Status file, log and landing") holds the stage, unfinished work
only — a finished line is deleted, never struck — and `## Rules`; the log is `<plan>.log.md`; both sit beside the plan, committed with it.

**Rules** are owner rules for this plan only, edited in place; a new rule names the one it replaces,
so a reader never reconciles two. Never environment lines — machine checks are re-run per session
and live nowhere — and never rules that hold for every plan, which live once in the `bees` skill.

An unknown fact in the status file is written `unknown`, never reconstructed.

### Log

`<plan>.log.md`, append-only, one line per event, so `tools/digest.sh` can tell the owner what
happened without a second journal:

`- <YYYY-MM-DD HH:MM> [<ID>] <kind>: <plain sentence about what changed for the game> — <ids, SHA, counts, file>`

The plain sentence leads, for an owner who reads no logs; reasoning lives in the review or report
file the line points to. Kinds:

| kind | event | after the ` — ` |
|---|---|---|
| `accept` | an item or sub-item passed its filter | count, filter, `covers <IDs>` (the item's Covers; a legacy item's `rules <IDs>`); an item's landing adds `landed <sha>` |
| `review` | a landed commit was reviewed | SHA, `clean` or `findings <ids> → Fixes`, file |
| `gate` | a gate row ran the full suites or read the host's gate | SHA, commands, counts, `green` or `red` |
| `decision` | a ruling: the owner's, or an agent's the owner already allowed | ids; an owner event adds its marker |
| `default` | an agent decision taken without the owner, which the owner can veto | `Q<n>` it answers |
| `stop` | a thread stopped | why, ids |
| `escape` | a bug caught one test level later than it should have been | test, gate, fix SHA |
| `handoff` | a session handed its work to a successor | handoff file |

Owner-event markers, after the ` — ` of a `decision` line: `owner-answer Q<n>` (an answered
question, before it leaves the status file), `owner-veto <Q<n>|plan>`, `owner-feedback <row id>`.
The digest counts them, so an answered question keeps its history.

```markdown
- 2026-09-24 14:20 [STEP-05] accept: rows with a hint now show its number — 412 green, UIStylePatchTests|UIApplyTests, covers R2, DEMO-01
- 2026-09-24 14:40 [STEP-05] review: the hint rows passed review — 3b73b3a clean (review-STEP-05-r1.txt)
- 2026-09-24 15:02 [STEP-07] decision: the level picker is split into three smaller steps — D8, STEP-07.1–07.3
- 2026-09-24 15:30 decision: the owner chose a dark board for night mode — owner-answer Q3
- 2026-09-24 15:40 [STEP-08] default: hints stay free until the shop exists — Q4
- 2026-09-24 16:40 [STEP-05] escape: a hint-row bug slipped past unit tests — UIStylePatchTests caught at GATE-1, fixed 9c1e2d0
- 2026-09-24 17:10 [GATE-1] gate: every game and core test passes — 9c1e2d0 unity-suite GameCore 1204 · Game 2281 green
- 2026-09-24 17:20 [STEP-05] accept: hint numbers ship — STEP-05.1 + STEP-05.2, landed 4d2a7f1, covers R2, DEMO-01
- 2026-09-24 18:00 [STEP-09] stop: the shop screen waits on a missing price table — blocked after two attempts
```

Take times from `date '+%F %H:%M'`, never from memory. Old lines are never rewritten.
`[<ID>] accept:` is the shape `bees-watch` greps to hide superseded rounds.

## Deleting a plan

If `bees-route plan` prints `tool`, a plan is deleted at its close, since git keeps its history: the close
makes the closing commit that removes the plan's tracked files and its local `.work/`, and repoints
the remaining links at the last commit that holds the plan; it refuses while an entry relying on
the plan lacks a handover. Run `work plan close <stem> --preview` to list relying entries. Carry
each forward with `work plan handover <stem> <id> --note <note> [--attach <artifact-name>]`, then
run `work plan close <stem> --target <sha>`. Do not delete a plan by hand there.

Otherwise, a plan is never deleted at its close: it stays, `Stage: closed`, until the owner asks to delete it,
because its log and results are the record of what it measured and decided.
"Delete a plan" means the plan **and every file that travels with it**: `<plan>.md`,
`<plan>.log.md`, `<plan>.status.md`, any other `<plan>.*` beside it, and the gitignored `.work/` — without asking about
each one. First search the repo, outside the plans being deleted, for their stems: a plan that an
open backlog entry, finding, owner question or other plan still cites waits for the owner's decision,
since its `.work/` evidence cannot be recovered. List what you deleted and say that `.work/` is not
recoverable, since it is gitignored.
