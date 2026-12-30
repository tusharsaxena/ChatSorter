# Findings: Ka0s Chat Sorter, 2026-12-31, second review

**Verdict: one blocking issue (G-001), and minor issues.** No taint, no secret leak, no whisper read and no crash at load was found.

**Scope:** `all`, the whole addon at 3faee2e (`feat/2026-12-31-review-audit`), profile `wow`, kind `addon`. Three reviewers looked first, at chat, at the rules' logic and at the window. Every
candidate of theirs was run again or read again here. The findings start at G-001 so that they do not mix with F-001 to F-012 of the first review.

## Measurement run

| Suite | Result | Command |
|---|---|---|
| Tests, Retail | pass: 672 passed, 0 failed, 1 skipped | `ka0s-bounded lua tests/run.lua` |
| Tests, WoW Forever | pass: 672 passed, 0 failed, 1 skipped | `KA0S_KIT_CLIENT=forever ka0s-bounded lua tests/run.lua` |
| Lint | pass: 0 warnings, 0 errors, 134 files | `ka0s-bounded luacheck .` |
| Offline perf, Retail | **fail**: `tagsTabOpen` over (bytes 544061/505700, api 168/150); 33 of 34 frame checks and 2 of 2 step checks pass | `ka0s-bounded lua tests/perf.lua` |
| Offline perf, Forever | **fail**: `tagsTabOpen` over (bytes 545292/505700, api 164/150) and `tagsTabDraw2000` (bytes 13608/13600) | `KA0S_KIT_CLIENT=forever ka0s-bounded lua tests/perf.lua` |
| Complexity | pass: 3677 functions, highest CCN 15 | `ka0s-bounded bash tests/_kit/run-automated-tests.sh --suite complexity --no-bundle` |
| Test inventory | 672, the same as `docs/test-cases.md` and the README badge | `ka0s-bounded lua tests/run.lua --list` |
| Vendored library | no vendored file differs from LibKa0s v1.151.0 (line ends aside); files left out are the client data and media the addon does not use | `diff -rq --strip-trailing-cr` against `git archive v1.151.0` |
| File size | highest 1221 lines (`modules/Learn.lua`), limit 1500 | `git ls-files '*.lua'` without `libs/` and `tests/_kit/`, then `wc -l` |

The perf failure is CS-B02 of today's audit (`docs/audits/2026-12-31-2/`) and is not counted again here. The recorded test run (`20261231-014746`) is 8 commits behind this commit.

Skipped: anything in a game client. Of the comparison with the other Ka0s addons only the slash commands were checked: no other one takes `/cs` or `/chatsorter` in
its `settings/Slash.lua` or `core/`. "Reproduced" means a throwaway script booted the whole addon in the headless harness and showed it. The scripts are outside the repo.

No finding would undo a decision of the owner (D1 to D28).

## High

### G-001 Talk with a trading phrase in it is hidden from chat `[correctness]` (reproduced on both clients)
- `defaults/Rules_Shared.lua:42`: `the opening words nobody uses in plain talk`; `defaults/Rules_Shared.lua:43`: `"for sale", "want to sell", "want to buy", "looking to sell", "looking to buy"`; `defaults/Rules_Retail.lua:32`: `'{trade words} -{boost} -{runs} -{raid runs} -"saved heroic"'`; `defaults/Rules_Forever.lua:58`: `"{trade words} -{summon} -sum -sums`; `defaults/Rules_Shared.lua:99`: `'{boost} + {trade words} -"carry bag" -"carry bags"'`.
- **Problem.** The list `trade words` holds five phrases that people do say in plain talk. The rules that use it (goods, and every *with WTS or WTB* rule) have no `-{talk}`, because an opening word was meant to be enough.
- **Impact.** Said by a stranger in /say, these leave chat: "do you want to buy a boost or run it ourselves", "is that portal for sale or free", "i want to buy a house someday", "my mage friend is looking to buy food", "why do people keep looking to buy boosts". Nine of nine lines tried were hidden on each client. It is the harm of F-001 again, by another way in. The suite does not see it: none of the lines of TALK in `tests/test_defaults.lua` has one of the five phrases.
- **Reachability:** every player on the default settings, both clients, in say, yell and the public channels. The lines are still on the board.
- **Fix:** Leave only `wts`, `wtb` and `wtt` in `trade words`. Put the five phrases where the plain words `selling / buying` are, in the rules that have `-{talk}`. Add the lines above to TALK.

