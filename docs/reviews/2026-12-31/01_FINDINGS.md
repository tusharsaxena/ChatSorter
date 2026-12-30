# Findings: Ka0s Chat Sorter, 2026-12-31

**Verdict: blocking issues for Retail (F-001); minor issues on WoW Forever.** No taint, no secret leak, no whisper read and no data loss was found.

**Scope:** `all`, the whole addon at 31c9dfa (`build/2026-12-30-chat-sorter`), profile `wow`, kind `addon`. Modules, core and the shipped rules were
read, most of them in full. `modules/RuleEditor.lua`, `modules/ShareView.lua`, `modules/SimScenario.lua`, `core/UIEdit.lua`, `core/Tip.lua`, the Launcher, Toast,
Widgets and Perf setup files, `settings/General.lua`, `settings/Profiles.lua` and `settings/OptionsSetup.lua` were not read line by line.

## Measurement run

| Suite | Result | Command |
|---|---|---|
| Tests, Retail | pass: 663 passed, 0 failed, 1 skipped | `ka0s-bounded lua tests/run.lua` |
| Tests, WoW Forever | pass: 663 passed, 0 failed, 1 skipped | `KA0S_KIT_CLIENT=forever ka0s-bounded lua tests/run.lua` |
| Lint | pass: 0 warnings, 0 errors, 133 files | `ka0s-bounded luacheck .` |
| Offline perf | pass: 27 budget checks, 0 over | `ka0s-bounded lua tests/perf.lua` |
| Complexity | pass: 3610 functions, highest CCN 15 | `ka0s-bounded bash tests/_kit/run-automated-tests.sh --suite complexity --no-bundle` |
| Test inventory | same as `docs/test-cases.md`; the README badge (663) agrees | `ka0s-bounded lua tests/run.lua --list` |
| Vendored library and kit | every vendored file equals LibKa0s v1.149.0 (line ends aside) | `diff -rq --strip-trailing-cr` against `git archive v1.149.0` |

Skipped: anything in a game client; a comparison with the other Ka0s addons; a full read of the Standard (only the rules this repo cites were used).
"Reproduced" means a throwaway script booted the whole addon in the headless harness and showed it. The scripts are outside the repo.

## High

### F-001 Retail's placeholder rules hide plain talk `[correctness]` (reproduced)
- `defaults/Rules_Retail.lua:28`: `when = '{selling} / {buying} -{boost} -{runs} -"saved heroic"'`; also `:30` (`"work order"`), `:31` (`{keystone} + {looking} / {trade words}`), `:33` (`{raid} + {looking} / {selling}`).
- **Problem.** These four rules lack the `-{talk}` exclusion that the rules from a real log have, and their tags start on Hide.
- **Impact.** Said by a stranger in /say on Retail with shipped settings, all of these left chat: "are you buying that", "why is he selling that", "thanks for buying lunch",
  "looking for the raid entrance", "looking for a key to that door", "is there a crafting order for this", "my work order is stuck". Forever hid only the first of them.
- **The suite looks away.** 7 of the 46 lines of its own TALK list hit Goods on Retail, and `tests/test_defaults.lua:280` takes that out first: `tags.goods = nil`.
- **Reachability:** every Retail player on the default settings, in say, yell, General, Trade and player channels, from the first login. The lines are still on the board.

## Medium

### F-002 On Retail, calls for Mythic+ and raid groups never show in chat `[design]` (reproduced)
- `defaults/Rules_Retail.lua:12`: `id = "mythic"` ... `chat = "hide"`; `:13`: `id = "raids"` ... `chat = "hide"`. The shared `groups` tag, `defaults/Rules_Shared.lua:20`, is `chat = "once"`.
- **Problem.** "LFM heroic dungeon, tank" shows once; "LFM +10 key, need a tank" and "LFM normal raid, two healers" are hidden the first time too.
- **Impact.** The calls a Retail player most likely wants are the ones chat never shows, while on Forever every group call shows once.
- **Reachability:** every Retail player on the default settings.

### F-003 A changed group call is taken for a repeat and hidden `[correctness]` (reproduced, both clients, shipped rules)
- `modules/Store.lua:11`: `Store.SAME = 0.8`, used in `likeness`.
- **Problem.** "LF1M tank for strat live run then go" and, two minutes later, "LF1M healer for strat live run then go" differ in one word and become one row. With *Show once* the second is not shown.
- **Impact.** The role that is wanted changes, chat stays silent until the row has been quiet for 30 minutes, and the board shows only the newer text. `Store.lua:13` names this risk for short ads
  ("two short ones may differ in the one word that counts"), and data-flow.md accepts it for cities and prices, not for roles.
- **Reachability:** any player on either client, whenever somebody fills one place and asks for another in seven or more words.

