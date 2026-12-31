# Performance — Ka0s Chat Sorter

The harness is LibKa0s-Perf-1.0 (`core/PerfSetup.lua`), with captures in `ChatSorterPerfDB`.

## Buckets

Seven. `chatLine` (`modules/Listen.lua`) is a chat line read, from the event or the filter to the answer. A line shown in three windows
notes it four times. `addonLine` (`modules/AddonLines.lua`) is a line without a chat event traced to its addon, inside the hook, and
`addonBatch` one step of filing such lines and taking them out. `learnStep` (`modules/Learn.lua`) is one step of looking for suggestions.
`boardDraw` (`modules/Board.lua`) is one draw of the open board: read, put in order and painted. `floatDraw` (`modules/Float.lua`) is
one draw of the floating buttons that are on the screen, all of them together. `floatMotion` (`modules/Motion.lua`) is one frame of the animations that play on them, and there is none while nothing plays. `brokerDraw` (`modules/Broker.lua`) is the broker's title made anew, and written if it changed. A bucket is bracketed in the gated shape (performance-§2):

```lua
local t0 = Perf.on and debugprofilestop()
-- ... work ...
if t0 then Perf.Note("bucketName", debugprofilestop() - t0) end
```

`tests/test_perf.lua` holds the declared set to what it can reach, so a bucket added without a case fails.

## Offline scenarios and frame budgets

`tests/perf.lua` (outside the gate, performance-§9) runs once per client, and each run uses that client's shipped rules:

```sh
~/.claude/dev-copilot/bin/ka0s-bounded lua tests/perf.lua
KA0S_KIT_CLIENT=forever ~/.claude/dev-copilot/bin/ka0s-bounded lua tests/perf.lua
```

It fails when a row is over. The times below are the middle of six runs, three for each client, on the developer's machine on 2026-12-30. They
say which work is large and which is small, not what a player's machine takes. `tests/test_perf.lua` holds this page and the scenarios to each other.

The four scenarios the plan asked for, and the rows that are them:

- `busy_channel`: `busy_channel`, and `learn_busy_channel` for learning alone.
- `no_match_message`: `no_match_message`, and `judge_200_rules` with 200 rules.
- `board_2000_rows`: `boardDraw2000`, `boardScroll`, `boardQuery2000`, `boardPrune2000`, `tagsTabDraw2000` and `tagsTabMove2000`.
- `addon_burst`: `addon_burst_100_step`, `addon_burst_1000_step` and `addon_line_noted`.

### What can take a frame

These go through `tests/_kit/perf_budget.lua` (performance-§13) and are held to the owner's 16 ms times the kit's machine factor, and to the
ceilings for memory and client calls. **The ceilings are in `tests/perf.lua`, beside each row**: the larger of the two clients plus about 2%. The
commit that moves one says why.