## Medium

### G-002 Yes, pressed after a change to Word lists, acts on the wrong item `[correctness]` (reproduced for Remove and for the reset)
- `modules/RulesTab.lua:325`: `NS.Rules.Remove(kind, item.id)`; `modules/RulesTab.lua:344`: `NS.Rules.Reset(kind, item.id)`.
- **Problem.** The question stays open while the player goes on using the window. What Yes does reads the tab's `kind` at that time, not at the time of the question.
- **Impact.** Ask to remove the changed rule Enchanting, click *Word lists*, press Yes: the rule stays and the list with the same id is removed, or loses the player's changes.
- **Reachability:** a player who switches between rules and lists while the question is open, on an item whose id a list has too (`enchanting`, `enchants`).
- **Fix:** Keep `kind` in a local when the question is asked, in `Tab.Remove` and `Tab.Reset`.

### G-003 `/cs mute` mutes for the session only, once *This session* was picked `[correctness]` (reproduced; the audit has it as CS-B01)
- `settings/Slash.lua:58`: `elseif NS.MutedTab.Mute(name) then`; `modules/MutedTab.lua:91`: `Store.Mute(name, newLong == "session")`.
- **Problem.** The verb goes through the tab, which uses the choice last made there. Its help says for good.
- **Impact.** The player is told "is muted" and hears that person again after the next login.
- **Reachability:** anyone who has picked *This session* on the Muted tab since the login and then types the command.
- **Fix:** Pass how long to `Tab.Mute`: the tab its own choice, the verb always for good.

### G-004 An addon with `_`, `-` or `.` in its name is not found on the board `[correctness]` (reproduced on both clients)
- `modules/Store.lua:424`: `NS.Clean.Text(filter.search).text`; `modules/Store.lua:392`: `row.addon:lower():find(needle, 1, true)`; `modules/Board.lua:413`: `open(tag, name, nil)`.
- **Problem.** The search text is cleaned, which turns these signs into spaces. The addon's name it is held against is not.
- **Impact.** A click on the notification "Mock_Talker: 3 messages" opens an empty board. Typing the name in the search finds nothing either. `Mock-Talker`, `Mock.Talker`, `Mock's Bags` and `MockTalker_Core` are the same; `Mocktalker` and `!MockTalker` work.
- **Reachability:** every player with such an addon that prints, and names like Name-Core are common. Both clients, default settings for the search.
- **Fix:** Hold the search text against the addon's name cleaned the same way, or give `Board.ShowAddon` a filter by addon.

### G-005 Prices with a space or a comma in them are read wrong `[correctness]` (reproduced)
- `modules/Clean.lua:120`: `s:gmatch("()(%d+%.?%d*) ?([a-z]*)()")`; `modules/Clean.lua:113`: `io = true, rio = true, score = true`; `modules/Clean.lua:107`: `(s:gsub("(%d),(%d%d?k)", "%1.%2"))`.
- **Problem.** Only the last part of a number is taken: "20 000g" and "1 500 000g" and "2.500.000g" give "000g", "1,5g" gives "5g", "2g 50s" gives "2g". "20.000g" is read as twenty. A gear score, "3.5k gs", counts as a price.
- **Impact.** The Price column and the message about an ad show a wrong amount, and sorting by price puts the dearest ads at the bottom.
- **Reachability:** every player who sees ads written with spaces, dots or decimal commas, which is usual on European realms.
- **Fix:** Join groups of exactly three digits before the price is looked for, take a decimal comma before `g` as well as before `k`, allow one space before the silver, and add `gs` to NOT_MONEY.

