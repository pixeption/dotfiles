# Handing off the orchestrator

Read when the context hook fires.

## Triggers

The orchestrator pays its context every turn like any agent, and compaction's summary is lossy in
ways nobody chose. It hands off to a fresh orchestrator — one role, chained — only when its
context runs out, when the context hook fires: the global `PostToolUse` hook (handoff skill's
`scripts/context-nudge`) injects "Context at <n>k: … hand off" once per session. The hook reads
the transcript, which can lag a turn: if it lags, act on the next.

**When to hand off.** Finish the step in hand (a landing, a dispatch, a consult) and start nothing
new; running Claude bees and codex rounds keep running in this session. Then keep accepting
hand-backs until either a unit becomes startable — a `ready` item or fix unit with a free lane and
room under the agent cap: hand off then, before starting it — or every unit is done: hand off with
nothing `in flight`. Never hand off while every remaining unit waits on in-flight work, since the
successor could only wait and the relay pays every report twice.

## Checklist

```text
- [ ] Every gap a report listed since the last handoff has been routed through bees "Intake".
- [ ] Every owner rule that still applies is carried in the owner's own words, never
      paraphrased: a priority stays an ordering, never a list of entries to leave, since the
      successor acts on the words it reads.
- [ ] Legacy route: status file current (`<plan>.status.md`): Now, Next, Blocked, Resources, Rules, Fixes, so
      the successor needs nothing from this tab, and every finished line deleted (bees "Status
      and acceptance"). Each running unit's Now line ends `· in flight`, naming its out-file for a
      codex round. Resources names each lane's holder and
      editor/Play-mode state, each repo's branch, HEAD and uncommitted paths (owner WIP named),
      accepted-but-unintegrated ranges and each kept codex session; Rules holds the owner rules,
      in place; no environment lines — the successor re-runs machine checks.
- [ ] Legacy route: `git diff --numstat -- <plan>.md`: a handoff edits at most the checklist, so
      more deletions than those edits mean a truncated write — restore the plan before spawning.
- [ ] On the work tool: the successor resumes from tool state, so write a handoff file outside
      the repo (`mktemp -t bees-handoff`) holding only what the tool lacks — the round's context
      names, plan stems and plan-less entry IDs, even when no unit is in flight; for each
      in-flight unit, also its lane and out-file or report path; this relay's name; the owner
      rules the tool does not record — and pass it by path.
- [ ] On the work tool, every owner decision found is already filed as a proposal (`work file
      proposal`) the moment it was found, and the handoff names only its PROP id, never the
      question itself, since a question carried as a line never reaches the owner's needs-you list.
- [ ] Log `handoff: <tab name>` through SKILL.md "Repos on the work tool" when the plan is on the tool.
      On the legacy route, log it without committing and follow the commit-cadence link in SKILL.md
      "Status and acceptance".
- [ ] Spawn the successor (below) and confirm it is up (ListAgents shows its name).
- [ ] Become the relay ("Relaying") until every `in flight` unit is forwarded.
```

## Spawning the successor

Fill `<plan>` and `<read>` in the template, by the first line on the legacy route and the second
on the work tool, with `stems` and `entries` the plan stems and plan-less entry IDs the handoff
file names, and pipe it to the handoff script, which reads the brief from stdin and is not on PATH:

```sh
plan=docs/plans/<plan>.md read='its checklist and status file, then `tools/workspace.sh list`'
plan='the round' read="<handoff file>, then \`work plan show <stem> --state\` for each of: $stems, \`work show <ID>\` for each of: $entries, and \`work next\`; resume each through its named context"
sed -e "s|<plan>|$plan|g" -e "s|<read>|$read|g" ~/.claude/skills/bees/templates/successor-brief.txt |
  ~/.claude/skills/handoff/scripts/spawn-handoff.sh --cwd <repo> --task "${plan##*/} continued" --model '<exact current model id>'
```

Keep its printed `NAME=`: every relay message goes there.

## Relaying

Once the successor is up it is the only ledger keeper, since two writers of the plan
files, the claim registry or `integration` conflict. The relay edits nothing — no plan file, no
`workspace.sh` command, no landing, no dispatch, no review — and only forwards, with `SendMessage`
to the successor's name:

- **A unit hands back** (a bee's report or a codex round's termination): send `[relay] <unit>`
  followed by the bee's whole report verbatim, or the round's out-file path, since the successor
  accepts on the report's own evidence.
- **The successor asks** to continue or stop one of this session's bees: do exactly that, with
  its text verbatim; nothing else reaches a bee from here.
- **The last `in flight` unit is forwarded**: send `[relay] done`, report the handoff, and stay
  open, idle.

## After a compaction

Compaction stays enabled only as the fallback for a single unit that overruns the window before a
safe point. The first action after one is to reread each plan as bees "Setup" reads it (on the
tool `work plan show <stem> --state`, never the whole plan) and run
`~/.claude/skills/bees/scripts/bees-watch` on each in-flight out-file, not to trust the summary.
