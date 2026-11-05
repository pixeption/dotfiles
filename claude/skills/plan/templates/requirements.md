## Requirements

<what the owner wants, one row each, in plain words: no items, scores or code>

| ID | | Requirement | Why | Check |
|---|---|---|---|---|
| R1 | must | A solved puzzle shows its picture before the next one loads. | the reveal is the reward | test |
| R2 | prefer | The reveal lasts about a second, never blocking a tap to continue. | players replaying want speed | review: owner |
| R3 | must | Saving a solved puzzle keeps GAME-04's one-write order. | a reveal must not reorder saves | existing `SaveOrderTests` |
