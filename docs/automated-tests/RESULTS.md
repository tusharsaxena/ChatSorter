# Automated test results

<!-- Regenerated whole by tests/_kit/run-automated-tests.sh on every run. -->
<!-- This file is OVERWRITTEN IN PLACE — the git history of this one path is the trend line. -->
<!-- Everything here is generated EXCEPT the watch list's Disposition column. -->

One row per run. The frozen evidence for each is in the dated folder beside this file;
the analysis of a given run is its `ANALYSIS.md`.

**`lint` and `tests` gate the run and gate the commit** (`testing-§4`).
**`perf` and `complexity` never fail a run and never block a commit** — they are recorded,
read and compared, not thresholded (`performance-§9`, `performance-§10`).

**The tag is gated on all four suites at `pass`, plus zero functions above CCN 15**
(`automated-tests-§3`, *The release gate*), evaluated by `/dev-copilot:bump-version` from the
`manifest.json` the release run writes — not by this script, whose exit code is unchanged.

A `skip` is a suite that did not run at all. It is never a pass, and at the release gate it is
**NOT EVALUATED** rather than passed: install the tool and re-run. A `—` is a suite that was
not selected, which is a different fact again.

The **Tests** cell reads `passed/skipped/total`.

**Commit** is the short sha the run measured and **Tree** is whether that tree was clean at the
time. Both are read from git by the runner; neither is ever typed. A **dirty** row measured bytes
that no sha can bring back, so it is kept as an experiment honestly labeled rather than dropped —
and a release record is refused outright on a dirty tree, so no release row can be one.

A row reading `unknown` in both cells was recorded before the runner emitted them. That is what
the record holds about those runs — it is not `clean`, and it is not reconstructed from git
archaeology, for the same reason a skip is never a pass (`automated-tests-§4`).

| Run | Commit | Tree | Version | Lint w/e | Files | Tests | Perf | NLOC | Funcs | Avg NLOC | Avg CCN | Max CCN | CCN warn | Verdict |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [`20261231-121235`](20261231-121235/) | `5b993f8` | clean | 0.1.0 | 0/0 | 141 | 795/1/796 | pass (budgets 37/37) | 31058 | 4123 | 6.9 | 2.5 | 15 | 0 | **green** |
| [`20261231-082702`](20261231-082702/) | `7337264` | clean | 0.1.0 | 0/0 | 134 | 722/1/723 | pass (budgets 38/38) | 29046 | 3864 | 6.8 | 2.6 | 15 | 0 | **green** |
| [`20261231-082027`](20261231-082027/) | `992ffcf` | clean | 0.1.0 | 0/0 | 134 | 722/1/723 | pass (budgets 38/38) | 29046 | 3864 | 6.8 | 2.6 | 15 | 0 | **green** |
| [`20261231-014746`](20261231-014746/) | `7649666` | clean | 0.1.0 | 0/0 | 134 | 667/1/668 | pass (budgets 36/36) | 27126 | 3652 | 6.7 | 2.6 | 15 | 0 | **green** |

## Test suite

**796 cases** — 795 passed, 0 failed, 1 skipped. The generated inventory
[`20261231-121235/test-cases.md`](20261231-121235/test-cases.md) is the authority on which cases existed at this run;
`docs/test-cases.md` is that same list at HEAD.

Moved **668 → 796** since the previous run.

**1 case(s) reported a `skip`.** A skip is counted in the total and never in `passed`, and at
the release gate it is NOT EVALUATED rather than passed (`automated-tests-§3`).

## Lint

**0 warnings / 0 errors over 141 files** (`luacheck .`).

Read that figure with its scope attached: `.luacheckrc` excludes 6 path(s) from it — `libs/`, `docs/audits/`, `docs/reviews/`, `docs/revendor/`, `_dev/`, `tests/_kit/` —
so nothing under them is in the count above. A `0/0` that never moves is partly a statement about
what was never looked at, which is why the exclusions are NAMED here on every run rather than left
to whoever thinks to open `.luacheckrc`.

## Perf

**7 scenarios** from `tests/perf.lua`; the measurements are in
[`20261231-121235/perf.json`](20261231-121235/perf.json).

| `scenario` | `iters` | `ms/iter` | `api/iter` | `bytes/iter` |
|---|---|---|---|---|
| `settingsRead` | 10000 | 0.00087 | 0.0 | 0.0 |
| `windowRender` | 2000 | 0.00958 | 0.0 | 344.0 |
| `cleanMessage` | 10000 | 0.02449 | 0.0 | 176.2 |
| `rulesNoMatch200` | 10000 | 0.00445 | 0.0 | 187.6 |
| `rulesMatch200` | 10000 | 0.00590 | 0.0 | 304.0 |
| `regexNoMatch` | 10000 | 0.01750 | 0.0 | 0.2 |
| `regexStepLimit` | 200 | 0.29504 | 0.0 | 3.2 |

**Frame budgets: 37 of 37 checks within budget** (`performance-§13`; the kit's
`perf_budget.lua`: ms against the budget times the machine factor, the other figures against
their ceilings).

