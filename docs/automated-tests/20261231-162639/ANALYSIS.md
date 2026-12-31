# Analysis — 20261231-162639

- **Addon:** Ka0s Chat Sorter 0.1.0
- **Verdict:** green
- **Commit:** f0ed3d4 (feat/2026-12-31-audit-on-master)
- **Previous run:** 20261231-121235 (5b993f8)

## Headline

The run after the fixes of the second review and audit were joined with `master`, LibKa0s v1.152.0 came in, and the merge was reviewed. Lint is clean in 141 files, 852 of
853 cases pass with one skip and no failure, 39 of 39 budgets hold, and no function is above CCN 15. The suite on the WoW Forever profile gives the same count. Not a release run.

## Suites

| Suite | Status | Result | Artifact |
|---|---|---|---|
| lint | pass | 0 warnings / 0 errors in 141 files | [`lint.txt`](lint.txt) |
| tests (Retail) | pass | 852 passed, 1 skipped, 0 failed, 853 total | [`tests.txt`](tests.txt) · [`test-cases.md`](test-cases.md) |
| tests (WoW Forever) | pass | 852 passed, 1 skipped, 0 failed, 853 total | run just before, so no artifact |
| perf | pass | budgets 39/39 on Retail, and on WoW Forever just before | [`perf.txt`](perf.txt) · [`perf.json`](perf.json) |
| complexity | pass | 33026 NLOC, 4332 functions, average CCN 2.6, highest 15, no warning | [`complexity.txt`](complexity.txt) |

## What moved

57 cases more than on `master`'s last run, and 130 more than on the audit branch's. Five rows were measured anew, since the pages hold both sets of features: test mode, the first opening of
the Rules tab and of the Tags tab, the Tags tab's draw, and a burst on the floating buttons. Each is the larger client's figure plus 2%.

## Watch list

- **`shareImport200` and `rulesRebuild200`** against 32 ms: up to 36 and 35 while other sessions used the machine, and under it in the last runs. The import took the same time on the audit
  branch alone. Read them again on a quiet machine before a release.
- No in-game capture exists yet. The figures are the headless doubles'.
