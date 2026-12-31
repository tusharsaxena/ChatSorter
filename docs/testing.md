# Testing — Ka0s Chat Sorter

## The headless suite

```sh
lua tests/run.lua                               # the Retail profile (the default)
KA0S_KIT_CLIENT=forever lua tests/run.lua       # the WoW Forever profile
lua tests/run.lua --list                        # the case inventory, written to docs/test-cases.md
```

Chat Sorter ships on Retail and WoW Forever, so **both profiles are the commit gate** (clients-§6):
each run must end with 0 failed. Long runs go through the bounded runner,
`~/.claude/dev-copilot/bin/ka0s-bounded lua tests/run.lua`.

The harness is the vendored LibKa0s testkit in `tests/_kit/` (from LibKa0s v1.152.0; never edited: a
kit problem is fixed upstream and re-vendored). `tests/run.lua` loads `libs/LibKa0s/LibKa0s.xml`'s
files and the TOC's files into one shared mocked environment (over `tests/wow_mock.lua`, a thin
extender of the kit's base mock), runs `OnInitialize`, and declares every suite: the addon's own under
`tests/` and the kit's (`test_diagnostics_contract`, `test_eol`, `test_prose`, `test_layout_cap`,
`test_lizard_sighted`, `test_skin_values`, `test_skin_switch`, `test_client_globals`,
`test_toc_paths`, `test_foreverdb_loads`) by directory. `test_prose`'s per-file, per-word waivers live
in `tests/prose_waivers.lua`, each with its reason.

A case that needs its own addon (its own slash tables, a reset profile) builds one
through `T.newAddon`, `T.bootAddon` or `T.enableAddon`, each over a fresh mock.

