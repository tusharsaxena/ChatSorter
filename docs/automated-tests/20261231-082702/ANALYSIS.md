# Analysis — 20261231-082702

- **Addon:** Ka0s Chat Sorter 0.1.0
- **Verdict:** green
- **Commit:** 7337264 (feat/2026-12-31-review-audit)
- **Previous run:** [`20261231-082027`](../20261231-082027/), at 992ffcf

## Headline

Seven minutes after the run before, for LibKa0s v1.151.1. Lint is clean in 134 files, 722 of 723 cases pass with one skip and no failure, 38 of 38 budgets
hold on Retail, and no function is above CCN 15. The suite on the WoW Forever profile gives the same count. Not a release run.

## Suites

| Suite | Status | Result | Artifact |
|---|---|---|---|
| lint | pass | 0 warnings / 0 errors in 134 files | [`lint.txt`](lint.txt) |
| tests (Retail) | pass | 722 passed, 1 skipped, 0 failed, 723 total | [`tests.txt`](tests.txt) · [`test-cases.md`](test-cases.md) |
| tests (WoW Forever) | pass | 722 passed, 1 skipped, 0 failed, 723 total | run beside it, so no artifact |
| perf (Retail) | pass | budgets 38/38 | [`perf.txt`](perf.txt) · [`perf.json`](perf.json) |
| perf (WoW Forever) | over in some runs | every byte and call ceiling holds; `shareImport200` see below | run beside it, so no artifact |
| complexity | pass | 29046 NLOC, 3864 functions, average CCN 2.6, highest 15, no warning | [`complexity.txt`](complexity.txt) |

## What moved

- The library alone: four files of the save box. No figure of this addon moved with it.
- **A miss of the run before.** Its perf was read on Retail only. On WoW Forever the last words added to the shipped lists had put `rulesRebuild200` (2,336,456 bytes) and
  `shareApply200` (2,974,400 bytes) over their ceilings. They are 2,383,200 and 3,033,900 now.

## Watch list

- **`shareImport200`**, an import of 200 rules, against 32 ms: 26.9 here on Retail. On WoW Forever, run by itself four times on a busy machine, 27.6, 28.7, 31.9 and 35.1, so over once.
  Beside the test suite it was over too, and so was `shareApply200` (35.6; 19.6 to 26.2 by itself). Both happen only when a player presses the import button. No time limit was raised;
  read them again on a quiet machine before a release.
- No in-game capture exists yet. The figures are the headless doubles'.
