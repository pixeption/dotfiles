# Briefs, continuations and advice

Read when a brief or report needs more than SKILL.md "Briefing an agent" and "Rules" give: a brief
kind other than `impl`, a scout brief, a continue-or-spawn decision, or a blocker or a question for
the owner.

## Reports

`bees-report` (SKILL.md "Rules") prints outcome, suite lines, needs, blocker and options, each
finding's first line, the `.usage` context, BEES and verdict; `--finding MAJ-02,F3` adds those
whole blocks (an id the file lacks prints `MISSING:`). A Claude bee's report path is absolute,
since a lane bee runs in another worktree:
`<repo>/docs/plans/<plan>.work/report-<unit>-<kind>-r<N>.md`; the `report-` prefix keeps it out of
`~/.claude/skills/bees/scripts/bees-watch --dir`.

## Composing a brief

The lane is `reuse`d before dispatch because the bee only claims it.

- `--kind` picks the role's standing rules and return contract and names the `brief-` and `report-`
  files. An advisor writes its answer to its report file, ending on its `BEES: advice=` line, with no
  verdict.
- `--kind plan-brief` and `--kind plan-expand` are the read-only planner at the `plan` skill's
  `brief draft` and `expand` stages ("Item fields by stage"), each adding its stage block
  (`templates/planner-brief.txt`, `templates/planner-expand.txt`), so one block owns each stage.
- A `--plan` unit without a `### <ID> · ` section fails the run, so every pointer resolves —
  except `--kind plan-expand` on a plan with a `## Requirements` section, which creates the items.
  A plan with Requirements also points implementation and review at that section beside the item's,
  never copying it.