| Check | Kind | Result | Figures |
|---|---|---|---|
| `windowFirstOpen` | frame | ok | `ms=3.721/32 bytes=1104957/1181800 api=346/353` |
| `windowReopen` | transition | ok | `ms=0.126/32 bytes=3419/3500 api=1/2` |
| `windowRender` | frame | ok | `ms=0.285/32 bytes=2955/3100 api=1/2` |
| `windowApplySettings` | frame | ok | `ms=0.323/32 bytes=3899/4000 api=1/2` |
| `testModeToggle` | transition | ok | `ms=6.296/32 bytes=806688/943000 api=131/131` |
| `reportDiagnostics` | frame | ok | `ms=1.634/32 bytes=84491/85300 api=5/6` |
| `simToggle` | transition | ok | `ms=2.570/32 bytes=645303/658300 api=161/173` |
| `settingsChatOpen` | frame | ok | `ms=1.046/32 bytes=599532/611400 api=8/9` |
| `settingsChatTabs` | transition | ok | `ms=0.878/32 bytes=491146/500800 api=1/2` |
| `settingsFloatOpen` | frame | ok | `ms=1.045/32 bytes=450598/514800 api=8/8` |
| `settingsFloatTabs` | transition | ok | `ms=1.842/32 bytes=412689/424700 api=1/2` |
| `rulesRebuild200` | frame | ok | `ms=14.055/32 bytes=2005710/2265000 api=0/0` |
| `boardQuery2000` | frame | ok | `ms=3.921/32 bytes=3912/4000 api=0/0` |
| `boardPrune2000` | frame | ok | `ms=0.569/32 bytes=0/100 api=0/0` |
| `boardDraw2000` | frame | ok | `ms=9.712/32 bytes=52375/53700 api=1/2` |
| `boardScroll` | frame | ok | `ms=0.558/32 bytes=17480/17900 api=0/0` |
| `rulesTabOpen` | frame | ok | `ms=5.667/32 bytes=1650193/1711500 api=593/605` |
| `rulesTabType200` | frame | ok | `ms=0.758/32 bytes=74951/76000 api=4/5` |
| `rulesTabScroll` | frame | ok | `ms=0.338/32 bytes=5632/5800 api=0/0` |
| `chatMenuOpen` | frame | ok | `ms=3.638/32 bytes=415598/456500 api=0/0` |
| `chatMenuFilter200` | transition | ok | `ms=6.857/32 bytes=719522/763200 api=32/33` |
| `suggestOpen10` | frame | ok | `ms=9.730/32 bytes=2112705/2155800 api=854/872` |
| `suggestDraw10` | frame | ok | `ms=1.150/32 bytes=99809/101800 api=0/0` |
| `shareExport200` | frame | ok | `ms=15.098/32 bytes=1310165/1402600 api=0/0` |
| `shareImport200` | frame | ok | `ms=25.312/32 bytes=1709049/1741000 api=0/0` |
| `tagsTabOpen` | frame | ok | `ms=8.557/32 bytes=523188/534900 api=156/160` |
| `tagsTabDraw2000` | frame | ok | `ms=6.354/32 bytes=15176/16500 api=0/0` |
| `tagsTabMove2000` | frame | ok | `ms=7.905/32 bytes=149777/175800 api=0/17` |
| `mutedTabOpen` | frame | ok | `ms=3.015/32 bytes=267267/273700 api=67/69` |
| `mutedTabDraw200` | frame | ok | `ms=0.633/32 bytes=49880/51100 api=0/0` |
| `windowFold` | transition | ok | `ms=2.473/32 bytes=22946/23300 api=2/3` |
| `notifyOpen150` | frame | ok | `ms=1.943/32 bytes=342847/350400 api=174/190` |
| `notifyDraw150` | frame | ok | `ms=0.827/32 bytes=11513/12400 api=15/20` |
| `floatBurst40` | frame | ok | `ms=0.742/32 bytes=12033/12300 api=21/22` |
| `learn_search_step` | step | ok | `ms=2.001/10 bytes=4454227 steps=135` |
| `addon_burst_100_step` | step | ok | `ms=7.615/10 bytes=351688 steps=2` |
| `addon_burst_1000_step` | step | ok | `ms=6.065/10 bytes=2991860 steps=20` |

`perf` never fails a run and never blocks a commit — it is recorded, read and compared, not
thresholded (`performance-§9`). It does gate the **tag** (`automated-tests-§3`).

## Complexity watch list

Current as of [`20261231-121235`](20261231-121235/) — **this run's measurement, not its diff.** Max CCN **15** across 4123
functions, **0** of them warned on; 3 file(s) in the 1000–1500 band and 0 over the 1500 cap
(`layout-§1`).

Every row below is generated from this run's own `lizard` output. **The `Disposition` column is
the one authored cell in this file** (`automated-tests-§4`, *the one boundary*): it is carried
forward verbatim while its entry is unchanged, and left **blank** when the entry is new — a blank
cell is this file saying something crossed and nobody has ruled on it yet.

### Functions `lizard` warned on

| Function | CCN | Location | Disposition |
|---|---|---|---|

None.

### Files by `layout-§1` band

| Band | File | LOC | Disposition |
|---|---|---|---|
| 1000–1500 (on notice) | `modules/Learn.lua` | 1227 |  |
| 1000–1500 (on notice) | `tests/test_float.lua` | 1255 |  |
| 1000–1500 (on notice) | `tests/test_rules_tab.lua` | 1022 |  |

`lizard` counts every `and`/`or` short-circuit as a decision, so in Lua a run of
`t.k = rec.k or D.k` defaulting lines scores high with no visible branching at all: a large CCN
here usually means *this function defaults or guards a lot of fields* rather than *this function
is tangled*, and the two want different fixes (`performance-§10`).

