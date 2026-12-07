# Review policy

Read before briefing any reviewer or choosing one.

## Pairing

Codex only reviews (SKILL.md "Routing"), so no model checks its own habits:

| implementor | reviewer | slot |
|---|---|---|
| Claude (`bee-opus-*`) | codex via `codex-review` (`~/.claude/skills/codex-implementor/scripts/codex-round review -m openai/gpt-6.2-sol`, effort per SKILL.md "Routing", CLI fallback) | one (background) |

When codex is unavailable (both channels down or a usage limit), the review is skipped and logged
`review: skipped, codex unavailable`.

## Once per unit

| What | Review |
|---|---|
| Every expanded plan, bar the skip in [`plan-lifecycle.md`](plan-lifecycle.md) "Planning a plan" | one discovery round in plan-review mode, over all its items |
| Every item, a production diff of five lines or fewer included | one codex review of its landed commit, in the background (SKILL.md "Status and acceptance"); its findings become Fixes lines |
| Every fix unit | fix → recheck before it lands (SKILL.md "Fixes"), skipped and logged only when codex is unavailable; then the repository's landing-review rule (nono4u PROC-10) |

Code reviews check the change against the item's section, the requirements its Covers names and
its Tests (a legacy item: its brief fields; a batch item: its quoted row); a plan-less entry's,
against the entry's Description and the specs it is governed by, with their Checks. The reviewed SHA is the landed
SHA, and its verdict is the item's `review:` log line. A recheck runs through `bees-round recheck`
(without a round context, `"$HOME/.claude/skills/bees/scripts/bees-review-worktree" --key "$review_key" "$repo" "$fix_sha" "$HOME/.claude/skills/codex-implementor/scripts/codex-round" review -C '{}' -p "$prompt" -o "$output" -s "$session"`; `review_key` and `TMPDIR` must match the session being resumed, `prompt` and `output` are absolute paths, and the first recheck omits `-s "$session"`), never
`codex-round -C <fix lane>`, because a codex session is pinned to the review worktree's path.
Recheck 1 of a fix unit starts a fresh session pointed at the review file; every later recheck of
that fix unit resumes the previous round's session (codex-review "One session for the whole loop").

## The review

What a reviewer checks and how it reports — findings, severity, what blocks, the rules it reads,
`Deviation:`, the journey check, the test budget, the BEES line — is stated once, verbatim, in
[`templates/standing-rules-reviewer.txt`](../templates/standing-rules-reviewer.txt): every Claude
review brief carries it and every codex code review prompt points at it (a brief or plan review:
codex-review "Prompt shape"). Only three things block, since
review cycles spent on findings that change nothing a player sees are the cost this bounds. Beyond
it:

- A reviewer is fresh, read-only, holds no resource, and is never the implementor of the unit.
- It covers a **quiescent tree** — an item's is the detached worktree at its landed SHA — never
  while another agent edits the same domain.
- Accepting a new document key, command or config surface is proven **through the real path**
  (apply/export/run, or an existing end-to-end test), not only by a helper's unit tests.

## Rechecks and the end of the loop

A recheck is **targeted**: the brief carries the fix commit range; the reviewer verifies the listed
findings from that diff and its stored rationale, reviews the delta and its dependencies for what
the fix itself introduced, and re-reads nothing else. It returns `Fixed / Partial / Open /
Regressed` id lists plus new findings continuing the id sequence. A finding closed by evidence or
a reasoned disposition, with no change to the reviewed artifact, gets no recheck (SKILL.md "Fixes");
a changed artifact — code, prose, prompts or configuration — gets this targeted recheck. No sub-agent but a scout in a
recheck; a codex recheck runs `~/.claude/skills/codex-implementor/scripts/codex-round review --no-subagents`.

Under bees, an ordinary item gets one landed-commit discovery review; its findings become Fixes. A
fix unit gets targeted rechecks until clean, with no holistic final pass, then the repository's
landing-review rule (SKILL.md "Fixes"). Keep the churn check: a
finding regressed twice, or new Critical or Major findings in the same area two rounds running,
stops the loop for an advisor (briefs "Consults"), who judges them against the reviewer's severity
bar and decides between closing them, one redesign unit, or the owner.
