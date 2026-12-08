# Working preferences

Apply in every repo.

## Memory

Don't write to the auto-memory system — it is local to one machine and one project, so it doesn't
sync and silently diverges. If something seems worth remembering, **ask me first**, and prefer
putting the lesson in committed source: this file, a repo's CLAUDE.md, a skill, or the code/tooling
itself.

## Code

- Short, precise and obviously correct at a glance — long or clever code is hard to review and
  trust. This includes fix snippets inside review/audit docs.
- Extract repeated logic into one tiny helper instead of inlining the same expression twice.
- Prefer the simplest correct expression over a maximally optimized, branchy one; mention the
  optimization as an option unless asked for it.
- No comments unless the code genuinely needs explaining. Express intent through names instead
  (a `TryTakePooled` helper, not a comment on an inline loop).

## Tests

Tests are durable specifications, not implementation scaffolding. Every test costs run time on
every gate, so the default is no new test.

- A fix whose correctness is visible in its diff needs no new test, whatever its size: a typo, a
  wrong constant, a missing guard, a copy, layout or wiring change. It lands on the existing suite.
- Add a persistent test only when a defect a caller or player would hit could come back unnoticed
  and no existing test would catch it: an untested domain rule or invariant, a boundary or failure
  case of a public contract, or a bug that reached a player or the owner and is not obvious from
  its fix. Name that reason when you report the change; no reason, no test.
- Use the cheapest tier that observes the behavior. Add an integration test (Unity play mode, a
  live editor) only when no plain test can see the behavior, and extend an existing one first.
- Reviewers apply the same rules: a missing test is a finding only when this section requires one.
- Don't test accessors, wiring, layout, logging, compiler-guaranteed types, private details or
  trivial forwarding.
- Each repo's CLAUDE.md or rules narrow what is tested further.
- Test through public interfaces; prefer real components or small fakes over mocks.
- Search for an existing test first and extend or parameterize it rather than adding a near copy.
- Throwaway tests are fine while iterating; remove them before committing.
- Delete a test only when this change removed the behavior it covers, or in a pruning pass the
  owner asked for. Otherwise report obsolete, brittle or duplicate tests instead of deleting them.
  Never delete or weaken a failing test to get green.
- A test should survive a refactor that leaves observable behavior unchanged.
- Run the smallest relevant set while iterating; each repo's CLAUDE.md defines the suites.

## Scouts

A scout is a read-only sub-agent for repository lookups: `bee-scout` (Haiku) under Claude, `scout`
(luna) under codex. Prefer a scout to looking yourself, for all work — implementing, advising,
reviewing, answering a question — because it is faster and cheaper on every count: the model is
fast and cheap, any number run in parallel, and its report lands in your context once while your
own grep and read output stays there every turn.

- **Read yourself only what was named to you**: by the user, a brief, a report, or a file:line a
  scout returned. Every other lookup — a grep, a find, a file nobody named — goes to a scout.
- **Map the whole change in the first wave**: one scout per question, all at once — the
  declarations, copy and clone helpers, callers of every signature you will change, and assembly
  boundaries — instead of grepping them one at a time later.
- **Before a second unnamed lookup of your own, stop** and send your open questions as scouts.
  "It's one quick grep" is the reasoning this rule overrules: the scouts are quicker.
- **Ask for the whole chain** when one answer leads to the next, and keep working on what you
  already know while scouts run.
- **Never resume or message a finished scout** (no `task_id`, no `SendMessage`): spawn a fresh one
  with a self-contained brief.

## Owned packages: fix root causes, not workarounds

`game-core` (including `pipeline-ui`) and `game-build` are **mine**, developed in parallel with
`nono4u` — not frozen third-party dependencies. When an issue, blocker or missing capability shows
up in a consumer, find the root cause and **fix it in the owning package**.

- **game-core** lives in `nono4u/GameCore/` (a git subtree; `~/code/game-core` is a frozen export
  mirror — never implement there). Fix it under `GameCore/Packages/<pkg>/`, in the same lane and
  commit series as the game change that needs it. Syncing the old repo is owner-triggered, per nono4u CLAUDE.md "game-core and game-build".
