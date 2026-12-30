# Execution plan

Each step ends with both test profiles green and `luacheck` clean.

| Order | Items | Work | Needs |
|---|---|---|---|
| 1 | CS-A10, CS-A11, CS-A18, and the limits in CS-A07 | Ask the owner: visibility for the floating buttons, how long ads are kept, the buttons' drag without a handle, and whether time limits may fail the perf run | the owner |
| 2 | CS-A01, CS-A04 | Move the login work to the idle queue and keep saved-data timers out of combat | |
| 3 | CS-A02, CS-A03 | Link tooltip placement and the notification list's fade, with tests | |
| 4 | CS-A05, CS-A06 | Both steppers to the library, measured with the kit | 2 |
| 5 | CS-A07, CS-A08 | The perf scenarios and `docs/performance.md` | 1, 4 |
| 6 | CS-A09 | Close the two gaps in the disabled suite, and try each against a broken stand-down | |
| 7 | CS-A15, CS-A17 | `.pkgmeta` line and the quirks block | |
| 8 | CS-A12, CS-A13, CS-A16, CS-A18 | Documents, with the owner's answers from step 1 | 1 |
| 9 | CS-A14 | The badge's link, with the first recorded test run | the run |

In the game, for the owner: a link's tooltip near each screen edge, the notification list's fade, and a login with many
rules. Nothing here blocks further work. No finding is graded High.
