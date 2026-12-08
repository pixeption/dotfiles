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
each step: change the status file's `Stage:` in the store, never committed ([markdown-route.md "Status file, log and landing"](markdown-route.md#status-file-log-and-landing)).
Each review stage is at most two codex rounds, one discovery and one recheck of the
fixes, never a round 3. While an owner answer holds the plan, `Stage: waiting on owner`, its
Blocked line naming the stage it resumes once answered.

0. A ticket is never added to a plan already past `ready`, so the running plan is not disturbed; the next plan picks it up.
1. `brief draft`: a planner drafts the requirements (`--kind plan-brief`, `--work <plan>/work`)
   for the plan the owner named or a round selected (`plan` skill "The brief: requirements"). Each
   requirement states an owner want from the owner's words or an eligible ticket selected through
   `work find --ready`. A want neither source backs is invented work: drop it or route the gap
   through [`intake.md`](intake.md). Item Covers name the tickets reserved by the claimed plan task.
2. `brief review`: codex round 1 over the requirements, for the spec only (codex-review "Planning
   reviews under bees"); the planner applies the findings (`plan-brief --round 2`); codex round 2
   rechecks only those ids. **Skipped** when every requirement comes from a ticket the owner already
   confirmed, in the owner's own words — not an agent's ticket confirmed by delegation — logged
   `decision: brief review skipped, every requirement is an owner-confirmed ticket`, since such a spec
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
repo's slot rules own the details.

## Choose the mode

A direct owner request is done by the session itself or as a task plan (`plan` skill "Other plan
formats"). For a round, follow SKILL.md "Round". Other work uses the full plan lifecycle.

## Preflight

Machine checks (preflight, browser tools) are re-run each session and recorded nowhere, because an
environment line is stale on the next machine.

**Before the session's first codex review**, run the preflight. The server reads
`~/.config/opencode/opencode.jsonc` and its model catalogue at startup only, so a stale server
turns every external directory into an unanswered ask, denies a newly allowed one, or rejects a
model id that exists:

```sh
~/.claude/skills/codex-implementor/scripts/opencode-preflight -m <model> -C <repo the unit edits> --repo <plan> --repo <each other repo the unit reads or edits>...
```

Exit 0 = the server is up, carries the fence, lists the model, and every `--repo` outside `-C` is
inside the fence (as given and symlink-resolved; the last matching rule wins). A repo you do not
pass is unchecked, so pass the plan's repo, the plan folder and every sibling the brief names, as absolute paths.
A failure restarts an idle server and checks again; a busy server is never restarted, but a wedged
one (its session listing never answers) is idle once no round is attached. What still
fails names the path to allow in `opencode.jsonc` — an owner edit; their reviews are skipped and
logged `review: skipped, codex unavailable` until then.

## Plan close

Once, when SKILL.md "Lifecycle" step 7 lets the plan close, by the orchestrator holding the plan,
after any gate runner has handed back and exited:

0. Run the alignment audit: drift shows across landings, not in one review. Codex reads, over a
   read-only worktree of the plan's last landed SHA, the plan's Requirements and the rules of
   the areas its items' Covers cite (a legacy plan: its Rules fields) — on the work tool the store's
   specs (`work find --kind spec <area>`, then `work show <SPEC>`), off it the repo's rules file for the area —
   the landed commits
   (`git log --grep` of each item ID) and the log's
   `Deviation:` lines, by the verbatim prompt
   `~/.claude/skills/codex-review/templates/alignment-audit-prompt.txt`: `~/.claude/skills/bees/scripts/bees-review-worktree <repo> <last-landed-sha> ~/.claude/skills/codex-implementor/scripts/codex-round review -C '{}' --repo <absolute-plan-folder> -p <filled-audit-prompt> -e high -u AUDIT -o <absolute-plan-folder>/work/review-AUDIT-r1.txt`,
   with the prompt filled in with the absolute plan and log paths; one discovery round, no recheck. When codex
   is unavailable it is never skipped: a `bee-opus-high` runs it from
   `~/.claude/skills/bees/scripts/bees-brief --work <plan>/work --kind review --units AUDIT`, stdin pointing at that prompt and naming the target
   SHA, rules, commits and log. Route each `AL-<n>` finding, never fix it: one a rule backs → a
   finding naming its Rules (SKILL.md "Intake"); one no rule covers → a finding with Rules `none`, or a question only when the owner must decide (SKILL.md "Intake"). Log
   `[AUDIT] review: <n> findings → rows <ids>, Q<ids> (<file>)`.
1. No lane may still be reserved by this plan's units: land its work, or save it to `keep/<item>`
   and return the lane detached at the target tip ([markdown-route.md "Deferral bookkeeping"](markdown-route.md#deferral-bookkeeping)),
   then release the lane's reservation; a lane kept for an owner question is named in the report.
2. Run the open-ticket check of `plan` skill "Deleting a plan", omitting the tickets step 5 closes
   (the plan's own task and the tickets it holds), then compose the report, naming any hold the
   check found, and keep it in the status file until it is sent.
3. Stop the OpenCode server with `opencode-preflight --stop`, which stops only an idle one;
   otherwise record why it remains running.
4. Send the report.
5. On the work tool, close the plan's task (`work close <ID>`), with any ticket it holds whose
   changes landed.
6. Rerun the full open-ticket check of `plan` skill "Deleting a plan" now that those tickets are
   closed, and delete the plan folder, `work/` included, only if it is clear. If an open ticket
   still links into it, the folder stays for the owner: write `Stage: closed` to its `status.md`
   and clear the unfinished close step from Now, so `bees_plans` no longer lists it. No commit records the close.

Until the folder is deleted, Now names the next unfinished close step. The sent report, the closed
task and the landed commits are the durable completion record.

The report (about 10 lines) comes from the checklist, the status file and the log: the items
landed with their SHAs (`git log --grep '<ID>'`); the findings and their fix units (the log's
`review:` lines, the fix units' recheck `review:` lines); the findings added; the alignment audit's findings and the rows and
questions they became; the
rework count — findings whose fix changed an item that already depended on the faulty one and had
landed; and whether the server was stopped or why it remains running.
