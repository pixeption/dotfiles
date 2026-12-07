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
   - **no rule, reversible**: the advisor decides, choosing the option that changes the fewest
     rules' meanings; log it as below and the unit continues on it.
   - **no rule, costly to undo**, or `Cannot decide`: the unit is **blocked**: its lane branch
     saved as `keep/<ID>` and the lane parked as in SKILL.md "Round" step 3, the Blocked line
     naming that branch; other work continues. On the work tool it files an ASK in the question
     shape, with the line `- owner: <ASK-ID> · <decision> — blocks <ID>` under `## Questions` and
     `- <ID> · waits on <ASK-ID>` under `## Blocked`; off it, a DESIGN row ("Off the work tool"
     below). In a round it defers instead, with no `owner:` or Blocked line, its ASK or DESIGN row
     still filed ([markdown-route.md "Deferral bookkeeping"](markdown-route.md#deferral-bookkeeping),
     on the work tool SKILL.md "The work tool").

An advisor decides only within the approved brief and the owner's rules; a question needing either
changed comes back `Cannot decide`. Log each answer `- <date> [<ID>] decision: <answer> (<report>)`, then re-brief per "Continue or spawn" with the STOP report and
the decision. A unit blocked again after an advised way through gets an ASK.

**Question shape**, the one form of every owner question: an ASK for the blocked ticket (with an
active plan, its plan task), batching every question already known for it, filed by
`work file ask "<decision>" --for <ID> --questions $'<questions text>'`. Filing it
blocks `<ID>` until its last question is answered. Use this question shape:

Repeat this block once per question: `<question>` followed by 2–4 `- <option>` lines, exactly one ending in ` (recommended)`, each with its cost (what choosing it costs or changes) on one indented line right under it. Separate blocks with a blank line. The board supplies free-text Other.

For example, run:
`"$HOME/.claude/skills/bees/scripts/work" file ask "Cache location" --for TASK-12 --questions $'Where does the build cache live?\n- In the shared store (recommended)\n  one more ref every lane fetches\n- In each worktree\n  lanes rebuild what another already built'`

A question whose answer binds later work ends its text with the spec it writes
(`spec <area> <new|ID>: "<exact wording>"`); a do-it-or-drop-it question has none. Before asking,
search the specs and open ASKs (`work find --kind spec`, `work find --kind ask`): a matching answer
is reused, a matching open question is referenced, never asked again. A distinct question that
arises while the ticket's ASK is open is filed as another ASK for the same ticket. A question that
reopens an answered one names the spec it reopens and why.

**Answering**: the owner answers each question on the board, picking an option or writing Other.
An answer given in chat is recorded by `work reply <ASK-ID> --q <N> (--pick <K> | --other "<text>") --owner`.
The ASK closes with its last answer and retains the answers as the record. Its ticket stays blocked while any blocker remains open.
Then write every answer that binds later work to a spec (`work file spec` or `work update`, merging
what it overlaps), delete only this ASK's `owner:` and Blocked lines and update every entry citing the ASK,
commit those by path as `docs(rules): <ID> — <summary>`, and log
`- <date> [<ID>] decision: <plain sentence> — owner-answer <ASK-ID>, spec <ID>, <sha>`, so the
digest still counts the answer. A must spec is only ever written from such an answer.

**Off the work tool** the question is a DESIGN row with the next backlog id, where `intake.md` puts
it, its body the questions text above. The owner answers `DESIGN-<n> <option>` or Other; commit the
`docs/rules/` edit and the deletion of the answered row together, by path, with body
`DESIGN-<n>: <question>` / `Answer: <answer>`. In an active plan outside a round, its status holds
`- owner: Q<n> · <decision> — DESIGN-<n> — blocks <ID>` under `## Questions` and `- <ID> · waits on
Q<n>` under `## Blocked`; on the answer, remove both lines and update every entry citing them in
that commit, then log `- <date> [<ID>] decision: <answer> — owner-answer Q<n>`. In a round, the
DESIGN row names the deferred row it blocks.
