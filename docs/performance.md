# Performance — Ka0s Chat Sorter

The harness is LibKa0s-Perf-1.0 (`core/PerfSetup.lua`), with captures in `ChatSorterPerfDB`.

## Buckets

None yet. Nothing in the scaffold runs on a hot path, and an empty bucket would measure nothing. Reading chat
will be one, and declares the first ones, each bracketed in the gated shape (performance-§2):

```lua
local t0 = Perf.on and debugprofilestop()
-- ... work ...
if t0 then Perf.Note("bucketName", debugprofilestop() - t0) end
```

`tests/test_perf.lua` holds the declared set to what it can reach, so a bucket added without a case fails.

## Offline scenarios and frame budgets

`tests/perf.lua` (outside the gate, performance-§9) runs the frame-budget checks through
`tests/_kit/perf_budget.lua` first (performance-§13): the window's first opening, a
reopening, a repaint and a settings change on it, test mode's start and end, the diagnostics report, and the rules'
index built again with 200 rules on (`rulesRebuild200`, what the first message after a change to a rule pays).
Each prints one `budget:` line, held to the owner's 16 ms times the kit's machine factor and to the ceilings
in the file. Then the orientation table: `settingsRead`, `windowRender`,
`cleanMessage` (one chat line through `NS.Clean.Text`, filling the same table again), `rulesNoMatch200` and
`rulesMatch200` (a message against 200 rules, matched by none and by some), `regexNoMatch` (an ordinary
pattern looking through a whole line for nothing) and `regexStepLimit` (a pattern that uses up all 5,000 steps,
the most one regex can cost).

## Large data

None. Chat Sorter reads no ForeverDB data and declares `LibKa0s forever: no`.

## Taking an in-game capture

`/cs perf` shows the steps. See [perf-analysis/README.md](perf-analysis/README.md).
