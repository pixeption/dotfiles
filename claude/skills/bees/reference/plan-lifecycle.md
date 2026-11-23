# Plan lifecycle: planning, mode, adoption, path maps, preflight, close

Read the passage you need when SKILL.md "Setup" sends you here: planning a plan, choosing the
mode or adopting a plan, before the session's first codex review, scheduling a unit that takes a
pipeline where no committed consumer has gone, or closing a plan at its green final gate. A context
handoff needs only the preflight.

## Contents

- Planning a plan
- Choose the mode
- Adopting a plan
- Path maps
- Preflight
- Plan close

## Planning a plan

A task plan (`plan` skill "Other plan formats") skips this section. SKILL.md "Lifecycle" steps 1–4, from `brief draft` to `ready`; the status file's `Stage:` moves at
each step, but a stage move is not a commit: planning commits by path only when it stops for the
owner and at `ready` (SKILL.md "Status and acceptance"). Each review stage is at most two codex rounds, one discovery and one recheck of the
fixes, never a round 3.

0. `sort feedback`: the designer sorts every `unsorted` backlog row: a rule it breaks → Rules =
   that rule ID (a fix row); clear in its own words → Rules = `feedback`; a conflict or unclear
   words → a `Q<n>` owner question, Rules = `Q<n>` until answered, plus a journey entry when only
   play can confirm it. A row is never added to a
   plan already past `ready`, so the running plan is not disturbed; the next plan picks it up.
1. `brief draft`: a planner drafts the requirements (`--kind plan-brief`, `--work <plan>.work`)
   for the plan the owner named or a round selected (`plan` skill "The brief: requirements"). Each
   requirement states an owner want: the owner's words, or an eligible backlog row's — one whose
   Rules cell names a rule or `feedback`, never `none`, `unsorted` or `Q<n>`. A want no owner word
   or eligible row backs is invented work: the planner drops it, or turns the gap behind it into an
   intake proposal ([`intake.md`](intake.md)). The plan's header lists every row it takes on one
   `Rows:` line, which alone marks them held while the plan is open — no backlog state does — and
   each item's landing deletes the rows its Covers takes (nono4u: `workspaces` "Integrate a lane").
