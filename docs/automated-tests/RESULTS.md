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
| [`20261231-082702`](20261231-082702/) | `7337264` | clean | 0.1.0 | 0/0 | 134 | 722/1/723 | pass (budgets 38/38) | 29046 | 3864 | 6.8 | 2.6 | 15 | 0 | **green** |
| [`20261231-082027`](20261231-082027/) | `992ffcf` | clean | 0.1.0 | 0/0 | 134 | 722/1/723 | pass (budgets 38/38) | 29046 | 3864 | 6.8 | 2.6 | 15 | 0 | **green** |
| [`20261231-014746`](20261231-014746/) | `7649666` | clean | 0.1.0 | 0/0 | 134 | 667/1/668 | pass (budgets 36/36) | 27126 | 3652 | 6.7 | 2.6 | 15 | 0 | **green** |

## Test suite

**723 cases** — 722 passed, 0 failed, 1 skipped. The generated inventory
[`20261231-082702/test-cases.md`](20261231-082702/test-cases.md) is the authority on which cases existed at this run;
`docs/test-cases.md` is that same list at HEAD.

Unchanged from the previous run at 723 cases.

**1 case(s) reported a `skip`.** A skip is counted in the total and never in `passed`, and at
the release gate it is NOT EVALUATED rather than passed (`automated-tests-§3`).

## Lint

**0 warnings / 0 errors over 134 files** (`luacheck .`).

Read that figure with its scope attached: `.luacheckrc` excludes 6 path(s) from it — `libs/`, `docs/audits/`, `docs/reviews/`, `docs/revendor/`, `_dev/`, `tests/_kit/` —
so nothing under them is in the count above. A `0/0` that never moves is partly a statement about
what was never looked at, which is why the exclusions are NAMED here on every run rather than left
to whoever thinks to open `.luacheckrc`.

## Perf

**7 scenarios** from `tests/perf.lua`; the measurements are in
[`20261231-082702/perf.json`](20261231-082702/perf.json).

| `scenario` | `iters` | `ms/iter` | `api/iter` | `bytes/iter` |
|---|---|---|---|---|
| `settingsRead` | 10000 | 0.00052 | 0.0 | 0.0 |
| `windowRender` | 2000 | 0.01070 | 0.0 | 344.0 |
| `cleanMessage` | 10000 | 0.02529 | 0.0 | 272.2 |
| `rulesNoMatch200` | 10000 | 0.00588 | 0.0 | 187.9 |
| `rulesMatch200` | 10000 | 0.00601 | 0.0 | 304.0 |
| `regexNoMatch` | 10000 | 0.01975 | 0.0 | 0.2 |
| `regexStepLimit` | 200 | 0.33635 | 0.0 | 3.2 |

**Frame budgets: 38 of 38 checks within budget** (`performance-§13`; the kit's
`perf_budget.lua`: ms against the budget times the machine factor, the other figures against
their ceilings).

