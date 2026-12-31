# Analysis — 20261231-121235

- **Addon:** Ka0s Chat Sorter 0.1.0
- **Verdict:** green
- **Commit:** 5b993f8 (feat/2026-12-31-languages-one-bar)
- **Previous run:** 20261231-014746 (7649666)

## Headline

The run after the language filter, the joined bar with its list, the broker and the rules for addon lines, with their reviews and fixes. Lint is clean in 141 files, 795 of
796 cases pass with one skip and no failure, 37 of 37 budgets hold, and no function is above CCN 15. The suite on the WoW Forever profile gives the same count. Not a release run.

## Suites

| Suite | Status | Result | Artifact |
|---|---|---|---|
| lint | pass | 0 warnings / 0 errors in 141 files | [`lint.txt`](lint.txt) |
| tests (Retail) | pass | 795 passed, 1 skipped, 0 failed, 796 total | [`tests.txt`](tests.txt) · [`test-cases.md`](test-cases.md) |
| tests (WoW Forever) | pass | 795 passed, 1 skipped, 0 failed, 796 total | run beside it, so no artifact |
| perf | pass | budgets 37/37 on Retail, and on WoW Forever beside it | [`perf.txt`](perf.txt) · [`perf.json`](perf.json) |
| complexity | pass | 31058 NLOC, 4123 functions, average CCN 2.5, highest 15, no warning | [`complexity.txt`](complexity.txt) |

## What moved

128 cases and 471 functions more. Memory or call ceilings went up for the Floating buttons page (a broker tab, and a box for each of three new tags), the Tags tab (a third view),
the first opening of the Rules tab (*Look at* and the addons), test mode, and a burst on the floating buttons, which now writes the broker's title too. Each is
the larger client's figure plus 2%, with its reason in `tests/perf.lua`. New is a burst of 1,000 addon lines, each now asked of the rules.

## Watch list

- **`learn_busy_longest`** is still the row closest to its limit, and was over 0.2 ms while several agents used the machine. Alone it is under.
- **`rulesTabType200`** is at 99% of its memory ceiling on WoW Forever.
- No in-game capture exists yet. The figures are the headless doubles'.
