# Execution plan

Each step ends with both test profiles green and `luacheck` clean. No two groups share a source file.

| Order | Items | Work | Needs |
|---|---|---|---|
| 1 | CS-B01 | The mute's length as an argument, with a test | |
| 2 | CS-B03 | The floating buttons a frame after the login, with a test | |
| 3 | CS-B05, CS-B12 | The tooltip's unit; the idle warm-ups, timers and timing section, or the sentence that leaves them out | |
| 4 | CS-B02, CS-B08 | `tests/perf.lua`, `docs/performance.md` and the register row, measured on both clients last, since steps 1 to 3 move figures | 1, 2, 3 |
| 5 | CS-B04, CS-B06, CS-B07, CS-B09, CS-B11 | The documents, and the message in `tests/test_disabled.lua` | 2, 3 |
| 6 | CS-B10 | The Disposition, with the recorded run of the four suites | 4, 5 |

For the owner, and blocking nothing: the three register rows marked as the builder's call, and CS-B08's choice between counts and a wider limit.
In the game: TAGS-7 and PANEL-10 once extended, and a login with the floating buttons on.

No finding is graded High.
