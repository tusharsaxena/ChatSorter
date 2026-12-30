# Analysis — 20261231-014746

- **Addon:** Ka0s Chat Sorter 0.1.0
- **Verdict:** green
- **Commit:** 7649666 (build/2026-12-30-chat-sorter)
- **Previous run:** none, this is the first

## Headline

The first recorded run, after the whole-addon review and the first audit of 2026-12-31 and their fixes. Lint is clean in 134 files, 667 of 668 cases pass with
one skip and no failure, 36 of 36 budgets hold, and no function is above CCN 15. The suite on the WoW Forever profile gives the same count. Not a release run.

## Suites

| Suite | Status | Result | Artifact |
|---|---|---|---|
| lint | pass | 0 warnings / 0 errors in 134 files | [`lint.txt`](lint.txt) |
| tests (Retail) | pass | 667 passed, 1 skipped, 0 failed, 668 total | [`tests.txt`](tests.txt) · [`test-cases.md`](test-cases.md) |
| tests (WoW Forever) | pass | 667 passed, 1 skipped, 0 failed, 668 total | run beside it, so no artifact |
| perf | pass | budgets 36/36, and every timed row under its limit | [`perf.txt`](perf.txt) · [`perf.json`](perf.json) |
| complexity | pass | 27126 NLOC, 3652 functions, average CCN 2.6, highest 15, no warning | [`complexity.txt`](complexity.txt) |

## What moved

There is no run to compare with. Against the figures in `tests/perf.lua` before the review, the ceilings of `windowFirstOpen`, `testModeToggle`, `tagsTabOpen` and `floatBurst40`
went up by 2 to 7% (the last by 5 client calls), and seven rows are new.

## Watch list

- **`learn_busy_longest`** (learning from a line of full length by a new sender) is the row closest to its limit: 0.13 to 0.17 ms of 0.2 on a busy machine, and it was over
  in one pair of runs made side by side while a game client ran. Learning did not change. Nothing was raised for it.
- No in-game capture exists yet. The figures are the headless doubles'.
