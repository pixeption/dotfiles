<once per plan, after the Requirements table:>

| Requirement | Items |
|---|---|
| R1 | STEP-07 |
| R2 | STEP-08 |
| R3 | STEP-07 |

<then each item:>

### STEP-07 · <title>

**Covers:** R1, R3, GAME-04 · TASK-199
**Approach:** `Board.OnSolved` (`Game/Assets/Board.cs`) loads the next puzzle at once, so the picture never shows; await `RevealView.Play` before `LoadNext`, keeping the save before both, since GAME-04 orders it. Guidance: <package> CLAUDE.md "<heading>".
**Tests:**
- R1: the next puzzle loads only after the reveal — `case in BoardFlowTests`
- R3: `existing SaveOrderTests`
- `--filter "BoardFlowTests|SaveOrderTests"`
**Score:** 3
Done when: the Tests pass and every named non-test check holds.
