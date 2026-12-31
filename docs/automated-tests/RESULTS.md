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
| [`20261231-162639`](20261231-162639/) | `f0ed3d4` | clean | 0.1.0 | 0/0 | 141 | 852/1/853 | pass (budgets 39/39) | 33026 | 4332 | 7.0 | 2.6 | 15 | 0 | **green** |
| [`20261231-121235`](20261231-121235/) | `5b993f8` | clean | 0.1.0 | 0/0 | 141 | 795/1/796 | pass (budgets 37/37) | 31058 | 4123 | 6.9 | 2.5 | 15 | 0 | **green** |
| [`20261231-082702`](20261231-082702/) | `7337264` | clean | 0.1.0 | 0/0 | 134 | 722/1/723 | pass (budgets 38/38) | 29046 | 3864 | 6.8 | 2.6 | 15 | 0 | **green** |
| [`20261231-082027`](20261231-082027/) | `992ffcf` | clean | 0.1.0 | 0/0 | 134 | 722/1/723 | pass (budgets 38/38) | 29046 | 3864 | 6.8 | 2.6 | 15 | 0 | **green** |
| [`20261231-014746`](20261231-014746/) | `7649666` | clean | 0.1.0 | 0/0 | 134 | 667/1/668 | pass (budgets 36/36) | 27126 | 3652 | 6.7 | 2.6 | 15 | 0 | **green** |

## Test suite

**853 cases** — 852 passed, 0 failed, 1 skipped. The generated inventory
[`20261231-162639/test-cases.md`](20261231-162639/test-cases.md) is the authority on which cases existed at this run;
`docs/test-cases.md` is that same list at HEAD.

Moved **796 → 853** since the previous run.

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
[`20261231-162639/perf.json`](20261231-162639/perf.json).

| `scenario` | `iters` | `ms/iter` | `api/iter` | `bytes/iter` |
|---|---|---|---|---|
| `settingsRead` | 10000 | 0.00061 | 0.0 | 0.0 |
| `windowRender` | 2000 | 0.00893 | 0.0 | 344.0 |
| `cleanMessage` | 10000 | 0.02375 | 0.0 | 272.2 |
| `rulesNoMatch200` | 10000 | 0.00635 | 0.0 | 188.1 |
| `rulesMatch200` | 10000 | 0.00616 | 0.0 | 304.0 |
| `regexNoMatch` | 10000 | 0.01726 | 0.0 | 0.2 |
| `regexStepLimit` | 200 | 0.30190 | 0.0 | 3.2 |

**Frame budgets: 39 of 39 checks within budget** (`performance-§13`; the kit's
`perf_budget.lua`: ms against the budget times the machine factor, the other figures against
their ceilings).

