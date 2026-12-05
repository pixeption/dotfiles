# Plan lifecycle: planning, mode, preflight, close

Read the passage you need when SKILL.md "Setup" sends you here: planning a plan, choosing the
mode, before the session's first codex review, or closing a plan once SKILL.md "Lifecycle" step 7 allows. A context
handoff needs only the preflight.

## Contents

- Planning a plan
- Choose the mode
- Preflight
- Plan close

## Planning a plan

A task plan (`plan` skill "Other plan formats") skips this section. SKILL.md "Lifecycle" steps 1–4, from `brief draft` to `ready`; the stage moves at
each step. On the legacy route, change the status file's `Stage:` and commit by path only when
stopping for the owner or reaching `ready` (SKILL.md "Status and acceptance"). On the tool route
(SKILL.md "Repos on the work tool"), update the plan with `work plan doc put <stem> --from <file>`
and move it with `work plan stage <stem> '<stage>'`; the tool records each transition (SKILL.md
"Repos on the work tool"). Each review stage is at most two codex rounds, one discovery and one recheck of the
fixes, never a round 3. While an owner answer holds the plan, `Stage: waiting on owner`, its
Blocked line naming the stage it resumes once answered.

0. `sort feedback`: the designer sorts every `unsorted` backlog row: a rule it breaks → Rules =
   that rule ID (a fix row); clear in its own words → Rules = `feedback`; a conflict or unclear
   words → a `Q<n>` owner question, Rules = `Q<n>` until answered, plus a journey entry when only
   play can confirm it. A row is never added to a
   plan already past `ready`, so the running plan is not disturbed; the next plan picks it up.
1. `brief draft`: a planner drafts the requirements (`--kind plan-brief`, `--work <plan>.work`, or `--work <stem>` on the tool)
   for the plan the owner named or a round selected (`plan` skill "The brief: requirements"). Each
   requirement states an owner want: the owner's words, or an eligible backlog row's — one whose
   Rules cell names a rule or `feedback`, never `none`, `unsorted` or `Q<n>`. A want no owner word
   or eligible row backs is invented work: the planner drops it, or turns the gap behind it into an
   intake proposal ([`intake.md`](intake.md)). On the legacy route the plan's header lists every row it takes on one
   `Rows:` line (on the tool, item Covers record the group instead), which alone marks them held while the plan is open — no backlog state does — and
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

A direct owner request is done by the session itself or as a task plan (`plan` skill "Other plan
formats"). For a round, follow SKILL.md "Round" on the legacy route or "Repos on the work tool" →
Round on the tool. Other work uses the full plan lifecycle.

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

Once, when SKILL.md "Lifecycle" step 7 lets the plan close, by the orchestrator holding the plan,
after any gate runner has handed back and exited. Where the plan is on the tool, use the
plan skill's `work plan close` route. Read the report inputs with `work plan show <stem> --state`
and `--events`, and any section the report quotes by SKILL.md "Setup"'s one-section read, never
the whole plan; record each routed audit finding with `work plan alignment <stem>
--finding <finding> --disposition <entry-or-proposal-id>` and send the report before closing. The
audit runs as in step 0 with a scratch out-file stored by `work plan work put <stem> <file>`, and
`~/.claude/skills/bees/scripts/bees-brief --work <stem>`; the status-file, `[AUDIT]` log line and close-commit steps below are the
legacy route:

0. Run the alignment audit: drift shows across landings, not in one review. Codex reads, over a
   read-only worktree of the plan's last landed SHA, the plan's Requirements and `docs/rules/<area>.md` for
   the areas its items' Covers cite (a legacy plan: its Rules fields), the landed commits
   (`git log --grep` of each item ID) and the log's
   `Deviation:`/`default:` lines, by the verbatim prompt
   `~/.claude/skills/codex-review/templates/alignment-audit-prompt.txt`: `codex-round review -e
   high -u AUDIT -o <plan>.work/review-AUDIT-r1.txt`, one discovery round, no recheck. When codex
   is unavailable it is never skipped: a `bee-opus-high` runs it from
   `~/.claude/skills/bees/scripts/bees-brief --work <plan>.work --kind review --units AUDIT`, stdin pointing at that prompt and naming the target
   SHA, rules, commits and log. Route each `AL-<n>` finding, never fix it: one a rule backs → a
   backlog row naming its Rules (SKILL.md "Intake"); one no rule covers → a row with Rules `none`, or a question only when the owner must decide (SKILL.md "Intake"). Log
   `[AUDIT] review: <n> findings → rows <ids>, Q<ids> (<file>)`.
1. No lane may still be claimed by this plan's units: land its work, save it to a `keep/` branch
   and park the lane (SKILL.md "Round" step 3), or release a lane holding none, since only a
   landing releases a claim; a lane kept for an owner question is named in the report.
2. Compose the report and keep it in the status file until it is sent (legacy route).
3. Stop the OpenCode server with `opencode-preflight --stop`, which stops only an idle one;
   otherwise record why it remains running.
4. Send the report.
5. If the plan is on the tool, `work plan close <stem> --target <sha>` makes the close commit ("plan" skill
   "Review, landing and the gate"). Elsewhere, make the one close commit by path: the status file's `Stage: closed` and the report under its
   `## Report`, the report in the body too. Subject: `docs(plans): close <plan> — <one clause>`.

On the legacy route, the plan's files and its `.work/` stay until the owner asks to
delete them; on the tool, the close deletes them (`plan` skill "Deleting a plan"). Before step 5, Now names the next unfinished close step; after it no close action remains, and
the close commit is the durable completion record.

The report (about 10 lines) comes from the checklist, the status file and the log: the items
landed with their SHAs (`git log --grep '<ID>'`); the findings and their fix units (the log's
`review:` lines, the fix units' recheck `review:` lines); the findings (or backlog rows with state `review`) added; the alignment audit's findings and the rows and
questions they became; the
rework count — findings whose fix changed an item that already depended on the faulty one and had
landed; and whether the server was stopped or why it remains running.