### F-004 The ticker cuts players' names shorter and shorter `[correctness]` (reproduced with a font string that behaves as documented; not seen in a client)
- `modules/FloatTicker.lua:75`: `f.name:SetWidth(c.name and math.min(NAME_W, math.ceil(f.name:GetStringWidth() or 0) + 1) or 1)`
- **Problem.** The width is measured while the last ad's width still holds. `GetStringWidth` includes truncation (warcraft.wiki.gg), so the column can grow by one unit at most.
- **Impact.** After a short name, a long one is cut: with modelled text, a 60-wide name after a 24-wide one got 26. With names switched off and on again it starts from 1.
  `core/UIEdit.lua:189` already uses `GetUnboundedStringWidth` for this.
- **Reachability:** everyone on both clients: the ticker and its names are on by default.

### F-005 Saved ads of other realms and factions outlive "Keep ads for" `[savedvariables]` (reproduced)
- `modules/Store.lua:239`: `for _, row in pairs(rows) do` walks the current realm and faction only.
- **Problem.** With one day set, rows 11 days old on another realm were still in the saved store after the prune. `ApplyKeep` clears other boards only for *This session only*.
- **Impact.** Each realm and faction keeps up to 2,000 rows, with other players' names and messages, until such a character logs in; for a deleted character that is never.
- **Reachability:** any player with characters on more than one realm or faction. Bounded, and no error.

## Low

### F-006 "This session only" still saves what learning counted `[savedvariables]` (reproduced)
- `settings/PageRows.lua:104`: `with This session only nothing is saved when you log out`; `modules/Learn.lua:352`: `if keep == 0 then return end`.
- With it set, five phrases stood in `global.learned.phrases` after some ads. They are words of messages, without senders. docs/schema.md says phrases are saved, so the tooltip is what is wrong.
- **Reachability:** players who pick that setting with learning on, which is the default.

### F-007 A real ad during test mode can go uncounted `[correctness]` (reproduced)
- `modules/Fresh.lua:157`: `if isNew and not NS.Board.OnScreen() then`
- With test mode's board on the screen, a real ad was filed and hidden, and the new count stayed 0 after the window was closed and test mode ended. The player saw made-up ads only. The line for the
  other case, `:162`, already knows this state.
- **Reachability:** a player who closes the window before ending test mode.

### F-008 New ads that were dropped at the row limit still count `[correctness]` (reproduced)
- `modules/Store.lua:156`: `while count >= Store.MAX_ROWS do dropOldest() end` tells nobody.
- With the limit set to 5, twelve ads left 5 rows and "12 new" on the ring, the ticker and the tag. The next recount puts it right.
- **Reachability:** a very busy realm, or a long keep time, that reaches 2,000 rows.

### F-009 A redraw moves a floating button that is being dragged `[correctness]` (calls reproduced; the effect in a client not seen)
- `modules/Float.lua:393` (`local function show(key)`) calls `place`, which clears and sets the points. A zone change and the start of combat each did so while `moving` was set. Hidden in the middle of a drag,
  the button keeps `moving`.
- **Reachability:** a player who drags one just as combat or a zone change begins. It may jump back.

### F-010 A game channel can be added by name, and its switch does nothing `[ux]` (reproduced)
- `settings/PageRows.lua:218`: `function PR.AddChannel(text)` took "trade" and "General" and stored them as player channels. The client's own channels are never looked up there.
- **Reachability:** a player who types "Trade" in Add a channel by name, to leave Trade out. Trade goes on being read.

### F-011 Nothing tests the side chip's colors or width `[tests]` (shown by mutation)
- `core/UI.lua:247`: `chip:SetWidth(math.ceil(chip.text:GetStringWidth()) + 2 * CHIP_PAD)`. In a scratch copy, removing this line, and giving Offer the colors of Wanted, each left the suite as it was.
  Text and visibility are tested (`tests/test_board.lua:141`).
- The chip has no limit either, and its column is 60 wide (`modules/BoardView.lua:18`), so a wide font of the player's choice could reach the message. Not seen.
- **Reachability:** the suite; the overlap only with a wide font.

### F-012 The docs disagree on whether removing lines was measured `[docs]`
- `core/Constants.lua:56`: `On since /cs probe was run on both` clients (2026-12-30). `docs/ARCHITECTURE.md:169`: `What the clients do with a removed line, a call stack and another addon's chat window is not measured yet`.
  The Result lines in docs/retail-probes.md are blank.
- **Reachability:** docs only.

## Looked at and found sound

- **Offer and Wanted chips.** Reused rows clear the chip, the detail pane shows "not clear" without one, and a skin or font switch measures it again after the font is set (the library repaints first, then calls the addon).
- **Taint of taking addon lines out.** On Retail's current UI source, `ScrollingMessageFrameSecureMixin:RemoveMessagesByPredicate` runs as if untainted when an addon calls it, and only the addon's own predicate is tainted. Forever's source was not checked.
- **Hard rules.** No whisper or Battle.net event is registered, the text behind a whisper line is never asked for, `AddMessage` is only post-hooked, and secrets are tested before any comparison.
- **Chat menu, player channels, mutes.** No defect found by reading; F-010 is the one exception.
