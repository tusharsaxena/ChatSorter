# Architecture — Ka0s Chat Sorter

The engineer brief and the hub of the doc set (documentation-§3). Topic detail lives in the pages the
Documentation map lists; this file keeps a summary and one link per topic.

## Overview

Ka0s Chat Sorter is built to take the spam out of your chat and put it in a window of its own, sorted by what
it is: summons, water, gold selling, guild recruiting. What is hidden and what stays is decided by rules and
tags the player can change.

Version 0.1.0 is being built one piece at a time. This scaffold (CS-SCAF) is the shell the pieces land in: an
empty window, the settings, the slash commands, the launcher, the key binding, test mode, the simulator and
the diagnostics report. It hides nothing yet. An in-game check, `/cs probe`, measures how each client treats
chat before the code that depends on it is written.

It is an Ace3 addon (AceAddon, AceDB, AceConsole, AceEvent, AceTimer) on LibKa0s v1.149.0, vendored
into `libs/LibKa0s/`, each major reached through a `core/*Setup.lua` descriptor with a degradation stub
(library-stack-§7). One codebase and one TOC serve both clients (`## Interface: 120107, 16001`); every
client difference goes through the compat family (clients-§3, [compat-layer.md](compat-layer.md)).

The infrastructure files started as Ka0s Rating Master's, the window and the simulator as Ka0s Better Who's.

## Module Map

`core/` holds the setup files, the addon object, the store and the compat family; `modules/` the text
cleaner, the regex engine, the rules, the board's rows, the judge, the window, the simulator's host, the in-game probe and the diagnostics sections; `settings/` the schema, the slash dispatcher and the pages;
`defaults/` the one defaults tree and the shipped tags, lists and rules; `locales/` the enUS strings. Load order and every file's job:
[module-map.md](module-map.md). Every strata and frame level is in `NS.Constants.LAYERS`
(`core/Constants.lua`), whose header comment is the stack.

## Settings Schema

`ChatSorterDB` (AceDB) holds the profile (enabled, the window's look and place, the fade, the skin and each tag's chat setting), the board's rows per realm and
faction, and a global part (`schemaVersion`, the minimap table, the probe's records, the player's changes to the rules, the mute
list and how long ads are kept). Every write goes through
`NS.SetByPath`, except the state below. Every key, writer and
migration: [schema.md](schema.md).

State no control sets, with its one owner (architecture-§5):

