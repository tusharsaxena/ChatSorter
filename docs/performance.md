# Performance — Ka0s Chat Sorter

The harness is LibKa0s-Perf-1.0 (`core/PerfSetup.lua`), with captures in `ChatSorterPerfDB`.

## Buckets

Five. `chatLine` (`modules/Listen.lua`) is a chat line read, from the event or the filter to the answer. A line shown in three windows
notes it four times. `addonLine` (`modules/AddonLines.lua`) is a line without a chat event traced to its addon, inside the hook, and
`addonBatch` one step of filing such lines and taking them out. `learnStep` (`modules/Learn.lua`) is one step of looking for suggestions.
`boardDraw` (`modules/Board.lua`) is one draw of the open board: read, put in order and painted. A bucket is bracketed in the gated shape (performance-§2):

```lua
local t0 = Perf.on and debugprofilestop()
-- ... work ...
if t0 then Perf.Note("bucketName", debugprofilestop() - t0) end
```

`tests/test_perf.lua` holds the declared set to what it can reach, so a bucket added without a case fails.

## Offline scenarios and frame budgets

`tests/perf.lua` (outside the gate, performance-§9) runs the frame-budget checks through
`tests/_kit/perf_budget.lua` first (performance-§13): the window's first opening, a
reopening, a repaint and a settings change on it, test mode's start and end (`testModeToggle`: about 2.5 ms each, for filing the made-up ads and copying the player's rules), the diagnostics report, and the rules'
index built again with 200 rules on (`rulesRebuild200`, what the first message after a change to a rule pays).
`boardQuery2000` and `boardPrune2000` search and prune a full board. `boardDraw2000` draws one sorted by price, which is what a burst of
messages costs the open window, at most twice a second; it took about 8 ms. `boardScroll` and `boardScrollCompact` scroll it by
40 ads, where every row on show is filled anew, in about 0.4 and 0.2 ms. `rulesTabOpen` builds the Rules tab, `rulesTabType200` types a letter in a
rule with 200 rules there, and `rulesTabScroll` scrolls the list: about 4, 0.5 and 0.2 ms. `shareExport200` and `shareImport200` put 200 rules in a string and work out what
one would change, about 12 and 20 ms, each once at a button. `tagsTabOpen` builds the Tags tab over a full board, `tagsTabDraw2000` is the draw it does every two
seconds, and `tagsTabMove2000` moves a tag as well: about 3, 1.8 and 3.3 ms. `mutedTabDraw200` draws the Muted tab with 200 players, about 0.5 ms. `suggestOpen10` opens the suggestions page with ten
long ones and `suggestDraw10` draws it again: about 11 and 0.8 ms. `notifyOpen150` opens the notification list with 150 entries held
and `notifyDraw150` adds one while it is open: about 1.6 and 0.6 ms. Each prints one `budget:` line, held to the owner's 16 ms times the kit's machine factor and to the ceilings
in the file. Then the orientation table: `settingsRead`, `windowRender`,
`cleanMessage` (one chat line through `NS.Clean.Text`, filling the same table again), `rulesNoMatch200` and
`rulesMatch200` (a message against 200 rules, matched by none and by some), `regexNoMatch` (an ordinary
pattern looking through a whole line for nothing) and `regexStepLimit` (a pattern that uses up all 5,000 steps,
the most one regex can cost).

**Judging has a budget of its own** (spec §4): with 200 rules on, 0.2 ms for a typical message and 1 ms for the worst. Nine rows of
the table are held to it, times the kit's machine factor, and one over fails the run: `judge_200_rules` (no rule matches),
`judge_200_repeat`, `judge_200_worst` (a line of full length from a new sender while the board is full) and `judge_200_one_sender`
(a sender with many long ads, all different). On 2026-12-30 they took about 0.01, 0.03, 0.25 and 0.4 ms.
The other four have a pattern in most of the 200 rules: `judge_200_regex` (a line none could match), `judge_200_regex_ad` (a short ad
that opens like all of them), `judge_200_regex_full` (a full line that does) and `judge_200_regex_worst` (patterns that need nothing the
full line lacks, so the message uses up `NS.Rules.PATTERN_STEPS`). They took about 0.06, 0.06, 0.3 and 0.8 ms.
`chat_line_3_windows` is a line all the way from the client, the event and then the filter of three windows, held to the same 0.2 ms. It took
about 0.03 ms.

**Learning** has 0.1 ms to count a message, with 500 messages and 2,000 phrases held: `learn_busy_channel` is a busy channel's mix of ads
and talk, `learn_busy_longest` a line of full length from a new sender. They took about 0.07 and 0.11 ms, about 0.02 and 0.03 ms of
it for cleaning, which the judge has done by then. `learn_search_step` is the longest step of a whole search over that, held to
four times the 1 ms it aims for: a step ends at the next place it can stop. The search took about 80 ms in 80 steps.

**Addon lines** have 0.1 ms in the hook (`addon_line_noted`; it took about 0.02 ms, without the client's own call stack, which only an
in-game capture can tell). `addon_burst_100_step` is the longest step of a hundred different lines at once, held to four times
`STEP_MS`. The hundred took about 30 ms in 7 steps, the longest 4.5 ms.

## Large data

None. Chat Sorter reads no ForeverDB data and declares `LibKa0s forever: no`.

## Taking an in-game capture

`/cs perf` shows the steps. See [perf-analysis/README.md](perf-analysis/README.md).
