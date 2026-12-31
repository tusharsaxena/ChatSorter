# Architecture — Ka0s Chat Sorter

The engineer brief and the hub of the doc set (documentation-§3). Topic detail lives in the pages the
Documentation map lists; this file keeps a summary and one link per topic.

## Overview

Ka0s Chat Sorter is built to take the spam out of your chat and put it in a window of its own, sorted by what
it is: summons, water, gold selling, guild recruiting. What is hidden and what stays is decided by rules and
tags the player can change.

Version 0.1.0 is being built one piece at a time. So far public chat is read, judged and filed, ads are hidden, and the window lists
them on its Board tab, one tag at a time or all of them, offers apart from wanted. A message mostly in Cyrillic, Chinese, Korean or Japanese letters is tagged and blocked without a
rule. What other addons print has rules of its own, and its errors stay in chat. The Rules tab changes the rules and the word lists, tries them on a message, and
gives them away or takes them over as a string. The Tags tab says what chat does with each tag's ads and with each other addon, and the
Muted tab holds the players who are muted. A right-click on a name in chat has *Filter*, which starts a rule from the message, and *Mute*. Up to four dots on the minimap button say what is new, and a floating bar and a broker
say which ads are, with one list to click. An in-game check, `/cs probe`, showed how each client treats
chat before the code that depends on it was switched on, and can be run again.

It is an Ace3 addon (AceAddon, AceDB, AceConsole, AceEvent, AceTimer) on LibKa0s v1.151.1, vendored
into `libs/LibKa0s/`, each major reached through a `core/*Setup.lua` descriptor with a degradation stub
(library-stack-§7). One codebase and one TOC serve both clients (`## Interface: 120107, 16001`); every
client difference goes through the compat family (clients-§3, [compat-layer.md](compat-layer.md)).

The infrastructure files started as Ka0s Rating Master's, the window and the simulator as Ka0s Better Who's.

## Module Map

`core/` holds the setup files, the addon object, the store and the compat family; `modules/` the text
cleaner, the script reader behind the language filter, the regex engine, the rules, the side of an ad, the board's rows, the judge, learning mode, the listener, the addon lines, the window with its tabs, the board, the rule editor, the suggestions, the tags and the mute list, the entries in the chat menu, the tester, import and export, the notifications with their dots, list and toast, the floating ring, ticker and tag stack and the broker over one count of what is new, the first-run message, test mode's ads, the simulator's scenarios and host, the in-game probe and the diagnostics sections; `settings/` the schema, the slash dispatcher and the pages;
`defaults/` the one defaults tree and the shipped tags, lists and rules; `locales/` the enUS strings. Load order and every file's job:
[module-map.md](module-map.md). Every strata and frame level is in `NS.Constants.LAYERS`
(`core/Constants.lua`), whose header comment is the stack.

## Settings Schema