### G-006 A rule whose tag was removed is exported as switched off and without a tag `[correctness]` (reproduced)
- `modules/Rules.lua:261`: `rule.enabled, rule.held = false, true`; `modules/Share.lua:162`: `for _, field in ipairs(FIELDS[kind]) do entry[field] = item[field] end`.
- **Problem.** At home such a rule only rests: it comes back with its tag. The export writes the resting state as if it were the player's, and leaves out the tags that are missing.
- **Impact.** Whoever imports it gets a rule that is off and has no tag, also after the tag is put back there. A player who moves their rules to another account this way loses the link for good.
- **Reachability:** a player who removed a tag that was a rule's only one, and then exports.
- **Fix:** Write `held` as on, and the lost tags with it, as `Rules.Copy` and `Save` do. On reading, keep a shipped tag that is not in use as a lost one.

### G-007 A string made to do harm can freeze the game on import `[performance]` (reproduced; times from the headless run)
- `modules/Share.lua:20`: `little enough that a hostile string cannot stop the game`; `modules/Share.lua:21`: `= 400000, 2000, 2000, 8`; `modules/Share.lua:593`: `for _, step in ipairs(plan.steps) do applyStep(step, made) end`; `modules/Rules.lua:72`: `for _, tag in ipairs(Rules.All("tags")) do last`.
- **Problem.** Every step saves, and every save builds the index again, so 2,000 new tags take the square of that. The limits also let through 500 patterns of the costliest kind.
- **Impact.** 2,000 tags in 92 kB: 17.9 s in one frame. 500 patterns in 389 kB: 2.8 s to read, 2.7 s and 227 MB at the next message. The client may stop the script in the middle, which leaves half of it taken over and saved. A plain import of 1,999 rules takes 0.04 s.
- **Reachability:** only someone who pastes such a string and presses *Take it over*. Strings come from strangers, so this is the one place where others choose what the addon reads.
- **Fix:** Save all steps in one go with one new index at the end. Lower the limits per kind (for example 200 tags) and count all patterns against one budget.

## Low

### G-008 An unsaved draft puts the old rule back over an import `[correctness]` (reproduced)
- `modules/RuleDraft.lua:50`: `if d and d.dirty then return d end`.
- **Problem.** A draft with changes stays as it was when the rule under it is changed elsewhere, and nothing says so.
- **Impact.** A rule reads *moss*, the draft adds *fern*, an import makes it *stone*. The editor still shows *moss / fern*, and Save writes that.
- **Reachability:** a player who leaves a rule unsaved and imports a string that changes the same rule.
- **Fix:** Drop the drafts of the rules an import changes, and say on the import page which they were before the button is pressed.

### G-009 The same string imported again makes copies of a rule named like a shipped one `[correctness]` (reproduced)
- `modules/Share.lua:406`: `if item and kind == "rules" and item.shipped then return nil end`.
- **Problem.** An own rule is looked up by name. When the first item of that name is a shipped rule, the search ends there and never reaches the own rule that came with the last import.
- **Impact.** The page says "New rule" each time, never "You have all of this already", and each import adds one more.
- **Reachability:** a player with an own rule named exactly like a shipped one who imports a string more than once.
- **Fix:** Leave shipped rules out of the search by name.

### G-010 On Forever, WTT for patterns, materials and runes matches nothing `[correctness]` (reproduced)
- `defaults/Rules_Shared.lua:95`: `"{craft goods} + {selling} / {buying}"`; `defaults/Rules_Forever.lua:60`: `"{service goods} + {selling} / {buying}"`.
- **Problem.** Forever's goods rule leaves these out, and the two rules meant for them know WTS and WTB but not WTT.
- **Impact.** "WTT formula enchant cloak" stays in chat and is not on the board.
- **Reachability:** every Forever player, for this one kind of ad.
- **Fix:** Add `wtt` to both rules.

### G-011 A rule turned into a pattern finds parts of a decimal number `[correctness]` (reproduced)
- `modules/RuleRegex.lua:75`: `return "\\b" .. out[1] .. "\\b"`.
- **Problem.** `\b` stands on both sides of the dot in 1.5k, while a word is all of it.
- **Impact.** The word `5k` does not match "wts 1.5k"; the pattern *Edit as regex* makes of it does. `wts + 10` matches "wts 2.10" in the same way.
- **Reachability:** a player who turns a rule with a number in it into a pattern.
- **Fix:** For a term that begins or ends with a digit, also ask that no dot with a digit stands beside it, or refuse the conversion and say why.