| Suite | Covers |
|---|---|
| `test_loadorder` | the runner's load lists, the TOC's dual-client shape, the client read in Compat alone |
| `test_schema` | the Master controls, every row against the defaults tree, the write seam, the minimap inversion, Reset all in combat |
| `test_pages` | the five pages in order, and each page's tabs |
| `test_testmode` | test mode's one switch and its message |
| `test_locale` | enUS carries every routed key and nothing else |
| `test_database` | the migration runner, the store's own name, the per-client default skin |
| `test_bus` | the message catalog |
| `test_slash` | `NS.COMMANDS`, the reserved verbs, `slash_both_registered`, `slash_claim_wins_over_earlier` over a model of the client's slash import |
| `test_compat` | the client key per profile, the combat read, the secret guard |
| `test_compat_chat` | the chat half of the compat family over `tests/chat_client.lua`, a model of the client's chat windows |
| `test_launcher` | the logo files, the broker object and its five toggles |
| `test_window` | the window's shell: marks, lock, drag, fold, place, size and least size, strips, test mode |
| `test_keybinds` | `Bindings.xml`, the binding's button, its refusal while off |
| `test_sim` | the Sim mode pair, the refusals, the scenario, the seam |
| `test_skinsetup` | the skin owner, the picker's preview, `/cs skin` |
| `test_perf` | the harness is wired and every declared bucket is reached |
| `test_probe` | `/cs probe` and its steps: what is saved, that no text, sender or secret is, the removal, the end of the watch |
| `test_clean` | `modules/Clean.lua`: codes, links, punctuation, glued opening words, prices, text outside ASCII |
| `test_script` | `modules/Script.lua`: each of the four scripts, what is a letter, the share, links, the double weight, short text, kana, a script that is off, broken bytes, no garbage |
| `test_regex` | `modules/Regex.lua`: a table of patterns, texts and spans, whole characters, case, errors, the step limit, no garbage |
| `test_rules` | `modules/RuleText.lua` and `modules/Rules.lua`: the text form both ways, what matches, the index, the step limit, the player's changes over an update, each client's shipped content, rules for addon lines |
| `test_chatlog_tools` | the scripts in `tools/chatlog/`, over a made-up log: only public lines come out and no name, the two parts, the judges' score, the leak check over a repo of its own |
| `test_side` | `modules/Side.lua`: whether an ad offers or wants, from its opening words, its hints and what follows `lf` |
| `test_store` | `modules/Store.lua`: repeats and new offers, pruning, the caps, realm and faction, the player's tags, queries, mutes |
| `test_judge` | `modules/Judge.lua`: which setting wins, who is never hidden, mutes, show once, remembered lines, secrets, no garbage, the language filter, what other addons print |
| `test_listen` | `modules/Listen.lua` over `tests/chat_client.lua`: one line in many windows or none, which chat is watched, custom channels, hidden values, no whisper, the pause, the stand-down, errors, pruning |
| `test_chat_menu` | `modules/ChatMenu.lua` and `modules/RuleFrom.lua`: where the entries stand, the rule made from each of 40 messages, no names, whispers never asked for, hidden lines, muting and unmuting, drafts kept, off |
| `test_learn` | `modules/Learn.lua`: what is counted and what is not, both kinds of suggestion, spellings, ordinary chat, the tag, the answers, the caps, the limits, no name saved, small steps |
| `test_addon_lines` | `modules/AddonLines.lua` over `tests/chat_client.lua`, hiding on and off: which lines are never claimed, the owner, command replies, equal and stamped lines, a window opened later or again, a burst, each addon's setting, errors, the stand-down |
| `test_board` | the Board tab: one tag at a time, the side, the numbers at the left, search, order, dimmed and blocked rows, the held list, a profile from when it had two sizes, what a click reaches, links, simulation, no draw while closed |
| `test_side` | `modules/Side.lua` and what goes by it: offer or wanted from the opening words and phrases, a rule that asks for one side, the board's switch, sharing, lists that change |
| `test_defaults` | what ships, for both clients in one run: made-up lines each rule must match and must not, ordinary talk no rule may touch, and nothing of one client in what both share |
| `test_rules_tab` | the Rules tab: the squares, everything under *More*, Save only after a change, the tester's one line, sentence and text as one rule, text that cannot be read, words into a pattern, new, removed and reset rules, a lost tag, word lists, *Test* on an ad, rules for other addons (the sentence, the addons, the tester, one made from a line), a stopped rule, the export and import pages |
| `test_tester` | `modules/Tester.lua`: which rules match and why, the rule being edited, channels, slow patterns, rules for addon lines |
| `test_share` | `modules/Share.lua`: the round trip, what is found again, what is shown first, strings that are broken or hold something else, the chat settings, rules for addon lines |
| `test_tags_tab` | the Tags tab: settings per profile, removing a tag that rules and ads use, order, names (saved, refused and not saved yet) and colors, other addons, the languages, drawing by itself; the Muted tab |
| `test_suggest` | the suggestions page: its line on the Rules tab, a card, its four answers, *Edit first* saving nothing, a new tag, the never list, the empty page, holding still under the mouse |
| `test_notify` | the notifications: each kind's count, seen, switched off, the half hour, what looks like an error, rule alerts, the dots, the list and where its lines lead, the toast's wait, the broker, off and on, no library |
| `test_float` | the floating buttons: which show and when, nothing in the login's own frame, what counts as new and when it is seen, one draw for a burst, no timer and no frame while off, the ring, the ticker and the stack, the dots and the list a click on one opens, the menu, dragging and the saved place, whole pixels, contrast in every skin, test mode |
| `test_fresh_list` | the list on the ring: its chips and ads, what a click on each opens, the way of the mouse to it and when it closes, an ad that goes while it is open, how many ads, where it opens, the stand-down |
| `test_broker` | the broker: its object beside the launcher, each view of the title, its gap, letters and codes, the alerts, when it is written, its clicks, menu and list, off and on, no library, test mode, a profile and a skin |
| `test_settings` | the settings of the feature pages and the Ads tab: each one changes something, whose it is, the limits, the channels by name and the plain box that adds one, who is never hidden, Defaults, a profile switch and reset, and `/cs pause`, `learn`, `mute` and `try` |
| `test_first_run` | the first-run message: once, its two buttons, closing it, its waits, no library |
| `test_demo` | test mode and the simulator beside the player's own board: nothing saved, real chat goes on, nobody made up is acted on, the scenario through the real path |
| `test_surface_parity` | every degradation stub against the live surface (testing-§8) |
| `test_vendor_sync` | `libs/LibKa0s/` and `tests/_kit/` byte-identical to the tag (testing-§11) |
| `test_disabled` | slash-commands-§7's ten steps |
| `test_diagnostics` | this addon's report sections |

## Lint

```sh
~/.claude/dev-copilot/bin/ka0s-bounded luacheck .
```

0 warnings and 0 errors is the gate. `.luacheckrc` names every global the addon reads or writes.

## The automated-test record

`tests/_kit/run-automated-tests.sh` runs lint, tests, perf and complexity and writes a bundle under
`docs/automated-tests/`. See [automated-tests/README.md](automated-tests/README.md).
