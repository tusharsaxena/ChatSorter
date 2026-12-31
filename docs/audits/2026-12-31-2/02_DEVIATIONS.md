# Deviations

Prefix `CS-B`. Grades say what can go wrong and for whom, not how strong the rule is.

| Tally | High | Medium | Low | Info | All |
|---|---|---|---|---|---|
| Roots only (the headline) | 0 | 1 | 8 | 3 | 12 |
| With dependents (there are none) | 0 | 1 | 8 | 3 | 12 |
| MUST failures, roots only | 0 | 1 | 8 | 1 | 10 |
| MUST failures, with dependents | 0 | 1 | 8 | 1 | 10 |

One of these, CS-B09, is about v2.154.0, which is not released. Without it there are 11.

| ID | Grade | Rule | Strength | Deviation | Evidence | Fix |
|---|---|---|---|---|---|---|
| CS-B01 | Medium | slash-commands-§4, documentation-§5 | MUST | `/cs mute` mutes for this session only once *This session* was picked on the Muted tab, though its help, the README and the docs say for good. The player is heard again after the next login | `settings/Slash.lua:58`, `modules/MutedTab.lua:91` | Pass how long as an argument: `Tab.Mute(name, session)`, `false` from the verb, the switch's value from the tab. Add a case that picks *This session* first |
| CS-B02 | Low | performance-§13 (#137) | MUST | `tests/perf.lua` fails at this commit. `tagsTabOpen` is over its ceilings on both clients and `tagsTabDraw2000` on Forever, since the tag's name became a save box | `tests/perf.lua:191`, `:195` | Measure both clients again and move the two rows, with the reason in the commit |
| CS-B03 | Low | performance-§13 (#137) | MUST | The floating ring and ticker are built and drawn in the frame of the login, and the buttons are laid out again in the frames of each loading screen and of the end of combat | `modules/Float.lua:460-462`, `:442`, `core/ChatSorter.lua:234` | Run `Float.Sync` at least a frame later for these three, with one pending timer; hide at once on entering combat as now. Add a perf row for the first build |
| CS-B04 | Low | audit-review-history | MUST | The re-vendor to LibKa0s v1.151.0 (`394f55c`) has no `docs/revendor/` bundle and no register row | `docs/revendor/` does not exist | Write `docs/revendor/2026-12-31-v1.151.0/` with `01_DELTA.md` and `05_SUMMARY.md` |
| CS-B05 | Low | options-ui-§32 (#146) | MUST | The tooltip of *Ticker width (px)* ends "Default: 300." and not "Default: 300 px." | `settings/FloatRows.lua:115-116` | Give `PR.Tip` the value with its unit |
| CS-B06 | Low | debug-logging-§14, *Documented* | MUST | The section list in `docs/debug.md` leaves out *chat menu* and *floating buttons*, which the report writes | `docs/debug.md:17`, `modules/Diagnostics.lua:136`, `:140` | Add the two sections |
| CS-B07 | Low | documentation-§5 | MUST | Live documents and one test message contradict the code in seven places, listed below | below | Correct the lines |
| CS-B08 | Low | performance-§9, documentation-§3 | MUST | The register row for the fourteen judged times names its own trigger, "A row is over on a machine that is only slow". That happened: `learn_busy_longest` was over in one of three runs on a busy machine | `docs/ARCHITECTURE.md:239`, `tests/perf.lua:347` | Look at the row again: hold this scenario to its counts and print its time, or give it a limit that fits what it costs, and update the row |
| CS-B09 | Low | standalone-windows, *Verification* of the save boxes. **v2.154.0, not released** | MUST | The two smoke checks miss steps. TAGS-7 saves by the button only. PANEL-10 never adds by Enter and never closes and opens the settings | `docs/smoke-tests.md:416-418`, `:161-163` | Add the steps, with the results left blank |
| CS-B10 | Info | performance-§10, automated-tests-§4 | MUST | `modules/Learn.lua` (1221 lines) is on the watch list with an empty Disposition | `docs/automated-tests/RESULTS.md:140` | Write one line there: accepted and why, or what to peel next |
| CS-B11 | Info | documentation-§1 item 5 | no | README Usage has 13 sub-sections where three to seven are typical, and begins with the window, not with the first login. Its length is fine (1136 words) | `README.md`, `## Usage` | Begin with the first login and join related parts, such as Commands with Settings. No fact is lost |
| CS-B12 | Info | performance-§13 | SHOULD | The window and its tabs have no open timer in the debug console, the report has no timing section, and neither idle warm-up of the settings (`fontPreload`, `skinPickerWarm`) is asked for | no hit in `core/`, `modules/`, `settings/` outside the stub | Add the timers and the section, and the two descriptor fields, or say in `docs/performance.md` why not |

## CS-B07, the lines

| Line | Says | Is |
|---|---|---|
| `docs/data-flow.md:10` | at the login old rows are taken out and the index is built, and only then chat is listened to | listening starts at the login; the rest waits for a quiet moment (`modules/Listen.lua:365`) |
| `docs/data-flow.md:70` | old rows are taken out at login | some seconds after it, as `:691` says |
| `docs/module-map.md:27` | five perf buckets | six; `floatDraw` is missing (`core/PerfSetup.lua:38`) |
| `docs/settings-panel.md:44` | seven entries in the launcher's menu | nine; *Open settings* and *Open skin selector* are missing |
| `docs/testing.md`, the suite table | every suite | `test_side` (`tests/run.lua:191`) is missing |
| `docs/ARCHITECTURE.md:15-16`, `docs/retail-probes.md:3`, `docs/forever-probes.md:3` | the probe comes before the code that depends on it is written | that code is written and on (`core/Constants.lua`, `HIDE_ADDON_LINES`) |
| `tests/test_disabled.lua:308` | the message names a *Pause hiding* entry | there is none; the ninth is *Open skin selector* |

## Looked at and not filed

- The Mute button beside the name on the Muted tab. An add box may have no Add button beside it, but this is a form with a choice of its own.
- The recorded test run is eight commits behind. It is due at a release, and the plan has it as CSR-GATE.
- LibKa0s v1.151.0 is not on GitHub yet. The plan holds the merge until it is.
- The ring's list on hover shows without a fade. It behaves as a tooltip.