- A run (a gate's suites, a baseline) is `--kind run --units GATE-<n>`, stdin naming the slot, target SHA
  and commands, carrying codex-implementor's `templates/run-contract.md` and no plan section.
- `--kind fix` and `--kind recheck` take `--work <plan>.work`, or `--entry <ID>` for a plan-less
  entry, since a fix unit has no section of its own; a plan fix unit `<item>-fix<n>` points at its
  item's section, a gate repair or `AUDIT` at none. A
  review-finding fix's stdin carries `Fixes:`, `Review:` (report, finding ids) and `Filter:` (the
  original item's); a gate repair's `Fixes:`, `Gate:` (gate evidence, tested SHA, failing checks)
  and `Filter:` (the repair's verification). A gate repair of unknown cause is a diagnosis first,
  which supplies the cause and a scoped repair; its recheck judges the repair against that evidence.
  A recheck's brief names the fix unit's newest `report-<unit>[-fix<n>]-fix-r<N>.md`, read beside
  its brief in the scratch dir (shared per repo and plan or entry), so evidence the fix recorded outside its diff is checked. A fix the orchestrator committed itself has
  no report: its recheck's stdin carries `Fix commits:` (the commits) instead. A planning review's fix is a plan-doc
  edit: its recheck's stdin carries `Doc edit: <plan>.md`, and the brief points the reviewer at
  that doc. A recheck with none of the three fails.
- `--include` adds a repo's slot block (nono4u: the workspaces lane brief), its `<placeholders>`
  filled by `--set`; an unfilled one fails the run.

## Continue or spawn

- **Continue** while the mod allows it and the next unit routes to the same agent and area:
  SendMessage to a Claude bee; the brief is the delta.
- **Re-brief inside the cache clock or not at all** (5 minutes, from its report):
  after it the next turn re-writes the whole context, so decide and answer in the same turn.
- **Spawn fresh** otherwise: the mod refuses the agent, another agent, area, resource or repo, or a
  review of its own work. A retiring holder's last message may start `[bees:handover]` to pass the
  refusal. A `handoff` result's successor is a fresh agent of the same type on the same unit at the next
  round, holding its slot by handover, briefed with `Piece: continue from <handoff file>` — never a
  replan, a split or a decision taken for it.

## Scout briefs

One question, the area to look in, what "answered" looks like, and "read-only, no editor, no
sub-agents, stop when answered, `Needs diagnosis` if it needs a run or a judgment". Paste its
`Answer`/`Constraints` lines (`bee-scout.md`) into the implementor's brief, never the transcript.

- Bad: "Diagnose why selection breaks after undo." (a diagnosis unit)
- Good: "List every writer of `PuzzleProgress` and the tests that cover `UndoStack`; file:line each."

## Repeated findings

A review finding of a kind already seen on an earlier unit goes into the owning repo's guidance
(its `CLAUDE.md`, README or skill), and later briefs in that area link it; left in a status note,
it is paid for again as a fix round on the next plan.

## Standing rules

The bee agent files carry only model and effort; `bees-brief` adds the role's block,
`~/.claude/skills/bees/templates/standing-rules-<role>.txt`, never retyped: `implementor`
(`bee-opus-*`), `reviewer` (`review`, `recheck`), `advisor` (`advise`, "Consults") or `planner`
(`plan-brief`, `plan-expand`, a read-only `bee-opus-high`).

## Consults

A question for the owner — a capped blocker, a `Needs decision` — goes to the advisors first,
because a lane must never wait on the owner. Reuse a matching `decision:` line from the plan log
unless new evidence changes the question; otherwise, in order:

1. `bee-opus-high`, read-only, `--kind advise`, classifies the decision by SKILL.md "Setup"'s
   table when the implementor cannot, and names the row.
2. Its row decides what is written:
   - **no rule, reversible**: an `owner:` line under `## Questions` ending `default taken in <ID>`,
     and the log line `- <date> [<ID>] default: <plain sentence> — Q<n>`; the unit continues on the
     default.
   - **no rule, costly to undo**, or `Cannot decide`: an `owner:` line ending `blocks <ID>`, and
     `- <ID> · waits on Q<n>` under `## Blocked`; the unit is **blocked**: its lane branch saved as
     `keep/<ID>` and the lane parked as in SKILL.md "Round" step 3, the Blocked line naming that
     branch; other work continues. In a round it defers instead, with no `owner:` or Blocked
     line, its question in the deferred row's Description ([markdown-route.md "Deferral bookkeeping"](markdown-route.md#deferral-bookkeeping), on
     the work tool SKILL.md "The work tool").

An advisor decides only within the approved brief and the owner's rules; a question needing either
changed comes back `Cannot decide`. Log each answer `- <date> [<ID>] decision: <answer> (<report>)`, then re-brief per "Continue or spawn" with the STOP report and
the decision. A unit blocked again after an advised way through gets an `owner:` line.

**Question shape**, the one form of every owner question (copied into `templates/status.md`); on the work tool it is asked with `work ask` (SKILL.md "The work tool"):

`- owner: Q<n> · <decision> — A: <option> (<cost>) · B: <option> (<cost>) — default A[ — rule <area> <new|ID>: "<exact wording>"] — <blocks <ID> | default taken in <ID>>`

The rule part appears only when the answer binds later work; a do-it-or-drop-it question has none, since a row needs no rule to run. With an active plan, `Q<n>` is the status file's next free number. Before asking, search `docs/rules/`, the open `Q`
lines and the open DESIGN rows (on the work tool, `work find` over specs and `--asks`): a matching answer is reused, a matching open question is
referenced, never asked again. A question that reopens an answered one names the rule it reopens and why. Without an active plan the question becomes a DESIGN row in this shape, where `intake.md`
puts it, or on the work tool a `work ask` on the ticket it holds.

**Answering** (with an active plan): the owner replies `Q<n> yes`, `Q<n> B` or edited wording. The orchestrator edits the
rule in place, merging what it overlaps. Commit the rule change, deletion of the `owner:` line, and updates to every entry citing the question together, by path, as `docs(rules): <ID> — <summary>` with
body `Q<n>: <question>` / `Answer: <answer>`; then log
`- <date> [<ID>] decision: <plain sentence> — owner-answer Q<n>, rule <ID>, <sha>`, so the digest
still counts the answer. A must rule is only ever written from such an answer. Every answer that binds later work is written as a new rule, an edit, or an Except in the rule on the same subject; one commit writes the rule, closes the question and updates every entry citing it.

**Without an active plan**, use the DESIGN row's ID in place of `Q<n>` and `no implementation` in
place of the item disposition. The owner answers `DESIGN-<n> yes`, `DESIGN-<n> B` or edited wording.
Commit the rules edit and the deletion of the answered DESIGN row together, by path, with body
`DESIGN-<n>: <question>` / `Answer: <answer>`; no status-file entry or plan-log entry is required.

**On the work tool**, besides those Markdown edits, record the reply with `work answer <ID> "<answer>"`
on the ticket that carries the question (with an active plan, its plan task), since an open
question keeps the ticket in Needs you and its children out of Ready. An answer that binds later
work is written to a spec with `work file spec` or `work update` in place of the rules-file edit.