| Row | What it is | About, ms |
|---|---|---|
| `windowFirstOpen` | The window's first opening, with the board | 5 |
| `windowReopen` | Closing it and opening it again | 0.2 |
| `windowRender` | One repaint | 0.2 |
| `windowApplySettings` | A changed setting on the open window | 0.3 |
| `testModeToggle` | Test mode on or off: made-up ads filed, the player's rules copied | 6 |
| `reportDiagnostics` | The diagnostics report | 1 |
| `simToggle` | The simulator's panel opened or closed | 2 |
| `settingsChatOpen` | The Chat page's first opening, with two player channels | 1 |
| `settingsChatTabs` | A click on a tab of that page | 1.4 |
| `settingsFloatOpen` | The Floating buttons page's first opening, with a box for each tag | 0.8 |
| `settingsFloatTabs` | A click on a tab of that page | 1.4 |
| `rulesRebuild200` | What the first message after a change to a rule pays: the index of 200 rules built again | 12 |
| `boardQuery2000` | A search of a full board | 1.7 |
| `boardPrune2000` | Looking for old rows on a full board | 0.2 |
| `boardDraw2000` | A full board drawn, sorted by price. A burst of messages costs the open window this, at most twice a second | 9 |
| `boardScroll` | A scroll by 40 ads, every row on show filled anew | 0.4 |
| `rulesTabOpen` | The Rules tab's first opening | 5 |
| `rulesTabType200` | A letter typed in a rule, with 200 rules there | 0.6 |
| `rulesTabScroll` | A scroll of the list of rules | 0.2 |
| `chatMenuOpen` | A right-click on a name in chat, when each of the 512 lines that are remembered had a speaker of its own | 4 |
| `chatMenuFilter200` | *Filter* pressed there: a rule made, opened and tried, with 200 rules there | 7 |
| `suggestOpen10` | The suggestions page's first opening, with ten long ones | 9 |
| `suggestDraw10` | The same page drawn again | 0.8 |
| `shareExport200` | 200 rules as a string | 17 |
| `shareImport200` | What such a string would change | 22 |
| `shareApply200` | What taking it over comes to: 200 rules saved as one change, and the index built after it | 20 |
| `tagsTabOpen` | The Tags tab's first opening, over a full board | 4 |
| `tagsTabDraw2000` | The draw it does every two seconds | 2 |
| `tagsTabMove2000` | A tag moved, and that draw | 4 |
| `mutedTabOpen` | The Muted tab's first opening, with 200 players | 3 |
| `mutedTabDraw200` | The Muted tab with 200 players | 0.6 |
| `notifyOpen150` | The notification list opened with 150 entries | 1.3 |
| `notifyDraw150` | One more entry while it is open | 0.7 |
| `windowFold` | The window folded to its title bar, or unfolded | 1.4 |
| `floatFirstBuild` | The floating ring, ticker and tag stack built and drawn, all three on, in the frame after the login | 2 |
| `floatBurst40` | Forty ads at once with the floating ring, ticker and tag stack on the screen: each noted, then one draw, the broker's title with it | 0.8 |
| `floatMotionTick` | One frame of an animation on each of the three | 0.1 |

`shareExport200`, `shareImport200` and `shareApply200` are over 16 ms without the machine factor. Each runs once, at a button's press.