### G-012 A word typed for one rule is added to the next one `[ux]` (reproduced)
- `core/UIEdit.lua:224`: `strip.add = UI.Edit(strip, {`; `core/UIEdit.lua:247`: `self.shown = #words`.
- **Problem.** One box serves all rules, and it is not emptied when another rule opens.
- **Impact.** Type *cheap*, click the rule Boosts, press Enter: Boosts gets the word.
- **Reachability:** a player who changes rules without pressing Enter first. Nothing is saved until Save.
- **Fix:** Empty the box when the open draft changes.

### G-013 *Test* and `/cs try` show no answer while a removed rule is open `[ux]` (reproduced)
- `modules/RulesTab.lua:374`: `if not (Tab.Current() or Tab.Removed()) then`; `modules/RuleEditor.lua:358`: `t:SetShown(isRule)`.
- **Problem.** The page of a removed rule counts as something open, but the tester needs a draft and is hidden.
- **Impact.** The tab opens on "put it back" and the message is nowhere to be seen.
- **Reachability:** a player who removed a shipped rule and then tests a message, until another rule is opened.
- **Fix:** Treat a removed rule as nothing open in `Tab.TryMessage`.

### G-014 The tester says a rule catches a message although its only tag is gone `[correctness]` (reproduced)
- `modules/Tester.lua:17`: `(#rule.tags > 0 or rule.newTag ~= nil)`; `modules/Rules.lua:771`: `if #rule.tags == 0 and not rule.newTag then`.
- **Problem.** The draft keeps the id of a removed tag, and only the number of ids is looked at.
- **Impact.** "This rule catches it.", Save works without a word, and the saved rule is off.
- **Reachability:** a player who has a draft open and removes its tag on the Tags tab.
- **Fix:** Count only tags that are there, in both places.

### G-015 A list typed with capitals works but is not shown as used `[correctness]` (reproduced)
- `modules/RuleEditor.lua:154`: `NS.RuleText.ListName(term) == id`; `modules/RuleMenu.lua:23`: `if word == term then return i end`.
- **Problem.** The rule finds the list whatever the case; the menu's tick and the list's own page compare letter by letter.
- **Impact.** With `{Selling}` in a rule, the menu has no tick, a click on it seems to do nothing, and the list says "No rule uses this list yet."
- **Reachability:** a player who types a list's name with a capital.
- **Fix:** Compare the cleaned names in both places.

### G-016 A burst of over 500 lines from one addon loses the first ones `[correctness]` (reproduced)
- `modules/AddonLines.lua:24`: `AddonLines.MAX_WAITING = 1000`; `modules/Store.lua:18`: `Store.MAX_ADDON_ROWS = 500`; `modules/AddonLines.lua:186`: `guarded(Compat.RemoveNewestLines, frame, wants)`.
- **Problem.** Up to 1,000 lines are judged at once, but the board holds 500 of one addon. The lines are taken out of chat after the oldest rows have gone again.
- **Impact.** Of 900 different lines, all 900 leave chat and 500 are on the board. The others are in neither place.
- **Reachability:** a player whose addon prints more than 500 different lines at once, such as a long list.
- **Fix:** When the batch is done, leave the lines in chat whose row is not there any more.

### G-017 The message about an ad stays after its player is muted `[ux]` (reproduced)
- `modules/NotifyToast.lua:66`: `NS.Store.IsMuted(row.sender) then return false end`.
- **Problem.** The mute is looked at when the message is drawn, not after.
- **Impact.** The board and the count drop the ad at once, and the message with its Whisper button stays up.
- **Reachability:** a player with these messages on who mutes the sender while one shows.
- **Fix:** On a mute, dismiss the message that is up when it is from that player.

### G-018 A window closed while it is dragged goes on moving `[correctness]` (reproduced headless; what the client does then is unverified)
- `modules/Window.lua:413`: `f:SetScript("OnHide", function()`; `modules/Window.lua:265`: `f:StopMovingOrSizing()`; `modules/Float.lua:296`: `the client tells of no drop on a hidden frame`.
- **Problem.** F-009 fixed this for the floating buttons, and the window has the same gap: hiding never ends the move.
- **Impact.** Closed by Escape or the key binding while the mouse holds the title bar, the window's place is not saved, and it may follow the mouse when it opens again.
- **Reachability:** a player who closes the window in the middle of a drag.
- **Fix:** End the move and save the place in `OnHide`, as `modules/Float.lua` does.

