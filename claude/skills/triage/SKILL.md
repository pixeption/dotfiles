---
name: triage
description: Triages a repo's open findings in its work store — has the triager agent score each on effort, benefit, frequency and impact, then turns it into a bug or task, merges it into an open ticket, asks the owner or drops it, and reports every verdict. Use when the owner says "triage findings", "triage the backlog" or "triage".
---

# Triage findings

For a repo holding `.bees/config.json`. Load the `bees` skill first, since its "The work tool"
rules govern every write here, and set `WORK_ACTOR` as the `work` skill's "Claims" says. Set
`w=~/.claude/skills/bees/scripts/work`, the tool as bees runs it.

1. **Brief.** List the open findings and the earlier drops, so a dropped finding is not accepted
   again unchanged:

   ```sh
   { cat ~/.claude/skills/triage/templates/brief.txt
     "$w" find --kind finding
     printf '\nEarlier drops:\n'
     "$w" find --closed --kind finding | grep ' · dropped: '
   } > "${TMPDIR:-/tmp}/triage-brief.txt"
   ```

   Spawn exactly one `triager` agent whose brief is that file, and never a second unless the owner
   asks, since each one repeats the store reads; it checks the code through scouts, and the agent
   file holds everything else.
2. **Check → fix.** Every listed finding has exactly one verdict line in the agent's format (an
   `owner` line with its indented questions). Send a missing or malformed line back to the same
   triager (`SendMessage`) for those IDs only, since it already holds the context. Every merge
   target must be an open task or bug (`"$w" show <ID>`) or a finding marked `accept` in this batch;
   send an invalid merge back the same way, naming the valid targets. Repeat until every line passes.
3. **Apply**, accepts first, so a merge onto an accepted finding reaches its new ticket:
   - `accept <kind> <field>=<value>… <scores> — <reason>`:
     `"$w" update <ID> --kind <kind> --<field> <value>… --append "Triage <scores> — <reason>"`.
   - `merge <target>`: `"$w" close <ID> --dup <target>`, which moves its body into the target.
   - `owner`: `"$w" file ask "<the decision>" --for <ID> --questions $'<its questions>'`, which
     blocks the finding until the owner answers; the next triage reads the answer.
   - `drop <scores> — <reason>`: `"$w" close <ID> --drop "Triage <scores> — <reason>"`.
   - `waits`: nothing.
4. **Report** to the owner: one line per verdict, accepted tickets first with their new IDs, then
   the questions they now own.

Done when: `"$w" find --kind finding` lists only findings blocked by an open ASK (apply any verdict
it shows missed, then rerun it), and the owner has the report.