| Check | Kind | Result | Figures |
|---|---|---|---|
| `windowFirstOpen` | frame | ok | `ms=5.341/32 bytes=1106848/1181800 api=349/353` |
| `windowReopen` | transition | ok | `ms=0.230/32 bytes=4711/4800 api=4/5` |
| `windowRender` | frame | ok | `ms=0.274/32 bytes=2955/3100 api=1/2` |
| `windowApplySettings` | frame | ok | `ms=0.406/32 bytes=3899/4000 api=1/2` |
| `testModeToggle` | transition | ok | `ms=6.370/32 bytes=836217/949500 api=134/137` |
| `reportDiagnostics` | frame | ok | `ms=1.237/32 bytes=86853/87900 api=5/6` |
| `simToggle` | transition | ok | `ms=1.802/32 bytes=645175/658300 api=161/173` |
| `settingsChatOpen` | frame | ok | `ms=0.718/32 bytes=595932/611400 api=7/9` |
| `settingsChatTabs` | transition | ok | `ms=0.796/32 bytes=491146/500800 api=1/2` |
| `settingsFloatOpen` | frame | ok | `ms=1.430/32 bytes=450598/514800 api=8/8` |
| `settingsFloatTabs` | transition | ok | `ms=0.909/32 bytes=412689/424700 api=1/2` |
| `rulesRebuild200` | frame | ok | `ms=14.496/32 bytes=2149451/2383200 api=0/0` |
| `boardQuery2000` | frame | ok | `ms=2.840/32 bytes=3912/4000 api=0/0` |
| `boardPrune2000` | frame | ok | `ms=0.350/32 bytes=0/100 api=0/0` |
| `boardDraw2000` | frame | ok | `ms=8.486/32 bytes=52375/53700 api=1/2` |
| `boardScroll` | frame | ok | `ms=0.409/32 bytes=17480/17900 api=0/0` |
| `rulesTabOpen` | frame | ok | `ms=7.385/32 bytes=1692758/1726700 api=624/637` |
| `rulesTabType200` | frame | ok | `ms=0.680/32 bytes=72292/76000 api=4/5` |
| `rulesTabScroll` | frame | ok | `ms=0.230/32 bytes=5632/5800 api=0/0` |
| `chatMenuOpen` | frame | ok | `ms=3.556/32 bytes=370102/410200 api=0/0` |
| `chatMenuFilter200` | transition | ok | `ms=6.522/32 bytes=672143/705500 api=32/33` |
| `suggestOpen10` | frame | ok | `ms=11.116/32 bytes=2112956/2155800 api=854/872` |
| `suggestDraw10` | frame | ok | `ms=1.575/32 bytes=99894/101800 api=0/0` |
| `shareExport200` | frame | ok | `ms=18.098/32 bytes=1260604/1402600 api=0/0` |
| `shareImport200` | frame | ok | `ms=26.757/32 bytes=1804540/1835500 api=0/0` |
| `shareApply200` | frame | ok | `ms=21.011/32 bytes=2739690/3033900 api=0/0` |
| `tagsTabOpen` | frame | ok | `ms=4.484/32 bytes=576073/588200 api=180/184` |
| `tagsTabDraw2000` | frame | ok | `ms=6.256/32 bytes=15464/16800 api=0/0` |
| `tagsTabMove2000` | frame | ok | `ms=7.904/32 bytes=150295/175800 api=0/17` |
| `mutedTabOpen` | frame | ok | `ms=3.756/32 bytes=269571/275500 api=70/72` |
| `mutedTabDraw200` | frame | ok | `ms=0.567/32 bytes=49880/51100 api=0/0` |
| `windowFold` | transition | ok | `ms=1.845/32 bytes=24238/24700 api=5/6` |
| `notifyOpen150` | frame | ok | `ms=1.668/32 bytes=342847/350400 api=174/190` |
| `notifyDraw150` | frame | ok | `ms=0.676/32 bytes=11513/12400 api=15/20` |
| `floatBurst40` | frame | ok | `ms=0.899/32 bytes=9651/9900 api=16/17` |
| `floatFirstBuild` | frame | ok | `ms=2.212/32 bytes=382525/415000 api=115/122` |
| `learn_search_step` | step | ok | `ms=2.280/10 bytes=4770285 steps=133` |
| `addon_burst_100_step` | step | ok | `ms=6.206/10 bytes=371032 steps=2` |
| `addon_burst_1000_step` | step | ok | `ms=5.309/10 bytes=3144486 steps=22` |

`perf` never fails a run and never blocks a commit — it is recorded, read and compared, not
thresholded (`performance-§9`). It does gate the **tag** (`automated-tests-§3`).

## Complexity watch list

Current as of [`20261231-162639`](20261231-162639/) — **this run's measurement, not its diff.** Max CCN **15** across 4332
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
| 1000–1500 (on notice) | `modules/Learn.lua` | 1233 | Accepted: one module with one writer, and its two halves share the same private tables. If it grows, the search for suggestions (from "LOOKING FOR SUGGESTIONS" on) is the part to move out. |
| 1000–1500 (on notice) | `tests/test_float.lua` | 1330 | Accepted: the cases of the three floating buttons. If it grows, those of the joined bar go to a file of their own. |
| 1000–1500 (on notice) | `tests/test_rules_tab.lua` | 1340 | Accepted: the cases of one page. If it grows, those of the word lists go to a file of their own. |

`lizard` counts every `and`/`or` short-circuit as a decision, so in Lua a run of
`t.k = rec.k or D.k` defaulting lines scores high with no visible branching at all: a large CCN
here usually means *this function defaults or guards a lot of fields* rather than *this function
is tangled*, and the two want different fixes (`performance-§10`).

