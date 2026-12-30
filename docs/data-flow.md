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

## Regex conditions

`NS.Regex.Compile(pattern)` answers a compiled pattern, or nil and a sentence saying what is wrong and where.
`NS.Regex.Find(prog, text, maxSteps)` answers the first and last byte of the first match, as `string.find` does.
Nothing calls them yet; the rules will, on the cleaned text.

What a pattern may hold: plain characters, `.`, classes (`[a-z]`, `[^0-9]`), `\b \d \w \s` and their opposites
`\B \D \W \S`, groups, `|`, `? * + {m,n}`, `^` and `$`. A `\` before any mark makes it a plain character. A match
is the one Python's `re` finds: the leftmost, repeats taking as much as they can, choices tried in the order written.

Choices, and where they differ from Python:

- Case is ignored, for the letters the cleaner lowers: ASCII, accented Latin and Cyrillic.
- `.` and a class take a whole character, never half of one. Every character outside ASCII counts as `\w`,
  because the cleaner leaves only letters there. `\d` is `0` to `9` alone.
- `$` holds only at the very end, and `\B` holds in an empty text (as in Python 3.14).
- `(?:...)` is read as a plain group. Everything else that starts with `(?` is refused, and so are back-references,
  `*?`, `*+` and unknown letters after a `\`: each is an error with a message, never a different meaning.
- A `{` that holds no numbers is a plain character. A pattern is at most 500 characters.
- A pattern that can take nothing, such as `a*`, finds an empty match in every text: the last byte is then one
  before the first. The caller has to turn that away.

**Steps.** Each part tried is one step, and so is each character a repeat takes. After 5,000 (`NS.Regex.MAX_STEPS`)
`Find` answers `nil, nil, "steps"`. Places where a match cannot start are skipped and cost nothing, and a pattern
that starts with `.*` is tried once a line, so ordinary patterns stay well below the limit on the longest message.

The cleaned text holds no punctuation but the dot in a number, so a pattern that asks for a comma or a `+` never matches.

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
