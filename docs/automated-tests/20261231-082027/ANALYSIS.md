# Analysis — 20261231-082027

- **Addon:** Ka0s Chat Sorter 0.1.0
- **Verdict:** green
- **Commit:** 992ffcf (feat/2026-12-31-review-audit)
- **Previous run:** [`20261231-014746`](../20261231-014746/), at 7649666

## Headline

The run after the save boxes and the fixes of the second review and audit. Lint is clean in 134 files, 722 of 723 cases pass with one skip and no failure,
38 of 38 budgets hold, and no function is above CCN 15. The suite on the WoW Forever profile gives the same count. Not a release run.

## Suites

| Suite | Status | Result | Artifact |
|---|---|---|---|
| lint | pass | 0 warnings / 0 errors in 134 files | [`lint.txt`](lint.txt) |
| tests (Retail) | pass | 722 passed, 1 skipped, 0 failed, 723 total | [`tests.txt`](tests.txt) · [`test-cases.md`](test-cases.md) |
| tests (WoW Forever) | pass | 722 passed, 1 skipped, 0 failed, 723 total | run beside it, so no artifact |
| perf | pass | budgets 38/38 | [`perf.txt`](perf.txt) · [`perf.json`](perf.json) |
| complexity | pass | 29046 NLOC, 3864 functions, average CCN 2.6, highest 15, no warning | [`complexity.txt`](complexity.txt) |

## What moved

- 55 more cases, 212 more functions and 1920 more NLOC, tests included.
- Two budget rows are new, `shareApply200` and `floatFirstBuild`.
- `learn_busy_longest` is held to its bytes and its one client call. Its time is only printed (CS-B08).
- The ceilings of `tagsTabOpen` and `tagsTabDraw2000` went up for the save box of the tag's name (CS-B02). The reason for each figure stands in its commit.

## Watch list

- **`shareImport200`**, an import of 200 rules, is the row closest to its time: 27.4 ms of 32 here. On a busy machine it was over in some runs, before the last fixes too.
  It happens only when a player presses the import button. Its limit was not raised; it is to be read again on a quiet machine.
- `modules/Learn.lua` and `tests/test_rules_tab.lua` are over 1000 lines and accepted, with what to move out next in `RESULTS.md`.
- No in-game capture exists yet. The figures are the headless doubles'.