| Check | Kind | Result | Figures |
|---|---|---|---|
| `windowFirstOpen` | frame | ok | `ms=3.695/32 bytes=1104760/1181800 api=349/353` |
| `windowReopen` | transition | ok | `ms=0.132/32 bytes=4711/4800 api=4/5` |
| `windowRender` | frame | ok | `ms=0.128/32 bytes=2955/3100 api=1/2` |
| `windowApplySettings` | frame | ok | `ms=0.206/32 bytes=3899/4000 api=1/2` |
| `testModeToggle` | transition | ok | `ms=6.603/32 bytes=800129/911000 api=130/130` |
| `reportDiagnostics` | frame | ok | `ms=1.117/32 bytes=86136/87900 api=5/6` |
| `simToggle` | transition | ok | `ms=1.618/32 bytes=645303/658300 api=161/173` |
| `settingsChatOpen` | frame | ok | `ms=0.806/32 bytes=596348/611400 api=7/9` |
| `settingsChatTabs` | transition | ok | `ms=1.066/32 bytes=491562/500800 api=1/2` |
| `settingsFloatOpen` | frame | ok | `ms=1.177/32 bytes=413556/431900 api=7/8` |
| `settingsFloatTabs` | transition | ok | `ms=1.151/32 bytes=386331/394100 api=1/2` |
| `rulesRebuild200` | frame | ok | `ms=13.413/32 bytes=2147275/2383200 api=0/0` |
| `boardQuery2000` | frame | ok | `ms=2.839/32 bytes=3912/4000 api=0/0` |
| `boardPrune2000` | frame | ok | `ms=0.190/32 bytes=0/100 api=0/0` |
| `boardDraw2000` | frame | ok | `ms=8.100/32 bytes=52375/53700 api=1/2` |
| `boardScroll` | frame | ok | `ms=0.638/32 bytes=17480/17900 api=0/0` |
| `rulesTabOpen` | frame | ok | `ms=6.019/32 bytes=1584928/1610500 api=591/603` |
| `rulesTabType200` | frame | ok | `ms=0.791/32 bytes=71910/76000 api=4/5` |
| `rulesTabScroll` | frame | ok | `ms=0.407/32 bytes=5632/5800 api=0/0` |
| `chatMenuOpen` | frame | ok | `ms=2.779/32 bytes=369942/410200 api=0/0` |
| `chatMenuFilter200` | transition | ok | `ms=6.055/32 bytes=670121/705500 api=32/33` |
| `suggestOpen10` | frame | ok | `ms=12.884/32 bytes=2112934/2155800 api=854/872` |
| `suggestDraw10` | frame | ok | `ms=1.351/32 bytes=99872/101800 api=0/0` |
| `shareExport200` | frame | ok | `ms=16.778/32 bytes=1271628/1402600 api=0/0` |
| `shareImport200` | frame | ok | `ms=26.906/32 bytes=1779805/1835500 api=0/0` |
| `shareApply200` | frame | ok | `ms=20.667/32 bytes=2723033/3033900 api=0/0` |
| `tagsTabOpen` | frame | ok | `ms=7.314/32 bytes=545973/558200 api=171/175` |
| `tagsTabDraw2000` | frame | ok | `ms=2.312/32 bytes=12680/13900 api=0/0` |
| `tagsTabMove2000` | frame | ok | `ms=4.715/32 bytes=171102/175800 api=16/17` |
| `mutedTabOpen` | frame | ok | `ms=3.346/32 bytes=269467/275500 api=70/72` |
| `mutedTabDraw200` | frame | ok | `ms=0.526/32 bytes=49880/51100 api=0/0` |
| `windowFold` | transition | ok | `ms=1.754/32 bytes=24134/24700 api=5/6` |
| `notifyOpen150` | frame | ok | `ms=2.263/32 bytes=344479/350400 api=186/190` |
| `notifyDraw150` | frame | ok | `ms=0.981/32 bytes=12057/12400 api=19/20` |
| `floatBurst40` | frame | ok | `ms=0.593/32 bytes=8734/9100 api=13/14` |
| `floatFirstBuild` | frame | ok | `ms=2.449/32 bytes=382260/415000 api=119/122` |
| `learn_search_step` | step | ok | `ms=1.744/10 bytes=4758675 steps=148` |
| `addon_burst_100_step` | step | ok | `ms=6.745/10 bytes=328831 steps=2` |

`perf` never fails a run and never blocks a commit — it is recorded, read and compared, not
thresholded (`performance-§9`). It does gate the **tag** (`automated-tests-§3`).

## Complexity watch list

Current as of [`20261231-082702`](20261231-082702/) — **this run's measurement, not its diff.** Max CCN **15** across 3864
functions, **0** of them warned on; 2 file(s) in the 1000–1500 band and 0 over the 1500 cap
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
| 1000–1500 (on notice) | `modules/Learn.lua` | 1221 | Accepted: one module with one writer, and its two halves share the same private tables. If it grows, the search for suggestions (from "LOOKING FOR SUGGESTIONS" on) is the part to move out. |
| 1000–1500 (on notice) | `tests/test_rules_tab.lua` | 1024 | Accepted: the cases of one page. If it grows, those of the word lists go to a file of their own. |

`lizard` counts every `and`/`or` short-circuit as a decision, so in Lua a run of
`t.k = rec.k or D.k` defaulting lines scores high with no visible branching at all: a large CCN
here usually means *this function defaults or guards a lot of fields* rather than *this function
is tangled*, and the two want different fixes (`performance-§10`).

