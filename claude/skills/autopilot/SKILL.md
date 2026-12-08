---
name: autopilot
description: >-
  Runs one autonomous round of a repo's delegated work on the work tool: selects the ready bugs and
  tasks in the order the repo's CLAUDE.md "Autopilot" section sets, runs them until usage runs out,
  runs the repo's end-of-round steps, prints the digest and chains the next round. Use when the
  owner types /autopilot.
---

# Autopilot

Read the `## Autopilot` section of the repo's CLAUDE.md first. It holds everything repo-specific:

- **Branch**: the checkout the round runs from, and where it lands if that differs.
- **Gate**: the repo's gate (its concept table's `gate` row), or none.
- **Selection**: the order on top of `work find --ready`, using the rules below that it names.
- **End of round**: steps run after the digest, before the successor (push, build, `/playtest`).

With no such section, stop and tell the owner it is missing, since a guessed branch or gate lands
work in the wrong place. Then load the `bees` skill and follow its "Round" section from that
branch, on the tool (bees "The work tool").

**Delegation**: every eligible `bug` and `task`. Spec changes and owner feedback stay with the
owner, because they change the rules the round works by: file or ask them and carry on.

## Selection

The selection is `work find --ready`, in its order (the config's severity field), unless the
section asks for any of these rules, applied in this order:

1. **Owner tag filter**: drop tickets whose `fields.tag` is the named tag (from
   `work find --ready --json`), since the owner does them.
2. **Can-start skip**: Before ranking, apply the can-start and owner-authorization rules the section cites. Skip any ticket that cannot start now, even if it is Ready and untagged, so it never starts or holds back eligible work.
3. **Priority groups**: rank by the groups the section lists (e.g. `next`, then other bugs, then
   other work).
4. **Area order**: within each group, order by the area list the section cites, with any mapping
   it gives (e.g. spec links to an area); eligible categories the list does not name come after
   the listed areas.
5. **Tie-break**: severity, then ticket ID.

## Owner questions

**Never ask the owner unprompted during a round**, because a question stalls every lane on one
reply: file it as an ASK for its ticket (`work file ask`, bees `reference/briefs.md` "Consults")
and carry on.

**When the owner asks to see the questions** (`work find --kind ask`), first dispatch every
startable unit so no lane waits on the reply, then ask them with the interactive question tool,
four per call: header the ASK ID, the decision in the question, the default first and marked
"(Recommended)". Record each answer with `work reply ASK-n --q N --pick K --owner`; an answer that
fits no option is reread, and asked again with options that tell its readings apart. A question
with no options is asked for a free-text answer, recorded with
`work reply ASK-n --q N --other "answer" --owner`.

## End of round

When the round stops, print the digest: the repo's concept table's `digest` row, with the round
start date; with no such row, `work find --closed --since <round start date>` (what landed),
`work find --claimed` (what is in flight) and `work find --kind ask` (what waits on the owner). Run the section's end-of-round steps; a refused push or dispatch is reported, never forced.

Then, with Claude usage left and unless the round stopped because nothing was eligible, chain the
next round as a bees successor (bees reference/handoff.md "Spawning the successor", work tool
route): write its handoff file with the owner rules this round was given, in the owner's own
words, since a paraphrase changes them (a priority stays an ordering of what runs first, never a
list of entries to leave), and spawn it with this session's exact model id. Create and populate
the handoff file with the owner's rules verbatim and any in-flight units, then set `handoff` to
its absolute path before running this block:

```sh
: "${handoff:?Set handoff to the populated handoff file before launching}"
plan='the next /autopilot round' read="$handoff, then \`work find --ready\`"
{ sed -e "s|<plan>|$plan|g" -e "s|<read>|$read|g" ~/.claude/skills/bees/templates/successor-brief.txt
  echo 'After reading the handoff, invoke `/autopilot` and follow it for this round. Apply the inherited owner rules exactly as written; an owner priority changes the order of eligible work without excluding the rest.'
} |
  ~/.claude/skills/handoff/scripts/spawn-handoff.sh --cwd "$(git rev-parse --show-toplevel)" \
  --task autopilot --model '<exact current model id>'
```

## Done when

The digest is printed, the section's end-of-round steps ran or their failure is reported, and the
next session is spawned or the reason it was not is stated.