2. `brief review`: codex round 1 over the requirements, for the spec only (codex-review "Planning
   reviews under bees"); the planner applies the findings (`plan-brief --round 2`); codex round 2
   rechecks only those ids. **Skipped** when every requirement is a backlog row the owner already
   confirmed, in the owner's own words — not an agent's row confirmed by delegation — logged
   `decision: brief review skipped, every requirement is an owner-confirmed row`, since such a spec
   was already the owner's. A High or Med still open after round 2 goes to the owner beside the
   brief. Then a Blocked `owner: approve the brief` line; the owner's approval writes
   `**Brief approved:**`, and the requirements are frozen. A delegated plan (SKILL.md "Round")
   skips the owner: `**Brief approved:** delegated` once round 2, if any, leaves no High or Med
   open, else the orchestrator rules them and logs `decision:`.
3. `expand`: once per plan (`--kind plan-expand`), once the work it builds on has landed: the
   planner creates the items from the requirements and the tree they will change — Covers,
   Approach, Tests, Score (an 8 or 13 broken into sub-items ≤ 5), Done when — and the coverage
   table (`plan` skill "Expand: items from the requirements and the code"). A legacy plan (`plan`
   skill "Other plan formats") expands its approved items in place instead.
4. `plan review`: skipped when the plan has three items or fewer (GATE rows not counted).
   Otherwise codex round 1 (`codex-review` "Planning reviews under bees"): coverage both ways,
   Tests against the requirements' Checks, Approach against the source and the repo rules, scores
   and splits; the orchestrator applies findings to the expansion or dispositions them; round 2
   rechecks those ids; a High or Med still open after it is ruled by the orchestrator and logged
   `decision:`. Then `ready`.

**The owner shapes the what, never the how**: for a non-delegated plan the brief is the only
planning artifact the owner approves, and a delegated plan keeps delegated approval; expansion and
its routine decisions need no owner. Approved requirements are never edited: a change forced by
infeasibility or a repo-rule conflict goes to the owner as an `owner:` line with a proposed edit.
Owner-reserved decisions (SKILL.md "Setup", the repo's rules) stay the owner's.

**Deliverables are authored in a work slot**: a plan's substantive documents — audit write-ups,
answer keys, selection or results documents — are authored by a bee holding the repo's work slot
and land like any item, because the merge checkout only merges and supplies gate commits. The
repo's slot rules own the details (nono4u: the `workspaces` skill "Who works where").

## Choose the mode

Score every item (`plan` skill "Scoring"); the mode is picked by how many units there are and how
many sessions they need:

| plan | mode |
|---|---|
| one or two units, one sitting | **No bees.** Do it yourself, or one agent, one brief, no plan checklist, no reviewer unless the change is risky. A one-line task needs no plan file and runs here or in light mode. |
| a handful of units, one session | **Light.** One implementor, continued across units until its budget is spent; review per `reference/review.md` "Once per unit", so the smaller bookkeeping mode preserves the review boundary; status in your final message, no checklist. |
| multi-session, or two exclusive resources | **Full.** A plan in the `plan` skill's format with its status file and log, rounds in its `.work/`, review per `reference/review.md`. |

Choosing "full" for a small plan is the error, not the safe default. A round's small rows run as a
batch plan (SKILL.md "Round"): full mode without the planning stages.

## Adopting a plan

On adopting a plan that arrives already scored, check its checklist for units that take a pipeline
where no committed consumer has gone, and schedule their path maps ("Path maps") before them: the
scoring step that would have caught them has already passed.

## Path maps

A unit that takes a pipeline somewhere no committed consumer has gone (a new kind of kit through
extract → seed → apply → parity → live parity, say) gets a **path map** first: a diagnosis that
runs a stub of the unit through every stage on one case — Play-Mode stages too (`ui_parity --live`
inside unity-live-run), since an Edit-Mode-only map misses live blockers — and lists each stage
that rejects or mis-measures it, with the owning repo. Each bug it returns is a checklist item fixed before the unit starts,
because a bug found mid-unit costs a block, a decision and a resumed session each time.

## Preflight

Machine checks (preflight, browser tools) are re-run each session and recorded nowhere, because an
environment line is stale on the next machine.

**Before the session's first codex review**, run the preflight. The server reads
`~/.config/opencode/opencode.jsonc` and its model catalogue at startup only, so a stale server
turns every external directory into an unanswered ask, denies a newly allowed one, or rejects a
model id that exists:

```sh
~/.claude/skills/codex-implementor/scripts/opencode-preflight -m openai/gpt-6.2-sol -C <repo the unit edits> --repo <each other repo the unit reads or edits>...
```

Exit 0 = the server is up, carries the fence, lists the model, and every `--repo` outside `-C` is
inside the fence (as given and symlink-resolved; the last matching rule wins). A repo you do not
pass is unchecked, so pass the plan's repo and every sibling the brief names, as absolute paths.
A failure restarts an idle server and checks again; a busy server is never restarted, but a wedged
one (its session listing never answers) is idle once no round is attached. What still
fails names the path to allow in `opencode.jsonc` — an owner edit; their reviews are skipped and
logged `review: skipped, codex unavailable` until then.

## Plan close

Once, at a green final gate, by the orchestrator holding the plan, after the gate runner has
handed back and exited:

0. Run the alignment audit: drift shows across landings, not in one review. Codex reads, over a
   read-only worktree of the gate's SHA, the plan's Requirements and `docs/rules/<area>.md` for
   the areas its items' Covers cite (a legacy plan: its Rules fields), the landed commits
   (`git log --grep` of each item ID) and the log's
   `Deviation:`/`default:` lines, by the verbatim prompt
   `~/.claude/skills/codex-review/templates/alignment-audit-prompt.txt`: `codex-round review -e
   high -u AUDIT -o <plan>.work/review-AUDIT-r1.txt`, one discovery round, no recheck. When codex
   is unavailable it is never skipped: a `bee-opus-high` runs it from `bees-brief --work
   <plan>.work --kind review --units AUDIT`, stdin pointing at that prompt and naming the target
   SHA, rules, commits and log. Route each `AL-<n>` finding, never fix it: one a rule backs → a
   backlog row naming its Rules (SKILL.md "Intake"); one no rule covers → a row with Rules `none`, or a question only when the owner must decide (SKILL.md "Intake"). Log
   `[AUDIT] review: <n> findings → rows <ids>, Q<ids> (<file>)`.
1. No lane may still be claimed by this plan's units: land its work, shelve it (SKILL.md
   "Round"), or release a lane holding none, since only a landing releases a claim; a lane kept
   for an owner question is named in the report.
2. Compose the report and keep it in the status file until it is sent.
3. Stop the OpenCode server only when no session is busy and no client is attached (the
   preflight's busy check, then its `pkill` line; `codex-round stop-server` once it exists);
   otherwise record why it remains running.
4. Send the report.
5. Make the one close commit by path: the status file's `Stage: closed` and the report under its
   `## Report`, the report in the body too. Subject: `docs(plans): close <plan> — <one clause>`.

The plan's files and its `.work/` stay until the owner asks to delete them (`plan` skill "Deleting
a plan"). Before step 5, Now names the next unfinished close step; after it no close action remains, and
the close commit is the durable completion record.

The report (about 10 lines) comes from the checklist, the status file and the log: the items
landed with their SHAs (`git log --grep '<ID>'`); the findings and their fix units (the log's
`review:` lines, the fix units' recheck `review:` lines); the findings (or backlog rows with state `review`) added; the alignment audit's findings and the rows and
questions they became; the
rework count — findings whose fix changed an item that already depended on the faulty one and had
landed; and whether the server was stopped or why it remains running.
