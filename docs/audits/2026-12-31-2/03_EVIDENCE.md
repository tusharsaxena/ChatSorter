# Evidence

Commands were run from the root of the working tree at `3faee2e`. Heavy ones went through `ka0s-bounded`.

## Mechanical checks

| Check | Command | Result |
|---|---|---|
| Suite, Retail | `lua tests/run.lua --jobs 3` | 672 passed, 0 failed, 1 skipped, 673 total |
| Suite, WoW Forever | the same with `KA0S_KIT_CLIENT=forever` | the same |
| Lint | `luacheck . -q` | 0 warnings, 0 errors in 134 files |
| Complexity | `bash tests/_kit/run-automated-tests.sh --suite complexity --no-bundle` | 0 warnings, 3677 functions, highest CCN 15. The recorded run has 3652 and 15 |
| Perf | `lua tests/perf.lua`, both clients | fails, see CS-B02 |
| Line endings | the playbook's byte count over `git ls-files -z` (every tracked file) | 0 disagree with the pin |
| Vendored library | `diff -r` of `LibKa0s/` at tag v1.151.0 and `libs/LibKa0s/` | no file differs. Only in the tag: ten Forever files, the `callout` sounds, and icons the declaration leaves out |
| Vendored kit | `diff -r` of `testkit/` at the tag and `tests/_kit/` | empty |
| Provenance | `grep -n 'Bundles \[LibKa0s\]' CLAUDE.md README.md` | one line, `CLAUDE.md:56`, with the icons and Forever lines under it |
| File size | `wc -l` over `git ls-files '*.lua'` without `libs/` and `tests/_kit/` (134 files) | largest 1221, `modules/Learn.lua` |
| Quirks blocks | `diff` of each block with the fetched section file | equal, both stamped v2.153.1 |
| README | words under `## Usage` without headings | 1136; the largest sub-section has 145 |

The one skipped case is for addons that opt out of a default, and says so.

## CS-B01

- `settings/Slash.lua:102`: `{"mute",        L["Mute a player for good`
- `settings/Slash.lua:58`: `elseif NS.MutedTab.Mute(name) then`
- `modules/MutedTab.lua:26`: `local newLong = "always"   -- how long the next one that is added is muted`
- `modules/MutedTab.lua:91`: `local ok = Store.Mute(name, newLong == "session") and true or false`
- `docs/slash-dispatch.md:31` and `README.md:116` both say *for good*.
- Tried headless: after a click on *This session* on the Muted tab, `/cs mute Mocknoise` gave a mute with `session = true`. Without that click it is `false`.
- `tests/test_settings.lua:681` checks the verb from a fresh start only, so it stays green.

## CS-B02

| Row | Ceiling (`tests/perf.lua:191`, `:195`) | Retail | WoW Forever |
|---|---|---|---|
| `tagsTabOpen` | 505700 bytes, 150 calls | 544061, 168 | 545292, 164 |
| `tagsTabDraw2000` | 13600 bytes | 12680 | 13608 |

At `394f55c`, the commit before the save boxes, the same two rows measured 494796 bytes with 147 calls, and 12392 bytes, on Retail, and nothing
was over. The times are far inside the budget (5 to 7 of 32 ms). `B:finish()` ends the run with 1, which blocks a tag and never a commit.

## CS-B03

- `core/ChatSorter.lua:234`, in `OnEnable`: `stepError = runAll(NS.STAND_UP)`
- `modules/Float.lua:460` and `:462`: `NS.STAND_UP[#NS.STAND_UP + 1] = function()`, then `Float.Sync()`
- `modules/Float.lua:397`: `local f = frames[key] or build(key)`
- `modules/Float.lua:442`: `Float.Sync()` for `PLAYER_ENTERING_WORLD` and `PLAYER_REGEN_ENABLED` as well
- Headless, with the defaults: when `OnEnable` returned, the ring and the ticker were built and the ring was shown. The whole of `OnEnable` took
  2.6 ms and 11 frames. The mocks understate this (performance-§13). The rule names first surfaces built at login as a measured case.
- The time in the game is not known. `tests/perf.lua` has no row for this build, only `floatBurst40`, which draws buttons that are there.

## CS-B04