### G-019 `/cs float stack off` turns the stack on `[ux]` (reproduced)
- `settings/Slash.lua:45`: `if NS.Float.NAMES[word] then return NS.Float.Switch(word) end`.
- **Problem.** Only the first word is read, and the button is switched over.
- **Impact.** The opposite of what was typed. `pause` and `learn` do take on and off.
- **Reachability:** a player who types it. The help does not promise `on` and `off` here.
- **Fix:** Read the second word as `pause` does.

### G-020 *Throw away* has the tooltip of *Undo* `[ux]` (reproduced)
- `modules/RuleEditor.lua:378`: `L["Back to how it was last saved."]`; `modules/RuleEditor.lua:388`: `d.new and L["Throw away"] or L["Undo"]`.
- **Problem.** The label changes for a new rule and the tooltip does not.
- **Impact.** "Back to how it was last saved" on a rule that never was.
- **Reachability:** every player who makes a rule and points at the button.
- **Fix:** Give the button a tooltip that follows the draft.

### G-021 A note on the Muted tab stays when it no longer fits `[ux]` (reproduced)
- `modules/MutedTab.lua:105`: `note = L["Pick how long, then press Mute."]`; `modules/MutedTab.lua:99`: `L["%s is not muted any more."]`.
- **Problem.** The note is taken back only by a next action on the tab.
- **Impact.** "is not muted any more" still stands there after that player was muted again from the board.
- **Reachability:** a player who mutes in two places in one session.
- **Fix:** Clear the note when the mutes change from outside and when the tab is left.

### G-022 Words in the rule editor keep their old width after a font change `[ux]` (reproduced headless)
- `core/UIEdit.lua:206`: `if chip.term ~= term then`.
- **Problem.** The width is measured only when the word changes.
- **Impact.** With a wider font from the skin, words are cut off until another rule is opened.
- **Reachability:** a player who changes the skin or font with the Rules tab open.
- **Fix:** Measure again after a change of looks.

### G-023 A long tag name runs out of its place `[ux]` (reproduced headless)
- `core/UI.lua:286`: `chip:SetWidth(math.ceil(chip.text:GetStringWidth()) + 2 * CHIP_PAD)`; `core/UI.lua:311`: `if x > 0 and x + w > width then`.
- **Problem.** The first tag is shown whole however wide it is. The side's chip has a limit, tags do not.
- **Impact.** A 28-letter tag takes 180 pixels where 172 are free, and more in the table's narrower column.
- **Reachability:** a player with a tag of their own with a long name.
- **Fix:** Cap the chip at the width there is and let the text end in dots.

### G-024 The simulator speaks of a bell that is not there `[ux]` (confirmed by reading)
- `modules/SimScenario.lua:122`: `The bell of the Enchanting tag is switched on for this.`.
- **Problem.** The Tags tab has a column *Alert* that says On or Off.
- **Impact.** A player looks for a bell.
- **Reachability:** every player who runs the simulation and points at that step.
- **Fix:** Say "The alert of the Enchanting tag".

## Refuted

None of the reviewers' candidates was refuted: all 21 stand, in 21 findings. Leads of my own that did not hold:

| Lead | Why it was dropped |
|---|---|
| Words with signs of their own (`a/b`, `c+d`, `-lf`, `=offer`, `5"3`, `{x`) change when a rule is saved | 13 such words went through writing and reading and came back the same |
| Pressing *Take it over* right after pasting a second string takes over the first | True for 0.3 s, but the page still lists the first one's changes then, so what is listed is what happens |
| `5` as a pattern finds "1.5g" | It does not; the unit is part of the word. Only the forms in G-011 do |
| An addon's late answer to a command is hidden when another command follows | Needs two commands within one frame; not something a player does |

## Looked at and found sound

- Test mode and the simulation keep their own board, rules, mutes and drafts; a stop puts the player's own back, also when a paste is still being read.
- The first-run message, the floating buttons and the notification list come down in combat, in instances and with the addon.
- Chat's filters judge a line once for all windows, and an error leaves the line in chat.
- The diagnostics report holds counts and ids, never a name or a line.
