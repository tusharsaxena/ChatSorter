# Common tasks — Ka0s Chat Sorter

## Add a setting

- Add its default to `defaults/Profile.lua`.
- Register its row in `settings/General.lua`, or in `settings/PageRows.lua` for the Ads tab and the Chat and Notifications pages, `settings/FloatRows.lua` for Floating buttons,
  with a `group`, a `label` and a `desc`.
- For one in the last two, name what it changes in the `EFFECTS` table of `tests/test_settings.lua`: a row without an effect fails.
- Give it an `onChange` if something must react, and add the reaction to the module it belongs to.
- Run `lua tests/run.lua`: `test_schema` holds every row to the defaults tree.

## Add a slash verb

- Add `{verb, L["..."], handler}` to `NS.COMMANDS` in `settings/Slash.lua`.
- Add the description to `locales/enUS.lua` (`test_locale` fails until you do).
- If it is a feature verb, `test_disabled` checks it refuses on one line while disabled.
- Add the row to `docs/slash-dispatch.md`.

## Add a message

- Add it to `NS.MSG` in `core/Bus.lua` as `Ka0s_ChatSorter_<PascalCase>`.
- Subscribe from a module's own bus target (`NS.NewBusTarget()`), never the addon object.

## Change a shipped rule, tag or list

- Edit `defaults/Rules_Shared.lua`, or the client's own `Rules_Forever.lua` or `Rules_Retail.lua`. Write a rule as text in
  `when`, never as a pattern: a long message can make a pattern slow, and the third one switches its rule off (`defaults_no_rule_is_a_pattern`).
- `{price}` in a rule is any price. A list with `first = true` counts only at the beginning of a message.
- Never reuse or delete an id: players' changes are saved under it. Retire a rule with `enabled = false`.
- A rule with `source = "addon"` looks at what other addons print, and may name them in `addons`. It needs no `when`. In the game it is a rule with *Look at* set to
  *Other addons*; *Make a rule* on an addon's line on the board fills one in.
- A new name goes through `L["..."]` and into `locales/enUS.lua`. Words are data and stay as they are.
- Add a made-up line it must match and one it must not to `tests/test_defaults.lua`, which fails for a rule without both. A rule that reads
  plain words such as `selling` or `{trade phrases}` leaves out `{talk}` and `{talk opens}`. A rule with `{trade words}` or `lfm` does not.
- Goods on WoW Forever leaves out the words of every service, so a service needs a rule with `{trade words}` of its own, or its `wts` ads get no tag
  (`defaults_opening_word_is_never_lost`).
- `test_rules` checks that every rule works on its client and names a tag that client has.
- From a chat log, let the workflow do it: [chatlog-rules.md](chatlog-rules.md).

## Change how the side of an ad is read

- An opening word goes in the list `offers` or `wanted` in `defaults/Rules_Shared.lua`, a phrase that only hints at the side in `offer hints` or
  `wanted hints`. What comes after `lf`, `looking for` and `need` is in the
  word sets of `modules/Side.lua`.
- Add the line it is about to the tables in `tests/test_side.lua`, with a made-up name.

## Add a script to the language filter

- In `modules/Script.lua` give it a key in `Script.KEYS`, a name in `Script.NAMES`, its characters in `RANGES`, in order, and its count in `clear` and `byScript`. A script
  with a character that starts below byte 0xD0 needs a lower `MAYBE` too, and every message with such a byte is then read whole.
- Add its switch to `languages` in `defaults/Profile.lua`, and the client's locale to `C.OWN_SCRIPT` in `core/Constants.lua` when the game comes in it. The Languages view and
  the settings rows go by `Script.KEYS`.
- Add texts to `tests/test_script.lua`, both sides of the share, and run `lua tests/perf.lua`.

## Add a view to the broker's title

- In `modules/Broker.lua` add its key to `Broker.VIEWS`, its name to `Broker.VIEW_NAMES` and what it says to `SAYS`. The setting, the menu and Shift-click go by the first.
- Add a case to `tests/test_broker.lua`, and the key to `broker.view` in `docs/schema.md`.

## Switch hiding of addon lines off

- It is on for both clients. Should a client change what the probe found (every probe from P-REMOVE to P-TAINT in `docs/retail-probes.md` and
  `docs/forever-probes.md`), set `C.HIDE_ADDON_LINES` to `false` in `core/Constants.lua`. Lines are then still filed, and stay in chat.
- In the same commit, change what says that they leave chat: the case `addons_hidden_as_shipped` in `tests/test_addon_lines.lua`, the first-run
  message, the Tags tab's sentence over the other addons, the pause's lines, `docs/data-flow.md`, `docs/ARCHITECTURE.md` and `README.md`.

## Change what learning counts

- The limits' defaults are in `defaults/Profile.lua`, their ranges in `NS.Learn.LIMITS`. Common words and opening words are the `STOP` and
  `OPENING` tables in `modules/Learn.lua`.
- Anything done for each message goes in `NS.Learn.See` and has 0.1 ms. The rest goes in the search, which has to call `pause` often.
- Run `lua tests/perf.lua` after either.

## Add a locale string

- Route it through `L["..."]`, the key being the English text, and add `L["..."] = true` to
  `locales/enUS.lua` in key order.

## Add a perf bucket

- Declare it in `core/PerfSetup.lua`, bracket the code in the gated shape (performance-§2), and add a
  case to `tests/test_perf.lua` that reaches it.