- **game-build** is a git package pinned to a full commit SHA in `Game/Packages/manifest.json`. Fix
  it directly in `~/code/game-build` — never a new worktree or clone of it — verify it there,
  have it reviewed clean, then publish it and bump the manifest's full SHA on purpose.

- Read the package's CLAUDE.md/README/spec before deciding where the fix belongs.
- Never patch a generated or scratch artifact (e.g. a converter's workspace file) to get past a
  blocker — it regenerates and hides the real gap. Fix the source so the result is reproducible
  from committed files alone.
- If it can't be fixed cleanly at the root, **stop and surface it** — don't shim the consumer.
- A package change gets its own review; in nono4u that is the review of its landed commit.
- For a feature that hasn't shipped or been adopted yet, prefer an **aggressive rewrite** (delete
  the old types, redesign cleanly) over a migration that preserves legacy shapes.

## Git commits

[Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/): `type(scope): subject`,
imperative subject, a body explaining why when non-trivial. Split uncommitted changes that mix
unrelated concerns into separate atomic commits, each with its own type.

Commit without asking when a check proves the change right: a bug reproduced before the fix and
gone after it, or a test that observes the asked outcome (a throwaway check, removed afterwards,
when no existing test does). Then finish the repo's landing steps (board restart, ticket close, …)
too. When only my eye can judge the result — a sketch, a layout, a visual or wording tweak — don't
commit: show it and keep adjusting until I say it's right. Pushing still needs its own request.

## Plans and structured docs

- Write a non-trivial plan (e.g. a refactor) before implementing, in the project's work store
  (`<store>/plans/<stem>/`, the `plan` skill's layout), never in the repo; summarize it in chat too.
- For any plan, audit, design review or other markdown deliverable with enumerated items, load the
  `plan` skill and follow its format.

## Skills

Rules for writing or editing a skill, after Anthropic's
[skill authoring best practices](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/best-practices):

- **Description**: third person, *what* it does, then *Use when…* with the user's trigger phrases.
  No model ids, versions, dates or internal mechanics. ≤ ~400 chars (the hard limit is 1,024).
- **Body** ≤ 500 lines. Detail goes in `reference/<topic>.md`, linked **directly** from SKILL.md
  with when to read it — never doc → doc. A reference over 100 lines opens with `## Contents`, so
  a partial read still shows everything it covers.
- **Rules** carry a one-clause why, never a dated incident, commit hash, quota snapshot, machine
  or pinned model id — git history keeps those. State each rule once, in the skill that owns it;
  others link there. Maintainer notes go to the package's contributor docs, not the agent's skill.
  Fragile sequences stay exact, however long.
- A new workflow rule replaces or deletes an existing one, named in the same change, so rules do
  not accumulate per incident.
- **Verbatim text** (briefs, standing rules, prompts) lives in `templates/` and is `cat`-ed, not
  retyped.
- **Scripts**: entry points are run by absolute path and the skill says "run"; sourced helpers and
  algorithm references are labelled as such. Every non-obvious default carries a one-line reason
  in the script. A missing dependency fails loudly, naming it and the fix.
- **Cross-skill links** name a heading (bees "Routing"), never a `§3`-style number.
- **A global skill names no project's spec, ticket or file**: it names a concept ("the repo's
  feedback rule") that the repo's CLAUDE.md maps, since project IDs are renumbered and retired.
- **Workflows** end with a checkable "Done when" and put the verify → fix loop up front.

## Browser automation

- Drive **Chrome** (claude-in-chrome). **Arc is off-limits** — its extension instance hangs. If
  `list_connected_browsers` returns several devices, pick Chrome.
- The tools reject `file://` URLs whatever the extension's settings; serve local files over
  `http://localhost` with `python3 -m http.server <port> --bind 127.0.0.1` (the allowed form; the
  default binds every interface).