| Path | Owner | Written by |
|---|---|---|
| `window.point` | `modules/Window.lua` | `savePoint` (a title-bar drag, a resize), `W.ResetPosition` |
| `window.size` | `modules/Window.lua` | `saveSize` (a resize) |
| `window.minimized` | `modules/Window.lua` | the fold (the title bar's minimize mark) |
| `global.probe` | `modules/Probe.lua` | `/cs probe` and its steps; no reset touches it |
| `global.content` | `modules/Rules.lua` | `Rules.Save`, `Rules.Remove`, `Rules.Reset`; no profile reset touches it |
| `profile.tags` | `modules/Judge.lua` | `Judge.SetTagChat` |
| `factionrealm.rows`, `factionrealm.lastRow` | `modules/Store.lua` | `Store.File`, `Store.SetTags`, `Store.SetShown`, `Store.Prune`; no profile reset touches them |
| `global.mutes` | `modules/Store.lua` | `Store.Mute`, `Store.Unmute`, `Store.CountMuted`; no profile reset touches it |
| `global.minimap.minimapPos` | LibDBIcon-1.0 | a drag of the minimap button |

## Message Bus

Two messages. `NS.MSG` is strict, so a misspelled constant raises.

- `NS.MSG.TEST_MODE_CHANGED` = `Ka0s_ChatSorter_TestModeChanged`, sent with the new state whenever test mode turns
  on or off. The window subscribes, to show or hide its test strip.
- `NS.MSG.RULE_STOPPED` = `Ka0s_ChatSorter_RuleStopped`, sent with a rule's id when the step limit switches the rule
  off. Nothing subscribes yet; the notifications will (CS-NOTIFY).

## Slash Commands

`/cs` and `/chatsorter`, over one LibKa0s-Slash-1.0 dispatcher with twenty-two verbs. `/cs` is taken from any
addon that registered it first, by the owner's ruling (*Documented deviations*). Verbs, and how the claim
works: [slash-dispatch.md](slash-dispatch.md).

## Event Subscriptions

`PLAYER_REGEN_DISABLED` alone, through `NS.FEATURE_EVENTS`: combat ends test mode and a
running simulation. The stand-down drops it
and the stand-up re-registers it (slash-commands-§7). `ADDON_ACTION_BLOCKED` and `ADDON_ACTION_FORBIDDEN`
are heard only while `/cs probe watch` runs. The lifecycle and the latch: [data-flow.md](data-flow.md).

## Taint Notes

Nothing secure. The settings panel and Reset all settings refuse in
combat through the library (options-ui-§2). The window is not secure and opens and closes in combat.

One call runs Blizzard's code: `NS.Compat.ImportSlashCommands` (`core/CompatChat.lua`) calls
`ChatFrameUtil.ImportAllListsToHash` once, at login, so `/cs` can be claimed. The same call runs whenever a
command is typed. The client's secure commands (`/cast`, `/target` and the like) do not depend on it: Blizzard
files them itself while its chat code loads, before any addon runs, so none is waiting at login. What is
filed then are other addons' commands. SMOKE: SLASH-2 checks the clash and SLASH-3 that the secure commands
still work.

`/cs probe lines` and `/cs probe watch` post-hook `AddMessage` on the chat windows that are open
(`NS.Compat.HookChatLines`). Nothing is hooked at login. A hook cannot be taken out, so each asks one question and
returns while no step runs. A window that is not open is never hooked: the client copies a conversation into
one when it is popped out, comparing values as it goes, and a hook there would make them secret and stop the copy
(EllesmereUI's chat documents the same). A window hooked while open and later closed keeps its hook until the next
`/reload`. The watch also puts a filter that lets everything through on channel, say and yell for its ten
minutes. Removing a line runs the window's own `RemoveMessagesByPredicate`. Whether any of this taints chat is probe
P-TAINT ([retail-probes.md](retail-probes.md), [forever-probes.md](forever-probes.md)).

No chat event is registered. Whispers are never read, in this version or any later one (`CLAUDE.md`).

## Known Limitations

- Nothing is sorted, hidden or listed yet. The window says so. The judge and the board's rows are there, but no chat reaches them.
- The shipped rules are placeholders with made-up words, until the real ones come from chat logs (CS-LOGS).
- Chat, Notifications and Window are settings pages with a sentence and no settings.
- Test mode opens the empty window under its strip, and the simulator has one scenario, which does the same.
- What the clients do with a removed line, a call stack and another addon's chat window is not measured yet
  ([retail-probes.md](retail-probes.md), [forever-probes.md](forever-probes.md)).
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
| `slash-dispatch.md` | Present | Eight verbs or more in `NS.COMMANDS` (22 on 2026-12-30) |
| `profiles.md` | Present | The Profiles page ships in the options UI |
| `compat-layer.md` | Present | The compat family holds more than three function members (21 on 2026-12-30) |
| `perf-analysis/README.md` | Present | The performance harness is wired (`core/PerfSetup.lua`) |
| `forever-probes.md` | Present | What WoW Forever does with chat is not measured yet |
| `message-bus.md` | Not applicable | Two messages, not more than ten |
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

Frozen and generated material is out of the map and named once per directory (documentation-§3):
`docs/audits/`, `docs/reviews/`, `docs/automated-tests/<run>/`, `docs/perf-analysis/<run>/`,
`docs/revendor/<date>-v<tag>/`, `docs/seed-research/<date>-<flavor>/`, `docs/test-sim/<date>/`,
`docs/settings-rework/<date>/`, `docs/superpowers/` and `docs/investigations/`. None exists yet. The spec
and the plan this addon is built from are kept outside the repo, in the collection's planning workspace.

## Documented deviations

| Rule | What differs | Why | Decided | Re-check trigger |
|---|---|---|---|---|
| The roster (`standards/ADDONS.md` in WowAddonStandards lists every addon of the collection) | Chat Sorter has no row | The owner's ruling: the addon is not added to the roster until they say so | 2026-12-30 | The owner asks for the row |
| slash-commands-§2 (a slash must not collide with an existing well-known addon's) | Chat Sorter takes `/cs` even when another addon registered it, as CombatStatus does (`NS.ClaimSlash`, `settings/Slash.lua`; `tests/test_slash.lua` `slash_claim_wins_over_earlier`). The other addon's own long command is untouched, and `/chatsorter` always reaches this one | The owner's ruling: `/cs` stays, and Chat Sorter should win it | 2026-12-30 | SLASH-2 fails in the game (then `/chatsorter` only), or the owner picks another command |

### Files over the 1500-line cap

Nothing is over the cap today.
