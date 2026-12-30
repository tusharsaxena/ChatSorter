# Proposed changes

## HLD

1. **Retail talk stays in chat** (F-001, F-002). Bring the four Retail rules to the shape Forever has: opening words match alone, plain words only without `{talk}`. Rejected: switching the
   Retail placeholders off, which leaves Retail with almost no Goods; and starting every tag on Show, which drops the point of the addon.
2. **Counts and places that stay true** (F-004, F-007 to F-009). Small local fixes.
3. **Saved data follows the setting** (F-005, F-006).

No upstream change is needed.

## LLD

| ID | Findings | Change | Risk |
|---|---|---|---|
| C-01 | F-001 | `defaults/Rules_Retail.lua`: split `goods`, add `-{talk}` (below) | Some true ads in plain words stay in chat. "are you buying that" and "looking for the raid entrance" still match: `talk` lacks them |
| C-02 | F-002 | `mythic` and `raids`: `chat = "once"` | More lines in Retail chat. The owner's call |
| C-03 | F-003 | `modules/Store.lua`, `likeness`: no repeat when the two differ in a word of the list `role` or `class` | A seller of several roles gets more rows |
| C-04 | F-004 | `modules/FloatTicker.lua:75`: measure with `GetUnboundedStringWidth`, or after `SetWidth(0)` where it is missing | None known |
| C-05 | F-005 | `Store.Prune` also walks the other boards of `sv.factionrealm`, at login and when the setting changes, not every five minutes | One pass over saved rows at login |
| C-06 | F-006 | Say in the tooltip that phrases without names are still counted, or keep them for the session when `keep == 0` | The first is text only |
| C-07 | F-007 | `Fresh.lua:157`: count unless the player's own board is on the screen, by the test `:162` uses | None known |
| C-08 | F-008 | `Store.newRow` sends `changed()` once after dropping rows | One more message at the limit |
| C-09 | F-009 | `Float.show`: no `place` while `f.moving`; `OnHide` stops the move and clears `moving` | None known |
| C-10 | F-010 | `PR.AddChannel` refuses a game channel's name and points to its switch above | None known |
| C-11 | F-011 | Tests for the chip's two color pairs and its width; `math.min` against the cell | Moves the test count, the badge and `docs/test-cases.md` |
| C-12 | F-012 | Record the probe results, then correct the limitation line | Docs only |

C-01:

```lua
{ id = "goods", ..., when = '{trade words} -{boost} -{runs} -"saved heroic"' },
{ id = "goods_spoken", ..., when = '{selling} / {buying} -{trade words} -{boost} -{runs} -"saved heroic" -{talk}' },
-- orders, mythic, raids: the same words with -{talk} at the end
```

Tried in a scratch copy: the TALK list goes from 7 false hits to 0. One test fails and has to follow the new id: `defaults_retail_table` expects `goods` for "buying sample ore". For the two lines
that still match, add "are you" to `talk` and have `mythic` and `raids` ask for `lf`, `lfm` and the like instead of "looking for". That part was not tried.

**Standards conformance.** C-01 keeps one list per client (clients-§5). C-05 keeps `modules/Store.lua` the one writer of the rows (architecture-§5).
