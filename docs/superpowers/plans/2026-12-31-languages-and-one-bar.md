# Languages, one bar and the broker: implementation plan

> **For agentic workers:** built by a dynamic workflow, one agent for each item, a review after each milestone. Read the spec first. An item is done when a commit whose subject starts with its id is on the branch.

**Goal:** filter messages in other scripts, join the ring and the ticker into one bar with a list to click, and add a broker with the same views.

**Architecture:** a pure script reader feeds the judge. One model of what is new (`modules/Fresh.lua`) feeds the ring, the ticker, the stack, the broker and one shared list.

**Tech stack:** Lua 5.1, Ace3, LibKa0s v1.149.0, LibDataBroker-1.1, the vendored testkit.

**Spec:** `docs/superpowers/specs/2026-12-31-languages-and-one-bar-design.md`. Its table *Decided after the approval* wins.

## Global constraints

- The repo's `CLAUDE.md`: its four hard rules, the standard, no edit under `libs/` or `tests/_kit/`, no version bump. A deviation the spec does not name stops the item: report it as blocked.
- One codebase for Retail and WoW Forever. Every client read goes through `NS.Compat`.
- Gate before each commit: both client profiles 0 failed, luacheck 0/0, no authored `.lua` over 1500 lines, no function over CCN 15. Run the three parts at the same time.
- Every string through `L["..."]` and into `locales/enUS.lua` in key order. Sample names are `Sample...` or `Mock...`.
- `modules/Judge.lua` stays free of garbage for a message that passes. `tests/perf.lua` stays within its limits.
- Not released yet: no migration and no old default kept.
- Subjects start `<ID>: `. Agents never push, merge, stash, tag or touch `master`. The lead does.

## Review focus

1. An English message with a Chinese player's item link, or with one Cyrillic look-alike letter: stays in chat. (CS-L1)
2. A friend or guild member writing Russian in General: filed, never hidden. (CS-L2)
3. A busy Russian General chat: the board keeps its ads, for the 500 row cap. (CS-L2)
4. The mouse going from the ring to the list over the gap, and a list whose ad is pruned while it is open: neither closes early nor raises. (CS-B2)
5. A bar at the right edge, scaled, after a change of screen size: on the screen and where the ring was. (CS-B3)

## Files

| File | For |
|---|---|
| `modules/Script.lua` (new) | which script a message is in |
| `modules/LanguagePane.lua` (new) | the Languages view of the Tags tab |
| `modules/FreshList.lua` (new) | the list under the ring and the broker |
| `modules/Broker.lua` (new) | the broker object, its title, clicks and menu |
| `modules/Judge.lua`, `Store.lua`, `Learn.lua`, `Tester.lua`, `Demo.lua` | the filter's place in each |
| `modules/Fresh.lua`, `Float.lua`, `FloatRing.lua`, `FloatTicker.lua` | the bar |
| `settings/FloatRows.lua`, `settings/PageRows.lua`, `defaults/Profile.lua`, `defaults/Rules_Shared.lua` | settings and defaults |

## Track A: languages (branch `build/2026-12-31-languages`)

### CS-L1: read the script of a message

Create `modules/Script.lua`, `tests/test_script.lua`; the TOC, `docs/module-map.md`, the suite table in `docs/testing.md`.

Produces:
- `NS.Script.KEYS = { "cyrillic", "chinese", "korean", "japanese" }`
- `NS.Script.Of(raw, conf) -> string|nil`: the key of the largest script that is on when their share reaches `conf.share`, else nil. `conf` is `profile.languages`.
- `NS.Script.OwnKey(locale) -> string|nil`: ruRU cyrillic, zhCN and zhTW chinese, koKR korean.

Rules: the spec's *What counts*. Blocks: Cyrillic U+0400 to U+052F; Han U+3400 to U+4DBF, U+4E00 to U+9FFF, U+F900 to U+FAFF, U+20000 up to U+323AF; kana U+3040 to U+30FF, U+31F0 to U+31FF, U+FF66 to U+FF9D; Hangul U+1100 to U+11FF, U+3130 to U+318F, U+AC00 to U+D7AF. Any other letter outside ASCII counts to the whole only. No byte from 0xD0 up: nil after one search.

