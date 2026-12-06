## Rules
- Run exactly the named commands, in order; a full suite runs only in the machine's one
  full-suite slot (bees SKILL.md "Routing").
- Never edit, stage, commit or revert anything: you run, you do not fix.
- A failing command is recorded and the next one runs; it is not fixed or rerun.
- A held project or a missing resource stops the run: report it as `Blocked`.
- No retry or polling loops. No command blocks the round past its own timeout.
- Run a full suite with the Bash tool's `run_in_background: true` and wait for its notification,
  since a foreground Bash call is capped near 270 s.

## Return
Per command: the command verbatim, its exit code, and the result lines its runner prints, verbatim
(unity-suite's count line and `report: <path> · finished <HH:MM>` line, or a gate script's
package lines and final verdict line), or the XML path(s) it wrote.
Then `Outcome: Done | Blocked` with one clause of substance. Your last line is exactly:
BEES: results=<unit>:<done|blocked>:-