`ChatSorterDB` (AceDB) holds the profile (enabled, the window's look and place, the fade, the skin, which chat is watched, who is never hidden, each tag's and addon's chat setting, which tags and rules alert, the notifications' switches and colors, how the floating buttons look, when they show and where they stand, and what the broker shows), the board's rows per realm and
faction, and a global part (`schemaVersion`, the minimap table, the probe's records, the player's changes to the rules, the mute
list, how long ads are kept, whether the first-run message was answered, and learning mode's limits, counts and suggestions). Every write goes through
`NS.SetByPath`, except the state below. Every key, writer and
migration: [schema.md](schema.md).

State that one module writes (architecture-§5). A settings row over one of these calls the same function:

| Path | Owner | Written by |
|---|---|---|
| `window.point` | `modules/Window.lua` | `savePoint` (a title-bar drag, a resize, also one the window is hidden in the middle of), `W.ResetPosition` |
| `window.size` | `modules/Window.lua` | `saveSize` (a resize) |
| `window.minimized` | `modules/Window.lua` | the fold (the title bar's minimize mark) |
| `float.ring.point`, `float.ticker.point`, `float.stack.point` | `modules/Float.lua` | `save` (a drag), `Float.ResetPosition` (the Reset position button on each one's tab, `/cs float reset`) |
| `global.probe` | `modules/Probe.lua` | `/cs probe` and its steps; no reset touches it |
| `global.content` | `modules/Rules.lua` | `Rules.Save`, `Rules.Move`, `Rules.Remove`, `Rules.Reset`, and `Rules.Together` for an import; no profile reset touches it |
| `profile.paused` | `modules/Listen.lua` | `Listen.SetPaused` (the Pause hiding row, `/cs pause`, the first-run message) |
| `profile.watch["#name"]` | `modules/Listen.lua` | `Listen.SetChannels` (the `watch.channels` row) |
| `global.welcomed` | `modules/FirstRun.lua` | an answer to the first-run message; no reset touches it |
| `profile.tags` | `modules/Judge.lua` | `Judge.SetTagChat`, `Judge.SetTagAlert`, `Judge.ForgetTag` |
| `profile.rules` | `modules/Judge.lua` | `Judge.SetRuleAlert`, `Judge.ForgetRule` |
| `profile.addons` | `modules/AddonLines.lua` | `AddonLines.SetChat` |
| `factionrealm.rows`, `factionrealm.lastRow` | `modules/Store.lua` | `Store.File`, `Store.SetTags`, `Store.DropTag`, `Store.SetShown`, `Store.Prune`, `Store.PruneOthers`, `Store.ApplyKeep`; no profile reset touches them |
| `global.learned`, `global.learn.on` | `modules/Learn.lua` | counting and the search; `Learn.Accept`, `Learn.Dismiss`, `Learn.Allow`, `Learn.SetOn`, `Learn.Clear`, `Learn.ApplyKeep`; no profile reset touches them |
| `global.mutes` | `modules/Store.lua` | `Store.Mute`, `Store.Unmute`, `Store.CountMuted`; no profile reset touches it |
| `global.minimap.minimapPos` | LibDBIcon-1.0 | a drag of the minimap button |

## Message Bus

Six messages. `NS.MSG` is strict, so a misspelled constant raises.

- `NS.MSG.TEST_MODE_CHANGED` = `Ka0s_ChatSorter_TestModeChanged`, sent with the new state whenever test mode turns
  on or off. The window subscribes, to show or hide its test strip.
- `NS.MSG.RULE_STOPPED` = `Ka0s_ChatSorter_RuleStopped`, sent with a rule's id when the step limit switches the rule
  off. The Rules tab subscribes and draws later, and the notifications raise a warning.
- `NS.MSG.ROWS_CHANGED` = `Ka0s_ChatSorter_RowsChanged`, sent by `modules/Store.lua` with a row's id, or nil for more than one, when
  what the board shows changed. After a message a second value says whether its row is new (`true`) or was there (`false`). It may come many times a second and from inside chat code, so a subscriber draws later. The
  board subscribes ([data-flow.md](data-flow.md#the-board)), and the notifications, which look at nil only, to drop the ads of a muted player and to take the message on the screen down. `modules/Fresh.lua` counts what is new by it
  ([data-flow.md](data-flow.md#the-floating-buttons)).
- `NS.MSG.TAGS_CHANGED` = `Ka0s_ChatSorter_TagsChanged`, sent with a tag's id by `modules/Rules.lua` when the tag was made, saved, removed or put back, and by
  `modules/Judge.lua` when it got another chat setting. An import sends one without an id for all its tags, and one for each chat setting, so a subscriber draws later. `modules/Fresh.lua` subscribes, to count and draw anew.
- `NS.MSG.SUGGESTIONS_CHANGED` = `Ka0s_ChatSorter_SuggestionsChanged`, sent by `modules/Learn.lua` with a new suggestion's id, or nil for any other
  change to the open ones. The Rules tab subscribes and draws later. The notifications raise one for an id, and for nil drop those that are answered.
- `NS.MSG.ADDON_LINES` = `Ka0s_ChatSorter_AddonLines`, sent by `modules/AddonLines.lua` once for each batch of lines other addons printed, with
  `{ taken, rows, lines, errors }`: how many went out of chat, the ids of the rows they were filed under, for each row with lines that went
  out how many, and which rows look like an error. The notifications subscribe.

## Slash Commands

`/cs` and `/chatsorter`, over one LibKa0s-Slash-1.0 dispatcher with twenty-eight verbs. `/cs` is taken from any
addon that registered it first, by the owner's ruling (*Documented deviations*). Verbs, and how the claim
works: [slash-dispatch.md](slash-dispatch.md).

## Event Subscriptions

`PLAYER_REGEN_DISABLED`, through `NS.FEATURE_EVENTS`: combat ends test mode and a running simulation. The same list has `PLAYER_REGEN_ENABLED`,
`PLAYER_ENTERING_WORLD` and `ZONE_CHANGED_NEW_AREA`, which with it say whether toasts and the first-run message wait and when the floating buttons show; these also hear `UI_SCALE_CHANGED` and `DISPLAY_SIZE_CHANGED`, to stand on whole pixels, and show or draw in the frame after the event. `GLOBAL_MOUSE_DOWN` is heard only while the
notification list is open. The `CHAT_MSG_` events of the
chat that is watched, each with its filter, through `NS.Listen.Sync`: by default `CHAT_MSG_CHANNEL`, `CHAT_MSG_SAY` and `CHAT_MSG_YELL`
([data-flow.md](data-flow.md#listening)). The stand-down drops them all
and the stand-up registers them again (slash-commands-§7). `ADDON_ACTION_BLOCKED` and `ADDON_ACTION_FORBIDDEN`
are heard only while `/cs probe watch` runs. `UPDATE_CHAT_WINDOWS` and `UPDATE_FLOATING_CHAT_WINDOWS`, in the first list too, have the addon lines hook a chat window that came after the login. The client's `ChatFrame.OnEditBoxPreSendText` announcement tells when a slash command was
typed (`NS.Compat.OnTypedCommand`). The lifecycle and the latch: [data-flow.md](data-flow.md).

## Taint Notes

Nothing secure. The settings panel and Reset all settings refuse in
combat through the library (options-ui-§2). The window is not secure and opens and closes in combat.

One call runs Blizzard's code: `NS.Compat.ImportSlashCommands` (`core/CompatChat.lua`) calls
`ChatFrameUtil.ImportAllListsToHash` once, at login, so `/cs` can be claimed. The same call runs whenever a
command is typed. The client's secure commands (`/cast`, `/target` and the like) do not depend on it: Blizzard
files them itself while its chat code loads, before any addon runs, so none is waiting at login. What is
filed then are other addons' commands. SMOKE: SLASH-2 checks the clash and SLASH-3 that the secure commands
still work.

`modules/AddonLines.lua` post-hooks `AddMessage` on each chat window the player has open, at login or when it is opened (`NS.Compat.HookChatLines`), and
`FCF_DockFrame`, which the client calls to open one (`NS.Compat.OnChatWindowOpened`). The probe's steps add a hook of their own. A hook cannot be taken out, so each asks one question and
returns while the addon is off or no step runs. The hook touches only this addon's own data; lines are taken out on the next frame, while
`NS.Constants.HIDE_ADDON_LINES` is on. The window of a popped-out conversation is never hooked: the client copies the lines into
it, comparing values as it goes, and a hook there would make them secret and stop the copy
(EllesmereUI's chat documents the same). Those windows are numbered past the ten the player can open, and the client uses only them again for
the next conversation (`FCF_OpenTemporaryWindow`, both clients), so a hook on a window of the player's that was closed since does no harm. It stays until the next `/reload`. The watch also puts a filter that lets everything through on channel, say and yell for its ten
minutes. Removing a line runs the window's own `RemoveMessagesByPredicate`. Whether any of this taints chat is probe
P-TAINT ([retail-probes.md](retail-probes.md), [forever-probes.md](forever-probes.md)).

The listener puts a filter on each chat event it reads, through `ChatFrameUtil.AddMessageEventFilter`. The client runs an addon's filter
through `securecallfunction` and only with values it may read, so neither an error nor taint reaches its own handler. The filter
answers hide or not and never changes a line. SMOKE: LISTEN-4.

The board's clicks run the client's own calls from this addon's code, each through `NS.Compat`: `ChatFrameUtil.SendTell` opens the chat box
with a name in it, `C_PartyInfo.InviteUnit` invites, and `SetItemRef` does what a click on a link in chat does. None of them is
protected, and none runs without a click. SMOKE: BOARD-5 and BOARD-6.

The chat menu's entries go in through `Menu.ModifyMenu`, the client's way for addons: it runs an addon's function after the game's own entries are made, in a secure call. Nothing is
written on the menu's context or on a Blizzard frame. Whether Whisper, Invite, Report and Copy Character Name go on working is for the client to show. SMOKE: MENU-1.

The dots are this addon's own frames with LibDBIcon's button as their parent. The button is not secure, nothing on it is hooked, and none of
its fields or scripts is written. SMOKE: NOTIFY-1 and NOTIFY-2.

The floating ring, ticker and tag stack are plain buttons on `UIParent` with no secure template and no secure child. They are shown, hidden, sized, moved and dragged in
combat too, never through a protected frame, and nothing on them moves by itself then. The ticker joined to the ring is anchored to it, comes and goes with the ads, and is hidden, not see-through, when it is folded. Their right-click hands their own frame to the launcher library's menu.
The list on the ring (`modules/FreshList.lua`) is a plain frame on `UIParent` too, and shows only while the mouse is there. SMOKE: FLOAT-9.

The broker (`modules/Broker.lua`) draws nothing itself: in combat it writes its title, and opens that list when the mouse is on it. The list is anchored to the frame the bar hands over, and that frame's
`OnHide` is hooked, once, to close it. No field of it is written. SMOKE: BROKER-3.

Whispers are never read, in this version or any later one (`CLAUDE.md`).

## Known Limitations

- The toast cannot be moved, and its sound cannot be chosen.
- The first-run message is once for the account, and what it sets is the profile's: a profile made later hides ads from the start.
- Whether an addon's line is an error is told from English words and Lua's own messages.
- What is new on the floating buttons and the broker is counted for the session: after a `/reload` the count and the ring start empty, though the board is full.
- A simulation's window is on the board, so its ads are seen as they come: the floating ring and ticker show them, and their count stays at none.
- An addon that collects minimap buttons moves the dots with the button. Where it draws the button in another size or shape they may sit off its rim.
- A tag's icon cannot be chosen, and nothing draws it yet.
- A tag that is removed leaves the ads of this realm and faction. Saved ads elsewhere still name it, which shows nowhere; a shipped tag that is put
  back is on them again.
- A rule of words becomes a pattern only up to three rows, and a pattern never becomes words again.
- The tester goes by the saved word lists, not by one that is being edited.
- A battle pet's link has no tooltip on the board. A click on it opens the pet's own window, as in chat.
- The list of channels by name shows the player channels you are in when the page is drawn. One you join later comes the next time.
- An addon's line is heard only from the login on. What an addon prints before Chat Sorter has started is missed.
- An addon's line in a popped-out whisper's window or the combat log is not heard.
- EllesmereUI's chat may keep its copy of a line that was taken out until the next line of chat.
- When another addon's own function prints for everyone, as a shared debug window may, the line goes by that addon's name.
- The language filter tells scripts, not languages: Ukrainian counts with Russian, and Spanish or German is never tagged. It does not look at what other addons print.
- A bar that does not tell a broker of the mouse (`OnEnter`) shows no list on it.
- Learning mode's list of common words is English. Its suggestions show in the window's Rules tab only.
- The ids of the game's channels are from general knowledge, not measured. An unknown one falls back on the English name, so on a client in
  another language such a channel is not read. The probe's records will settle it.
- Whether an ad offers or wants is read from English words. An ad with no opening word
  goes by a few phrases, so many a list of enchants shows no side.
- Of the rules that ship for Retail alone, those for sold runs and `lfc` come from a small Retail chat log. The words of the others (groups, orders, plain goods) are common ones, not counted ones. The shared
  ones and those for WoW Forever come from a Forever log ([data-flow.md](data-flow.md#the-shipped-rules)). The gold site rule does not: that
  log had no such ad.
- The made-up ads of test mode and the simulator are English in every language, as the shipped rules are.
- While test mode or a simulation is on, the dots and the list show its notifications. Real ones are counted, and are there when it ends.
- What the clients do with a removed line and a call stack was tried with `/cs probe` on both clients on 2026-12-30: the test lines left the game's chat, each was traced
  to its addon, and no line of the game's was taken for one. A chat addon that draws its own copy may show a line until the next one comes. Not covered: whispers, guild chat and instances, which ADDON-1 to 8 of
  [smoke-tests.md](smoke-tests.md) ask about ([retail-probes.md](retail-probes.md), [forever-probes.md](forever-probes.md)).
- An addon loaded on demand after the login that registers `/cs` takes it for that session. `/chatsorter`
  still works.

## Documentation map

### Required (documentation-§3, Tier 1)

| Doc | Covers |
|---|---|
| `ARCHITECTURE.md` | This file: the hub, the registers and the deviations |
| `scope.md` | What Chat Sorter does, and what it deliberately leaves alone |
| `module-map.md` | Every non-vendored file, its responsibility, the load order and the per-client table |
| `schema.md` | The SavedVariables shape, every default, its writers and the migrations |
| `settings-panel.md` | The `Page \| Covers` table and the page, tab and row tree |
| `data-flow.md` | Lifecycle, events, the stand-down, test mode and the simulator |
| `common-tasks.md` | Recipes: a setting, a slash verb, a message, a locale string, a perf bucket |

### Conditional (documentation-§3, Tier 2)

| Doc | Status | Trigger |
|---|---|---|
| `debug.md` | Present | The diagnostics dump is a debug surface (debug-logging-§14) |
| `midnight-quirks.md` | Present | Clients includes Retail; holds the vendored Retail catalog |
| `forever-quirks.md` | Present | Clients includes Forever; holds the vendored Forever catalog |
| `slash-dispatch.md` | Present | Eight verbs or more in `NS.COMMANDS` (28 on 2026-12-30) |
| `profiles.md` | Present | The Profiles page ships in the options UI |
| `compat-layer.md` | Present | The compat family holds more than three function members (42 on 2026-12-31) |
| `perf-analysis/README.md` | Present | The performance harness is wired (`core/PerfSetup.lua`) |
| `forever-probes.md` | Present | The in-game check of what WoW Forever does with chat, and its steps |
| `message-bus.md` | Not applicable | Six messages, not more than ten |
| `known-limitations.md` | Not applicable | Known Limitations is under 60 lines |
| `taint.md` | Not applicable | Taint Notes is under 60 lines |

### Verification and record (documentation-§3)

| Doc | Covers |
|---|---|
| `testing.md` | How to run the harness under both profiles and lint; the green commit gate |
| `smoke-tests.md` | The in-game smoke-test suite, on Retail and WoW Forever |
| `test-cases.md` | The generated case inventory (authoritative pass count) |
| `performance.md` | The addon performance page: buckets, brackets, budgets, the capture workflow |
| `automated-tests/README.md` | What the automated-test record is and how to produce it |
| `automated-tests/RESULTS.md` | One row per run; generated by the runner, never hand-edited apart from the watch list's `Disposition` column (automated-tests-§4) |

### Addon-specific (documentation-§3, Tier 3)

| Doc | Covers |
|---|---|
| `retail-probes.md` | `forever-probes.md`'s twin: the same in-game check and its steps on Retail |
| `chatlog-rules.md` | How the shipped rules are improved from a chat log: the workflow, the scripts, what they never read, and the runs |

Frozen and generated material is out of the map and named once per directory (documentation-§3):
`docs/audits/`, `docs/reviews/`, `docs/automated-tests/<run>/`, `docs/perf-analysis/<run>/`,
`docs/revendor/<date>-v<tag>/`, `docs/seed-research/<date>-<flavor>/`, `docs/test-sim/<date>/`,
`docs/settings-rework/<date>/`, `docs/superpowers/` and `docs/investigations/`. The spec
and the plan of the first build are kept outside the repo, in the collection's planning workspace; those of later work are in `docs/superpowers/`.

## Documented deviations

| Rule | What differs | Why | Decided | Re-check trigger |
|---|---|---|---|---|
| clients-§2 (the roster, `standards/ADDONS.md` in WowAddonStandards, lists every addon of the collection) | Chat Sorter has no row | The owner's ruling: the addon is not added to the roster until they say so | 2026-12-30 | The owner asks for the row |
| slash-commands-§2 (a slash must not collide with an existing well-known addon's) | Chat Sorter takes `/cs` even when another addon registered it, as CombatStatus does (`NS.ClaimSlash`, `settings/Slash.lua`; `tests/test_slash.lua` `slash_claim_wins_over_earlier`). The other addon's own long command is untouched, and `/chatsorter` always reaches this one | The owner's ruling: `/cs` stays, and Chat Sorter should win it | 2026-12-30 | SLASH-2 fails in the game (then `/chatsorter` only), or the owner picks another command |
| launcher-§2 (the library alone handles clicks on the launcher) and launcher-§1 (a launcher shows no live text) | Up to four count dots on the minimap button's rim take a click and open the notification list, and the broker object, still of type `launcher`, carries the number of new notifications as its `text` (`modules/NotifyDots.lua`, `modules/Notify.lua`). The button's own left and right click are the library's and unchanged | The owner approved the dots, that they can be clicked and the broker's number with the spec (§8, D14); the same list opens from `/cs alerts` and the menu | 2026-12-30 | A second addon wants dots: they move to LibKa0s. Or LibKa0s-Launcher gets a badge of its own |
| launcher-§1 (exactly one LibDataBroker object, of type `launcher`) and anti-pattern #81 (two launchers, or a menu of the host's own) | A second object, `ChatSorterAds` of type `data source`, says what is new in a bar's title, with clicks and a menu of its own (`modules/Broker.lua`). It is not given to LibDBIcon and has no switch. The launcher is unchanged, and while the addon is off a click on the second does what one on the first does | A launcher has no text that updates, and the owner wants the floating buttons' views in Titan Panel and the like, with the list to click | 2026-12-31 (the owner) | The standard allows a data source beside the launcher |
| standalone-windows (a display is moved in the addon's unlocked state, with its handle and strip) | The floating ring, ticker and tag stack are dragged as they are, each with a lock of its own (`float.<which>.lock`), and General's Lock frame is about the window alone (`modules/Float.lua`) | The approved design has them picked up like the minimap button and a lock for each. A handle on a 56 pixel button would cover it | 2026-12-30 (builder's call; the owner has the design and has used the buttons) | A player drags one by mistake, or the owner wants one lock for everything |
| options-ui-§15 (General visibility among the Master controls) | The row is left out (`settings/General.lua`) | The window opens only when the player asks. The floating ring, ticker and tag stack, which show by themselves, each have an On switch and *Hide in combat* and *Hide in an instance* of their own, and one choice for all three would say the same thing twice | 2026-12-31 (builder's call) | A second display that shows by itself |
| savedvariables-§6 (history kept 90 days) | An ad stays one hour after it was last seen, and the player may choose up to seven days, or this session only (`global.keep`) | The owner's ruling of 2026-12-31: 1 hour by default, before that 1 day. An ad is out of date within hours | 2026-12-31 | Players ask to look further back |
| performance-§9 (offline times are printed, never judged) | Fourteen rows of `tests/perf.lua` that time one message fail the run when they are over ([performance.md](performance.md#what-one-message-costs)) | Judging runs for every line of a busy channel, and the time it may take is in the approved spec (§4). The file is outside the green gate, and each limit is taken times the kit's machine factor. The trigger came true for `learn_busy_longest` on 2026-12-31, which is now held to its bytes and calls, with its time printed | 2026-12-31 (builder's call) | A row is over on a machine that is only slow |

### Files over the 1500-line cap

Nothing is over the cap today.