- [ ] Tests first, each both ways round its limit:
  - `script: plain English, accents, emoji and numbers are none`
  - `script: each of the four is told, in text alone and among English`
  - `script: at the share it counts, just under it does not` (10%, 50%, 100%)
  - `script: a link's name counts only with a letter of the four` (English item link in Chinese text; a message of Cyrillic quest links only)
  - `script: Han, kana and Hangul weigh double`
  - `script: under three letters is none, a look-alike letter too`
  - `script: with kana the Han is Japanese, without it Chinese`
  - `script: one that is off counts as other letters`
  - `script: broken bytes raise nothing`
- [ ] Implement, gate, commit.

### CS-L2: the judge gives the tag

Modify `defaults/Rules_Shared.lua` (tag `languages`, name "Other languages", color `8fa3b8`, order 155, chat `block`, no rule), `defaults/Profile.lua` (`languages = { cyrillic, chinese, korean, japanese = true, share = 0.5 }`, the client's own off), `modules/Judge.lua`, `Store.lua`, `Learn.lua`, `Tester.lua`, `Demo.lua`, `settings/PageRows.lua` (five rows, not drawn, one onChange); their suites; `docs/schema.md`, `data-flow.md`, `scope.md`.

Consumes CS-L1. Produces: `row.script` (a key or nil), `NS.Store.ScriptCounts() -> { key = n }`, `NS.Store.MAX_LANGUAGE_ROWS = 500`, `Tester.Explain(...).script`, `NS.Judge.LANGUAGE_TAG = "languages"`.

- [ ] Tests first:
  - `judge: a message in another script gets the tag and is blocked`, `judge: with a rule's tag as well it has both, and block wins`
  - `judge: a friend's, a guild member's and the player's own stay in chat`, `judge: a muted player is muted first`
  - `judge: with the tag removed or every script off nothing is read` (count the calls)
  - `judge: a hidden value is never read`, and the no-garbage case for a message that passes
  - `store: at most 500 rows of the tag alone, and no ad goes for them`
  - `learn: what the filter takes is not learned, and what was held or suggested goes`, also after a change of setting
  - `tester: it says when the filter catches a message`
  - `settings`: the `EFFECTS` rows; own-language default for ruRU, zhCN, zhTW, koKR and enUS
- [ ] Implement, `lua tests/perf.lua`, gate, commit.

### CS-L3: the Languages view

Create `modules/LanguagePane.lua`; modify `modules/TagsTab.lua` (a third kind, `languages`), `modules/TagPane.lua` (what gives the tag); `tests/test_tags_tab.lua`; `docs/settings-panel.md`, `module-map.md`.

Look: deck slide 20. The share is set with the skin's own control, 10% to 100% in steps of 5. A press works at once. Number: `Store.ScriptCounts`.

- [ ] Tests first: `tags: the third view lists four scripts with a switch and a number`, `tags: a switch and the share are saved for the profile and work on the next message`, `tags: with the tag removed the view says the check is off`, `tags: the tag's pane says what gives it`, one for the view in test mode.
- [ ] Implement, gate, commit.

## Track B: the bar and the broker (branch `feat/2026-12-31-languages-one-bar`)

### CS-B1: the rim shows what is new

Modify `modules/Fresh.lua`, `modules/FloatRing.lua`, `tests/test_float.lua`, `docs/data-flow.md`, `docs/settings-panel.md` (*Fixed by design*).

Produces: `Fresh.Shares() -> { tag, ... }` of at most 16, from new ads only, an ad under its first tag that counts. Up to 16 one part each. Past 16 the largest remainder of `16 * n / total`, each tag at least one part while there are no more than 16 tags, in the tags' order.

- [ ] Tests first: `float: the rim is what is new` with 0, 1, 16 and 17 ads; `float: past sixteen each tag has its share and at least one`; `float: the rim is empty once the board was open, and the ticker keeps the ad`.
- [ ] Implement, gate, commit.

### CS-B2: the list to click

Create `modules/FreshList.lua`, `tests/test_fresh_list.lua`; modify `modules/FloatRing.lua` (its own list goes), `defaults/Profile.lua` (`float.ring.peek = 10`), `settings/FloatRows.lua` (none, 3, 5, 10, 15), `modules/Board.lua` if needed; docs as above.

Produces:
- `NS.FreshList.Enter(anchor, opts)` and `NS.FreshList.Leave(anchor)`; `opts = { tags = bool, ads = number, place = "under"|"center" }`. It closes 0.3 s after the mouse left both.
- `NS.FreshList.Close()`, `NS.FreshList.Repaint()` (called from the one draw), `NS.FreshList.IsOpen(anchor)`.

A chip: `Board.OpenTag(id)`, so that only its number clears. An ad: `Board.Reveal(id)`. Age from `row.last`, short words. Never wider than 380 px, on the screen, over or under its anchor by the room there is. It closes on a click, on the anchor's hiding and on the stand-down. The ring stays lit while it is open. Look: deck slide 22.

- [ ] Tests first: `list: chips busiest first, then the latest ads with who and when`; `list: a chip opens the board on its tag and clears that number only`; `list: an ad opens the board at that ad`; `list: it stays while the mouse crosses, and closes 0.3 s after`; `list: an ad that went while it is open is dropped, and a click on it raises nothing`; `list: ten ads to start, and as many as are set`; `list: nothing new, no chips`; `list: closed by the stand-down, and no timer is left`; `list: with peek at none the ring opens none`.
- [ ] Implement, gate, commit.

### CS-B3: one bar

Modify `modules/Float.lua`, `FloatRing.lua`, `FloatTicker.lua`, `defaults/Profile.lua` (`float.join = true`), `settings/FloatRows.lua` (the switch on *General*; the ticker's width to 500; its place, scale, opacity, lock and show rows grayed with the reason while joined), `tests/test_float.lua`, `test_settings.lua`; docs.

Produces: `Float.IsJoined() -> bool` (the switch, and both on). Joined: bar width 64 + the ticker's width, line 42 px high, starting at the ring's middle, ring on top. Look: deck slides 17 to 19.

- [ ] Tests first: `float: joined there is one funnel, one number and one place`; `float: joined the ad has the first line, the name and tag the second`; `float: with no ad, or past the hold time, only the ring is there` and the folded line takes no click; `float: joined the ring's settings hold, and apart the ticker's own return, place included`; `float: with one of them off the other stands alone`; `float: at the right edge the line grows to the left` (scaled, after a new screen size); `float: drag, right click and fade work on the line`; `float: a click on the line opens its ad`; `float: alone, a long name gives way to the ad down to 50`; `float: joined in combat nothing moves by itself`.
- [ ] Implement, gate, commit.

### CS-K1: the broker

Create `modules/Broker.lua`, `tests/test_broker.lua`; modify `modules/Fresh.lua` (counts while the addon is on; one draw for all), `defaults/Profile.lua` (`broker = { view = "count", letters = 40, tags = 3, alerts = true, list = "both", ads = 10 }`), `settings/FloatRows.lua` and `Pages.lua` (tab *Broker*), `core/PerfSetup.lua` (bucket `brokerDraw`), `docs/ARCHITECTURE.md` (the deviation row: launcher-§1 and anti-pattern #81, the owner, 2026-12-31, re-check when the standard allows a data source); docs.

Produces: `NS.Broker.Object()`, `NS.Broker.Paint()`, `NS.Broker.NextView()`. `OnEnter` and `OnLeave` only, no `OnTooltipShow`, or some displays would show two. A color code in an ad never reaches the title but as the addon's own. Cut by characters, not bytes. While the addon is off a click does what slash-commands-§7 lets a launcher do. Look: deck slides 21 to 23.

- [ ] Tests first: `broker: one data source beside the launcher, not given to LibDBIcon`; one for each view; `broker: letters are cut whole, Cyrillic too, and codes do not leak`; `broker: alerts in their colors, only those with something new`; `broker: written only when it changes, and a burst is one draw`; `broker: left, shift and right click`; `broker: the list by what is set`; `broker: off with the addon and back`; `broker: no library, no error`; `broker: test mode's ads and none of them after`.
- [ ] Implement, `lua tests/perf.lua`, gate, commit.

## Track C: addon rules (branch `build/2026-12-31-addon-rules`, from the feature branch after M1)

### CS-R1: rules that look at addon lines

Modify `modules/Rules.lua`, `Judge.lua`, `AddonLines.lua`, `Tester.lua`, `Share.lua`, `Demo.lua`, `defaults/Rules_Shared.lua` (rules `addon_all`, `addon_errors`, `addon_startup`; tags `addon_errors` order 170 chat `show`, `addon_startup` order 180 chat `hide`); their suites; `docs/schema.md`, `data-flow.md`, `scope.md`.

Produces:
- A rule's `source` (`"addon"` or nil) and `addons` (a list of folders or nil), kept by `Save`, `Reset`, export and import. An addon rule may have no words; one for players still may not. It keeps no `side` and no `channels`.
- `NS.Rules.MatchAddon(c, addon, again) -> hits, partly`, as `Rules.Match`, which never answers an addon rule.
- `NS.Judge.AddonLine(msg, keep) -> verdict`, with the tags of the rules that match, then what the spec says decides.
- `NS.Tester.Explain(raw, edited)`, for `edited.source == "addon"` against addon rules.

- [ ] Tests first:
  - `rules: an addon rule is not asked about players, nor a player rule about addons`
  - `rules: without words it takes every line, from the addons it names or from all`
  - `judge: an error stays in chat and has both tags`, `judge: a line no rule matches is left alone and not filed`
  - `judge: a tag on block wins over an addon set to show, and show wins over hide`
  - `judge: an answer to a command is asked of no rule`, `judge: a hidden value is never read`
  - `share: source and addons go out and come back`, and a bad value of either is refused
  - `learn: an addon rule covers no player's message`
  - the ready-made rules against made-up lines: errors, "no errors found", startup lines, plain ones
  - 1,000 lines at once stay within `STEP_MS` a frame, and `tests/perf.lua` within its limits
- [ ] Implement, gate, commit.

### CS-R2: the Rules tab for them

Modify `modules/RuleDraft.lua`, `RuleEditor.lua`, `RulesTab.lua`, `RuleMenu.lua`, `RuleFrom.lua`, the board's menu, `TagPane.lua` (the Addons tag's rules are listed like any other's), `TagsTab.lua` (the sentence over *Other addons*); their suites; `docs/settings-panel.md`, `data-flow.md`, `common-tasks.md`.

Look: deck slides 24 to 26.

- [ ] Tests first: `rules tab: look at says whose lines, and changes the sentence`; `rules tab: changed to addons the side and channels go, and undo brings them back`; `rules tab: addons are picked, taken off, and one not installed stays`; `rules tab: the mark in the list gives way to a state`; `rules tab: changed to players without words it says why it cannot be saved`; `rules tab: the tester answers for an addon's line`; `board: make a rule from an addon's line`; `rules tab: text and regex for an addon rule`.
- [ ] Implement, gate, commit.

## Milestones

| | Items | At its end, by the lead |
|---|---|---|
| M1 | CS-L1, CS-L2, CS-L3 and, beside them, CS-B1, CS-B2, CS-B3 | review and fixes for each track, merge track A into the feature branch, full gate, push |
| M2 | CS-K1 and, beside it, CS-R1, CS-R2 | review and fixes for each track, merge track C into the feature branch, full gate, push |
| M3 | CS-END: smoke rows with blank results, README, the generated `docs/test-cases.md`, the docs against the code, `tests/_kit/run-automated-tests.sh` | a review of the whole branch, fixes, push, hand over to the owner |
| End | Only on the owner's word: merge to `master`, push, then delete this run's branches and worktrees | |

## Resume

1. `git log --oneline master..feat/2026-12-31-languages-one-bar` and the same for `build/2026-12-31-languages`: an item with a commit under its id is done.
2. Worktrees may be gone after a reboot: `git worktree prune`, then add them again from the branches, each with a `LibKa0s` link beside it, which the vendor test needs.
3. Dirty tree: read the diff and finish it. Never discard unread work.
4. Start the workflow again with the items that are left, then go on at the milestone's end.

This run made: the branches `feat/2026-12-31-languages-one-bar`, `build/2026-12-31-languages` and `build/2026-12-31-addon-rules`, their worktrees, no stash. The older `build/2026-12-31-fix-*` and `feat/2026-12-31-review-audit` are another run's: leave them.

## Ledger

| Checkpoint | When | At | Gate |
|---|---|---|---|
| Plan | 2026-12-31 | this commit | green |
| M1: CS-L1 to CS-L3, CS-B1 to CS-B3, both reviewed and fixed | 2026-12-31 | the merge CS-M1 | 738 passed, 0 failed, 1 skipped on both clients; luacheck 0/0; perf 0 over |
| M2: CS-K1, CS-R1, CS-R2, both reviewed and fixed | 2026-12-31 | the merge CS-M2 | 787 passed, 0 failed, 1 skipped on both clients; luacheck 0/0; perf 0 over |
| M3: CS-END (as CS-DOCS, CS-REVIEW, CS-VFY, CS-GATE) | 2026-12-31 | the commit CS-GATE | 795 passed, 0 failed, 1 skipped on both clients; luacheck 0/0; perf 0 over; CCN at most 15 |
| Owner says merge | 2026-12-31 | the merge into `master` | the word was given; the smoke-test results in `docs/smoke-tests.md` are still blank |