- `git log --format='%h %s' -- libs/LibKa0s tests/_kit`: the newest is `394f55c CSB-01: Re-vendor LibKa0s v1.151.0`. The others vendored v1.149.0.
- `ls docs/revendor`: no such folder. `grep -n revendor docs/ARCHITECTURE.md` finds the frozen-folder line alone, no register row.
- The rule: a repository with no store yet is measured from its next re-vendor, which this is.

## CS-B05

- `settings/FloatRows.lua:115`: `label = L["Ticker width (px)"]`
- `settings/FloatRows.lua:116`: `desc = PR.Tip(L["Width of the ticker, in pixels."], P.ticker.width, needs)`
- `settings/PageRows.lua:34`: `out = out .. " " .. L["Default: %s."]:format(default)`, and the default is `300`

## CS-B06

- `modules/Diagnostics.lua:136`: `{ "chat menu", chatMenu },`
- `modules/Diagnostics.lua:140`: `{ "floating buttons", own(floating) },`
- `docs/debug.md:17`: *The sections, in order*. `grep -n 'floating\|chat menu' docs/debug.md` finds nothing.

## CS-B07

- `docs/data-flow.md:10`: *When it is on, old rows are taken out, the rules' index is built and only then chat is listened to.*
- `docs/data-flow.md:70`: *Old rows are taken out at login and every five minutes.*
- `modules/Listen.lua:365`: `NS.WhenIdle("warm", warm)`
- `docs/module-map.md:27` lists `chatLine`, `addonLine`, `addonBatch`, `learnStep` and `boardDraw`; `core/PerfSetup.lua:38`: `{ key = "floatDraw" },`
- The menu, opened headless: Enabled, Locked, Test mode, Sim mode, Show window, Notifications, Floating buttons, Open settings, Open skin selector.
- `test_side`: each name in `tests/run.lua` was looked for in `docs/testing.md`; it is the only one missing.
- `docs/ARCHITECTURE.md:16`: *chat before the code that depends on it is written.*
- `tests/test_disabled.lua:308`: `"the five boxes, and Notifications, Pause hiding, Floating buttons and Open settings"`

## CS-B08

- `docs/ARCHITECTURE.md:239`, last cell: *A row is over on a machine that is only slow*
- `tests/perf.lua:347`: `rows[#rows + 1] = judged("learn_busy_longest", 500, 0.1, function()`, so 0.2 ms with the factor of 2.
- Three runs with a load average near 19: 0.210 (over), 0.184 and, on WoW Forever, 0.183. `docs/performance.md:104` gives about 0.13 for a quiet machine,
  more than its limit before the factor.

## CS-B09

- `docs/smoke-tests.md:418`: *Press Save, a green edge for two seconds* (arrows left out). No step in TAGS-7 saves by Enter. TAGS-3 does, and does not read the edge or the word.
- `docs/smoke-tests.md:161-163`: PANEL-10 adds by the button, uses Enter only for a refused name and in combat, and changes tabs but never closes the settings.
- The headless cases are there: `tags_name_is_stored_on_enter_or_save_alone` and `tags_unsaved_name_stays_with_its_tag` in `tests/test_tags_tab.lua`,
  and two on the channel's name in `tests/test_settings.lua`.

## CS-B10 to CS-B12

- `docs/automated-tests/RESULTS.md:140`: the row for `modules/Learn.lua`, 1221, with an empty last cell.
- README: 13 `###` headings from *The window* to *Looks and test mode*. The first login is told in the description only.
- `grep -rn 'OpenTimer\|TimingSection\|fontPreload\|skinPickerWarm' core modules settings`: the two stubs in `core/DebugLogSetup.lua:74` and `:76`, nothing else.

## The disabled state (slash-commands-§7)

Every registration in the files the TOC loads was matched with where it goes: `core/ChatSorter.lua:165-166` (events and timers), `core/Bus.lua:28-29` (bus
targets), `modules/Listen.lua:262` (chat events), `core/CompatChat.lua:278` (typed commands), `modules/NotifyList.lua:149`, `modules/Probe.lua:468`.
The ten steps in `tests/test_disabled.lua`: 1 at `:66`, 2 and 3 at `:79`, 4 at `:88`, 5 at `:118`, 6 at `:137`, 7 at `:172`, 8 at `:276`, 9 at `:336`, 10 at `:354`.
Steps 3, 6 and 10 say what turns them red.

## Not checked

- Nothing was run in the game.
- The hooked and called client functions were not looked up again for WoW Forever.
