# Evidence

Commands ran at the repository root at `31c9dfa` unless a line says otherwise.

## Checks

| Command | Scope | Result |
|---|---|---|
| `ka0s-bounded lua tests/run.lua` | Retail profile | exit 0; 663 passed, 0 failed, 1 skipped, 664 total |
| `KA0S_KIT_CLIENT=forever ka0s-bounded lua tests/run.lua` | Forever profile | the same |
| `ka0s-bounded luacheck .` | `.luacheckrc` leaves out `libs/`, `tests/_kit/`, `_dev/`, and the audit, review and re-vendor folders | 0 warnings, 0 errors in 133 files |
| `ka0s-bounded lua tests/perf.lua` | Retail profile | exit 0; `budget: 27 checks, 0 over (factor 2)` |
| `ka0s-bounded bash tests/_kit/run-automated-tests.sh --suite complexity --no-bundle` | the runner's own | 0 warnings, 3610 functions, average CCN 2.6, highest 15. No earlier run to compare with |
| `git ls-files '*.lua' \| grep -vE '^(libs/\|tests/_kit/)' \| wc -l` | tracked authored Lua | 133 |
| the line-ending check from the playbook | every tracked file | 0 files disagree with the pin |
| `diff -rq` of LibKa0s v1.149.0 against `libs/LibKa0s` | whole folder; undeclared icons and other media present only in the library were filtered out | only the ten Forever files missing, as declared |
| `diff -rq` of its `testkit` against `tests/_kit` | whole folder | empty |
| `gh issue list --state all` | the repository | none |

**Not run:** any check in the game, and any reading of a chat log or a game folder. Hook targets were looked up in
`wow-ui-source` (live, 12.1.7, 71586) only: `FCF_DockFrame`, `Menu.ModifyMenu`, `ChatFrameUtil.AddMessageEventFilter`,
`ChatFrame.OnEditBoxPreSendText` and `RemoveMessagesByPredicate` exist there. The Forever client's source was not checked.

## CS-A01

`modules/Listen.lua:324-327`:

```lua
NS.STAND_UP[#NS.STAND_UP + 1] = function()
    prune()
    NS.addon:ScheduleRepeatingTimer(prune, Listen.PRUNE_EVERY)
    NS.Rules.Match(NS.Clean.Text(""))
```

Measured in a scratch copy, by loading the addon three times over a saved store with 2000 rows and 200 rules, and timing
each stand-up step in `OnEnable`: this step took 14.5, 11.6 and 15.6 ms, and all of `OnEnable` 16.4, 13.5 and 19.8. All
2000 rows were old enough to be pruned, so this includes deleting them. The standard says offline times understate the client.

## CS-A02 and CS-A03

- `core/Tip.lua:45`: `GameTooltip:SetOwner(frame, "ANCHOR_CURSOR_RIGHT")`, called from `modules/Board.lua:527`.
- `modules/NotifyList.lua:33`: `function List.IsShown() return frame ~= nil and frame:IsShown() end`; `:127`
  `self:Hide()`; `:209` `frame:Show()`; `:216` `if frame then frame:Hide() end`.
- `grep -rn 'FadeShow\|FadeHide\|FadeShown' core modules` finds the main window, the simulator and the floating buttons,
  and nothing in `modules/NotifyList.lua`.

## CS-A04 and CS-A05

- `modules/Listen.lua:326`: `NS.addon:ScheduleRepeatingTimer(prune, Listen.PRUNE_EVERY)`; `prune` has no combat check.
- `modules/Learn.lua:1194-1195`: `expire(Compat.ServerTime())` comes before
  `if running or Compat.InCombatLockdown() then return end`. `:1220` is the same call at stand-up.
- `modules/Learn.lua:1183`: `local done = Learn.Step(Learn.STEP_MS)`; `:1187` schedules the next step by hand.
- `modules/AddonLines.lua:193`: `local function step()`; `:229`: `NS.addon:ScheduleTimer(run, 0)`.
- `grep -rn Stepper` over `core`, `modules`, `settings`, `defaults`, `docs` and `tests/*.lua` finds nothing.

## CS-A06 to CS-A08

- `tests/perf.lua:333`: `limit = 4 * NS.Learn.STEP_MS * PB.FACTOR`; `:367`: `limit = 4 * aNS.AddonLines.STEP_MS * PB.FACTOR`.
  The run printed 2.1 ms against 8 and 4.4 ms against 32, so both would also pass the kit's limit.
- `tests/perf.lua:237`: `row.limit = limit * PB.FACTOR`; `:413` counts a row over it, `:436` ends with `os.exit(1)`.
- 16 distinct rows of the output carry a limit; two are the steps above, which leaves 14.
- `grep -n -i 'sim\b\|NS.Sim\|fold\|panel\|options\|"muted"' tests/perf.lua` finds only `:173`,
  `NS.Tabs.Select("muted")`, outside any check.

## CS-A09

- `tests/test_disabled.lua:119`: `local before = shownTop()`, whose frames are then left out of `F_on`.
- Tried in a scratch copy: with the stand-down changed to hide only the tag stack, `disabled 5` still passed.
  `tests/test_float.lua` failed, so the behavior itself is covered there.
- `tests/test_disabled.lua:298`: `if e.kind == "checkbox" then`. The entries it passes over are the two `extraEntries` in
  `core/LauncherSetup.lua`.

## CS-A10 and CS-A11

- `settings/General.lua:61`: `omit             = { visibility = true },`; `defaults/Profile.lua:45` and `:47` have the
  ring and the ticker `on = true`.
- `defaults/Profile.lua:75`: `keep = 86400,`; `settings/PageRows.lua:103`: `values = times(0, HOUR, ... 3 * DAY, 7 * DAY)`.

## CS-A12 to CS-A15

- `grep -n -i tooltip docs/smoke-tests.md` finds `:211` and `:294`, neither about placement.
- `grep -n skin README.md` finds `:154` and `:224`, neither naming the command, which is at `settings/Slash.lua:92`.
- `README.md:8`: `[![Tests](https://img.shields.io/badge/Tests-663%2F663_passing-green)](docs/testing.md)`.
- `.pkgmeta:5-18` is the whole ignore list and has no `_dev`. `.luacheckrc:6` names it.

## CS-A16 to CS-A18

- `docs/ARCHITECTURE.md:164`: "The rules that ship for Retail alone are placeholders with made-up words".
- `docs/ARCHITECTURE.md:169`: "What the clients do with a removed line, a call stack and another addon's chat window is
  not measured yet".
- `defaults/Rules_Retail.lua:3`: "The runs for sale and the crafters wanted come from a small Retail chat log".
- `core/Constants.lua:56`: "On since `/cs probe` was run on both clients (2026-12-30)".
- `docs/midnight-quirks.md:5` is stamped v2.152.0. Against the current `client-quirks.md` the block differs in the
  `AbbreviateNumbers` entry only. The Forever block carries the same stamp and is identical to its source.
- `docs/ARCHITECTURE.md:232` begins `| The roster (`, and `:235` is dated `2026-12-30 (builder's call)`.
