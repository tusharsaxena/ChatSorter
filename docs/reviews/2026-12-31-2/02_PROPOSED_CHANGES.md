# Proposed changes

## HLD

1. **Talk stays in chat** (G-001, G-010). Only the abbreviations are enough by themselves; phrases need the same care as *selling* and *buying*. Rejected: `-{talk}` on every *with WTS* rule, since an
   ad such as "WTS boost, dont be shy" would then be lost.
2. **What a question, a draft or a box belongs to is fixed when it is opened** (G-002, G-008, G-012, G-013). Rejected: closing every open question on a change of page, which hides the cause.
3. **One way to compare names** (G-004, G-014, G-015). Compare cleaned with cleaned, and count only tags that are there.
4. **A string is a trust boundary** (G-006, G-007, G-009). Take it over in one go, with limits by what it costs. Rejected: spreading it over frames, which leaves rules half changed in between.
5. **Prices** (G-005) and **small repairs** (G-003, G-011, G-016 to G-024), each on its own.

No upstream change is needed.

## LLD

| ID | Finding | Change | Files | Risk |
|---|---|---|---|---|
| C-001 | G-001 | Leave only `wts`, `wtb` and `wtt` in `trade words`. Put the five phrases where the plain words `selling / buying` are, in the rules that have `-{talk}`. Add the lines above to TALK. | `defaults/Rules_Shared.lua`, `defaults/Rules_Retail.lua`, `defaults/Rules_Forever.lua`, `tests/test_defaults.lua` | Some true ads with a phrase and a word of `talk` stay in chat. `defaults_opening_word_is_never_lost` asks for "%s for sale, dont be shy" and has to say this new rule on purpose |
| C-002 | G-002 | Keep `kind` in a local when the question is asked, in `Tab.Remove` and `Tab.Reset`. | `modules/RulesTab.lua`, `tests/test_rules_tab.lua` | None known |
| C-003 | G-003 | Pass how long to `Tab.Mute`: the tab its own choice, the verb always for good. | `settings/Slash.lua`, `modules/MutedTab.lua`, `tests/test_slash.lua` | None known |
| C-004 | G-004 | Hold the search text against the addon's name cleaned the same way, or give `Board.ShowAddon` a filter by addon. | `modules/Store.lua`, `tests/test_store.lua` | None known |
| C-005 | G-005 | Join groups of exactly three digits before the price is looked for, take a decimal comma before `g` as well as before `k`, allow one space before the silver, and add `gs` to NOT_MONEY. | `modules/Clean.lua`, `modules/Board.lua`, `tests/test_clean.lua` | Digits that belong to two numbers, "x5 200g", must not be joined: only groups of exactly three |
| C-006 | G-006 | Write `held` as on, and the lost tags with it, as `Rules.Copy` and `Save` do. On reading, keep a shipped tag that is not in use as a lost one. | `modules/Share.lua`, `tests/test_share.lua` | The form of the string must stay readable by version 1 |
| C-007 | G-007 | Save all steps in one go with one new index at the end. Lower the limits per kind (for example 200 tags) and count all patterns against one budget. | `modules/Share.lua`, `modules/Rules.lua`, `tests/test_share.lua`, `tests/perf.lua` | The order in which tags, lists and rules are made must stay |
| C-008 | G-008 | Drop the drafts of the rules an import changes, and say on the import page which they were before the button is pressed. | `modules/RuleDraft.lua`, `modules/Share.lua`, `tests/test_share.lua` | The player loses the draft, so it has to be said first |
| C-009 | G-009 | Leave shipped rules out of the search by name. | `modules/Share.lua`, `tests/test_share.lua` | None known |
| C-010 | G-010 | Add `wtt` to both rules. | `defaults/Rules_Shared.lua`, `defaults/Rules_Forever.lua`, `tests/test_defaults.lua` | None known |
| C-011 | G-011 | For a term that begins or ends with a digit, also ask that no dot with a digit stands beside it, or refuse the conversion and say why. | `modules/RuleRegex.lua`, `tests/test_rules.lua` | The engine must know the form that is used |
| C-012 | G-012 | Empty the box when the open draft changes. | `core/UIEdit.lua`, `modules/RuleEditor.lua`, `tests/test_rules_tab.lua` | None known |
| C-013 | G-013 | Treat a removed rule as nothing open in `Tab.TryMessage`. | `modules/RulesTab.lua`, `tests/test_rules_tab.lua` | None known |
| C-014 | G-014 | Count only tags that are there, in both places. | `modules/Tester.lua`, `modules/Rules.lua`, `tests/test_tester.lua` | Rules with a new, unsaved tag must still count as on |
| C-015 | G-015 | Compare the cleaned names in both places. | `modules/RuleEditor.lua`, `modules/RuleMenu.lua`, `tests/test_rules_tab.lua` | None known |
| C-016 | G-016 | When the batch is done, leave the lines in chat whose row is not there any more. | `modules/AddonLines.lua`, `tests/test_addon_lines.lua` | Lines that stay are seen in chat and not on the board, which is right here |
| C-017 | G-017 | On a mute, dismiss the message that is up when it is from that player. | `modules/NotifyToast.lua`, `tests/test_notify.lua` | None known |
| C-018 | G-018 | End the move and save the place in `OnHide`, as `modules/Float.lua` does. | `modules/Window.lua`, `tests/test_window.lua` | None known |
| C-019 | G-019 | Read the second word as `pause` does. | `settings/Slash.lua`, `tests/test_slash.lua` | None known |
| C-020 | G-020 | Give the button a tooltip that follows the draft. | `modules/RuleEditor.lua`, `locales/enUS.lua` | None known |
| C-021 | G-021 | Clear the note when the mutes change from outside and when the tab is left. | `modules/MutedTab.lua`, `tests/test_board.lua` | None known |
| C-022 | G-022 | Measure again after a change of looks. | `core/UIEdit.lua`, `tests/test_rules_tab.lua` | None known |
| C-023 | G-023 | Cap the chip at the width there is and let the text end in dots. | `core/UI.lua`, `tests/test_board.lua` | None known |
| C-024 | G-024 | Say "The alert of the Enchanting tag". | `modules/SimScenario.lua`, `locales/enUS.lua` | None known |

C-001, tried in a scratch run by taking the five phrases out of the list: 6 of 6 lines of talk stay in chat on both clients. "sample ore for sale 5g" and "looking to buy sample ore" then match nothing,
so the second half is needed:

```lua
{ id = "trade words", words = { "wts", "wtb", "wtt" } },
{ id = "trade phrases", words = { "for sale", "want to sell", "want to buy", "looking to sell", "looking to buy" } },
-- in goods_spoken and in each rule in plain words that has -{talk} already:
--   selling / buying   ->   selling / buying / {trade phrases}
```

A new list needs its place in the tests that name the shipped lists. That second half was not tried.

C-002:

```lua
local item, d = savedItem()
local of = kind          -- the tab may show another kind by the time Yes is pressed
...
NS.Rules.Remove(of, item.id)
```

New tests move the test count, the README badge and `docs/test-cases.md` in the same commit.

**Standards conformance.** Checked against the rules this repo cites, not against the whole Standard (v2.153.1 is the last release; v2.154.0 is not out). C-001 and C-010 keep one list per client (clients-§5).
C-004 and C-016 keep `modules/Store.lua` the one writer of the rows, and C-006 and C-007 keep `modules/Rules.lua` the one writer of the rules (architecture-§5). C-018 follows the pattern of `modules/Float.lua`.
No change touches `libs/` or `tests/_kit/`.