**What a string can cost at the most.** Strings come from strangers, so `modules/Share.lua` limits what one costs and not only how long it is
([data-flow.md](data-flow.md#import-and-export)). Taking 2,000 new tags over took 15 to 18 s while each was saved by itself, and 500 tags, the most a string may now hold, take 5 ms. The costliest patterns a
string could hold took 3.5 s and 350 MB at the next message, and a list of 1,900 words named 4,000 times took 5 s. A list that said it had one word and put 2,000 in, or
one of 900 phrases of 120 words, took 3 s. Several strings together may cost half as much again as one. The costliest strings that are still read take under 0.6 s to read and
under 0.45 s at the next message, 400 patterns as long as they may be.

**The chat menu** reads the names of the latest speakers, since none may become a condition. A speaker who is not in the message costs one reading of the
name and nothing else; with three readings and a look in every list, `chatMenuOpen` took 11 ms and `chatMenuFilter200` 16 ms.

### What one message costs

| Row | What it is | Limit, ms | About, ms |
|---|---|---|---|
| `busy_channel` | New lines, ads of every kind and a third of them talk, all the way: the event, the filter of three windows, judging, a full board, learning | 0.3 | 0.2 |
| `foreign_talk` | The same way for new lines in Russian that the language filter takes, with all the rows of its own there may be. Measured on a busy machine, where `busy_channel` took 0.3 | 0.3 | 0.35 |
| `no_match_message` | The same way for a long line of talk that has many of the rules' words and matches none | 0.3 | 0.2 |
| `chat_line_3_windows` | A line that was said before, the same way, with 200 rules | 0.2 | 0.04 |
| `judge_200_rules` | Judging alone, 200 rules on, no rule matches | 0.2 | 0.01 |
| `judge_200_repeat` | An ad that is on the board already | 0.2 | 0.04 |
| `judge_200_worst` | A line of full length from a new sender while the board is full | 1 | 0.3 |
| `judge_200_one_sender` | A sender with many long ads, all different | 1 | 0.4 |
| `judge_200_regex` | Most of the 200 rules are patterns, and none could match | 0.2 | 0.05 |
| `judge_200_regex_ad` | A short ad that opens like all of them | 0.2 | 0.06 |
| `judge_200_regex_full` | A full line that does | 1 | 0.4 |
| `judge_200_regex_worst` | Patterns that need nothing the full line lacks, so that it uses up `NS.Rules.PATTERN_STEPS` | 1 | 0.8 |
| `learn_busy_channel` | Learning alone, with 500 messages and 2,000 phrases held: a busy channel's mix | 0.1 | 0.07 |
| `learn_busy_longest` | The same for a line of full length from a new sender. Its time is printed and not judged | none | 0.13 |
| `addon_line_noted` | A line another addon prints, in the hook. The client's own call stack is not in it, which only an in-game capture can tell | 0.1 | 0.01 |

`learn_busy_longest` takes about as long as the limit for learning, so a busy machine alone put it over. It is held to what is the same on every machine, 5,900 bytes and one
call of the client a message.

Each limit is taken times the kit's machine factor, which is 2. The limits for judging are the owner's (spec §4): with 200 rules on, 0.2 ms for a typical message and
1 ms for the worst. `busy_channel`, `no_match_message` and `foreign_talk` have the shipped rules alone, as a new player does, and 0.3 ms, for judging and learning
together. Learning's time holds 0.02 to 0.03 ms for cleaning the line, which the judge has done by then.

### Work done in steps

| Row | What it is | Limit, ms | The longest, ms |
|---|---|---|---|
| `learn_search_step` | One step of a whole search for suggestions | 10 | 2.3 |
| `addon_burst_100_step` | One step of filing a hundred different addon lines that came at once, and taking them out of chat | 10 | 7.9 |
| `addon_burst_1000_step` | The same for a thousand, the most that may wait | 10 | 4.7 |

A step ends at the next place it can stop, so it runs a little past the time it aims for (`NS.Learn.STEP_MS`, `NS.AddonLines.STEP_MS`). The limit is the kit's for one step, 5 ms, times the machine
factor. A search takes about 130 steps, the hundred lines two or three, and the thousand about 20.

### For comparison only

No limit: `settingsRead` (a setting read), `windowRender` once more with its garbage counted, `cleanMessage` (one line through `NS.Clean.Text`), `rulesNoMatch200` and
`rulesMatch200` (a clean message against 200 rules, matched by none and by some), `regexNoMatch` (an ordinary pattern looking through a whole line for nothing)
and `regexStepLimit` (a pattern that uses up all 5,000 steps, the most one regex can cost).

### After the login

Nothing slow runs in the frame of the login. The floating buttons are built in the next one, which is `floatFirstBuild`, and drawn a frame after each loading screen and each fight, once
([data-flow.md](data-flow.md#the-floating-buttons)). The library loads the fonts of the pickers and of the skin picker in small steps some seconds after the login, once a session for every addon
(`fontPreload` and `skinPickerWarm` in `settings/OptionsSetup.lua`). Some seconds later, out of combat, `NS.WhenIdle` takes out old ads on every realm's board and builds the rules' index (`modules/Listen.lua`). A line that
comes sooner builds the index itself, which is `rulesRebuild200`.

## Timed in the game

The window's opening, a tab that is opened and the fold are timed each time (`NS.DebugLog:OpenTimer`). With `/cs debug on` each writes a `[TIMING]` line, which says so when it is over the
owner's budget of 50 ms for an opening or 16 ms for the others. The diagnostics report has the first, last and longest time of each.

## Large data

None. Chat Sorter reads no ForeverDB data and declares `LibKa0s forever: no`.

## Taking an in-game capture

`/cs perf` shows the steps. See [perf-analysis/README.md](perf-analysis/README.md).
