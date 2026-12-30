# Data flow — Ka0s Chat Sorter

## Lifecycle

- **File load.** Each setup file builds its module or its degradation stub.
- **`OnInitialize` (ADDON_LOADED).** The store, the migrations, the skin, the slash commands
  (`/cs`, `/chatsorter`) and the settings category.
- **`OnEnable` (PLAYER_LOGIN).** The `/cs` claim ([slash-dispatch.md](slash-dispatch.md)), whether the addon is
  on or off; the launcher; then the latch: the `disabled` hold follows the stored
  `enabled`. A profile that has not closed the first-run skin picker gets it here.

## Event subscriptions

| Event | Handler | Why |
|---|---|---|
| `PLAYER_REGEN_DISABLED` | `addon:OnEnterCombat` | Combat ends test mode and a running simulation |
| `ADDON_ACTION_BLOCKED`, `ADDON_ACTION_FORBIDDEN` | the probe's own target | Only while `/cs probe watch` runs |

Every event but the probe's is registered from `NS.FEATURE_EVENTS` by the stand-up and dropped by the stand-down.

## The stand-down

Writing `enabled = false`, or a perf capture's hold, runs `NS.StandDown`: test mode and any simulation
ended, a running probe step stopped with its record kept, the window, the sim panel and the skin picker closed, every event, timer and bus registration dropped. The stand-up replays the bus record and
re-registers from current state (slash-commands-§7).

## Cleaning a line

`NS.Clean.Text(raw, into)` turns a chat line into `{ text, words, set, price }`. Nothing calls it yet; the rules
and the judge will. The steps, in order:

1. The client's codes go: colors, textures, link codes and the raid icon tags. A link keeps its name, and any
   other `{word}` keeps its word.
2. `LFTank` becomes `lf tank`. This one reads the capitals: `LFGuild` is `lf guild`, and `lfguild` stays whole.
3. Lower case, for accented Latin and Cyrillic letters too. Typographic marks, symbols and emoji become
   spaces, and characters of no width vanish. Any other letter is kept as written.
4. Numbers lose their thousands commas, and `1,5k` becomes `1.5k`.
5. The price is the first amount in `g`, `gold`, `k`, `kg`, `silver` or `2g50s`. A `k` before a rating word such
   as `rio` or `score` is not money.
6. All other punctuation becomes a space, except a dot between two digits. So `m+` is `m` and `don't` is `don t`,
   for a rule as much as for a message.
7. `wts`, `wtb` or `wtt` glued to the next word is split off, but `wtsell`, `wtbuy` and `wttrade` stay whole.

`into` is an earlier answer to fill again, so a busy channel builds no new tables.

## Test mode

`NS.ToggleTestMode` is the one handler behind `/cs test`, the launcher entry and the settings checkbox. It opens
the window under the test strip, and closes it again at the end if it was the one that opened it. Combat, the
stand-down or a second toggle ends it. Each change is sent as `TEST_MODE_CHANGED`. It cannot start in combat or
while a simulation runs. There are no sample messages yet.

## The simulator

`modules/Sim.lua` hosts LibKa0s-Sim-1.0 (`/cs sim`, the launcher's Sim mode, the settings checkbox). It has one
scenario, `empty`: the window opens under the sim strip. A start is refused while the addon is off, in test
mode, in combat, in an instance and in a group. Nothing is saved, and nothing can be sent: this version sends
nothing at all, and the first member that does joins the guarded set in `core/SimSetup.lua`.
