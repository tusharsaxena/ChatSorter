# Schema — Ka0s Chat Sorter

`ChatSorterDB` (AceDB-3.0) and `ChatSorterPerfDB` (LibKa0s-Perf-1.0's captures). Every default lives in
`defaults/Profile.lua`; every write goes through `NS.SetByPath` (`settings/Schema.lua`).

## Profile

| Path | Default | Written by |
|---|---|---|
| `enabled` | `true` | the Enable row, `/cs enable` and `/cs disable`, the launcher's Enabled entry |
| `scale`, `alpha` | `1`, `1` | the Master scale and Master opacity rows |
| `locked` | `false` | the Lock frame row, `/cs lock` and `/cs unlock`, the title bar's lock, the launcher's Locked entry |
| `window.point` | none (centered) | `modules/Window.lua`: a drag or a resize of the window; Reset position clears it |
| `window.size` | none (1160 by 600) | `modules/Window.lua`: a resize of the window; never under 900 by 460 |
| `window.minimized` | `false` | `modules/Window.lua`: the title bar's minimize mark |
| `general.fade`, `general.fadeIn`, `general.fadeOut` | `true`, `0.2`, `0.2` | the Window tab |
| `general.toolScale` | `1` | the Window tab's tool-window size |
| `skin.*` | the library's per-client default | the Skin tab and the first-run picker |
| `watch.*` | the public chat on; `guild`, `party`, `raid`, `system` off | which chat is read ([data-flow.md](data-flow.md#listening)); the Chat page sets it. `["#name"]` sets one channel by itself: `modules/Listen.lua` (`Listen.SetChannels`), the row `watch.channels` |
| `languages.cyrillic`, `.chinese`, `.korean`, `.japanese` | `true`; the one of the client's own language `false` | which scripts the language filter looks for ([data-flow.md](data-flow.md#the-script-of-a-message)). The Tags tab sets them, under *Languages* (`modules/LanguagePane.lua`). Five rows of the Chat page that it does not draw; its Defaults button resets them |
| `languages.share` | `0.5` | the share of a message's letters that have to be in them, 0.1 to 1 |
| `neverHide.friend`, `.guild`, `.group` | `true` | whose ads stay in chat; the Chat page |
| `paused` | `false` | `modules/Listen.lua`: hiding is paused, filing goes on. Pause hiding, `/cs pause` and *Keep ads in chat* set it |
| `chatMenu` | `true` | whether the menu of a player's name in chat has *Filter* and *Mute* ([data-flow.md](data-flow.md#the-chat-menu)); the Chat page |
| `tags` | empty | `modules/Judge.lua`: `[id] = { chat, alert }`: a tag's chat setting where it differs from the tag's own start, and `alert = true` for one the player wants to be told about. The Tags tab sets both |
| `rules` | empty | `modules/Judge.lua`: `[id] = { alert = true }` for a rule the player wants to be told about. *Alert me* under *More* on the Rules tab sets it |
| `notify.warning`, `.wanted`, `.addon`, `.suggestion` | `true` | which kinds of notification there are. The Notifications page sets it and the rest of `notify`, with `NS.Notify.Sync()` as the reaction |
| `notify.warningColor`, `.wantedColor`, `.addonColor`, `.suggestionColor` | red, gold, blue, green | each kind's color, `{ r, g, b, a }` |
| `notify.toast`, `notify.sound` | `true`, `false` | whether an ad the player asked for shows a message on the screen, and plays a sound |
| `float.dots` | `true` | whether the alert dots are on the floating buttons. The Floating buttons page sets this and the rest of `float`, with `NS.Float.Sync()` as the reaction |
| `float.join` | `true` | whether the ring and the ticker are one bar while both are on ([data-flow.md](data-flow.md#the-floating-buttons)). The ring's place, scale, opacity, lock, fade and hiding hold for it, and the ticker's own stay saved |
| `float.side` | `right` | the side of the ring that the joined ticker comes out of, `right` or `left` |
| `float.skip` | empty | `[tag id] = true` for a tag that does not count there, nor on the broker; `NS.PageRows.SetTagCounts`, the row `float.skip` |
| `float.ring.on`, `float.ticker.on`, `float.stack.on` | `true`, `true`, `false` | which of the three there are; also `/cs float` and the menu |
| `float.<which>.scale`, `.opacity` | `1`, `1` | 0.6 to 1.6, 0.3 to 1 |
| `float.<which>.lock`, `.fade`, `.hideCombat`, `.hideInstance` | `false`, `true`, `false`, `true` | whether it can be dragged, fades when quiet, and hides in combat and in instances |
| `float.<which>.point` | none (above the chat window) | `modules/Float.lua`: a drag; Reset position clears it. `{ corner, x, y }`: its top left corner, for a tag stack that grows up its head's, from the nearest corner of the screen, in `UIParent`'s units |
| `float.<which>.anim` | `wave`, `flash`, `flash` | what it does when an ad comes in: `none`, or one of `Float.ANIMS`: for the ring `wave`, `gather`, `orbit`, `glow`, `blink`, `pulse`, `bounce`, `shake` or `spin`, for the ticker and the tag stack `flash`, `glow`, `blink`, `sweep`, `back`, `spread`, `rise` or `scan` |
| `float.<which>.animTime`, `.animCount`, `.animStrength` | `0.9`, `1`, `0.6` | 0.2 to 3 seconds for one play, 1 to 10 plays in a row, and 0.1 to 1: how bright it is, or how far the picture moves |
| `float.ring.number`, `.peek` | `true`, `10` | the number of new ads, and how many ads the list on hover has: `0` (no list), `3`, `5`, `10` or `15` |
| `float.ticker.width`, `.name`, `.hold` | `300`, `true`, `0` | 180 to 500 pixels, the player's name, and how many seconds an ad stays: `3`, `5`, or `0` until the next |
| `float.stack.rows`, `.order`, `.grow` | `6`, `busy`, `down` | 3 to 6 tags, which is first: `busy`, `newest` or `tags`, and whether the list grows `down` or `up` from its head |
| `broker.view`, `.letters`, `.name`, `.tags` | `count`, `40`, `true`, `3` | the broker's title: `count`, `latest` or `tags`, 20 to 80 letters of the ad, whether its player's name is in front, and 1 to 6 tags. The *Broker* tab sets this and the rest of `broker`, with `NS.Broker.Paint()` as the reaction; Shift-click and the menu on it too ([data-flow.md](data-flow.md#the-broker)) |
| `broker.alerts.warning`, `.wanted`, `.addon`, `.suggestion` | `true` | which kinds of notification follow the title |
| `broker.list`, `.ads`, `.width` | `both`, `10`, `380` | its list: `both`, `tags` or `ads`; `3`, `5`, `10` or `15` ads; 300 to 620 pixels |
| `broker.order` | `busy` | which tag comes first in its title and its list: `busy`, `newest` or `tags` |
| `addons` | empty | `modules/AddonLines.lua`: `[folder] = "show"` for an addon whose lines stay in chat unless a tag blocks them; the start, `hide`, is not saved. The Tags tab sets it, under *Other addons* |

## Realm and faction

AceDB's `factionrealm` part: the people a character can reach. No profile switch or reset touches it.

| Path | Default | Written by |
|---|---|---|
| `rows` | empty | `modules/Store.lua`: the board, by id ([below](#rows-and-mutes)) |
| `lastRow` | `0` | `modules/Store.lua`: the newest row's id; an id is never used twice |

## Session-only state

`NS.State.debug` and `NS.State.testMode` (`core/State.lua`), the judge's remembered lines, the last 512 lines the listener took in, the mutes for this session, the notifications and when each ad last alerted, what is new on the floating buttons and the ids of the latest sixteen ads, the addon lines that wait for the next frame, the messages learning
holds and who said them, the rows and open suggestions when `keep` is `0`, and everything of a demo ([data-flow.md](data-flow.md#two-worlds)). Never saved.

## Global

| Path | Default | Notes |
|---|---|---|
| `schemaVersion` | `0` | raised by the migration runner to `NS.SCHEMA_VERSION` (1) |
| `minimap.hide` | `false` | LibDBIcon's own table; the Minimap button row shows it inverted (launcher-§3) |
| `content.rules`, `content.tags`, `content.lists` | empty | the player's changes, by id ([below](#rules-tags-and-lists)); `modules/Rules.lua` alone writes them, and no profile switch or reset touches them |
| `content.lastId` | `0` | the number of the player's newest rule or tag; an id is never used twice |
| `keep` | `3600` | seconds an ad stays after it was last seen; `0` keeps ads for this session only. For the whole account, because characters share their rows. General > Ads sets it, and `NS.Store.ApplyKeep` follows, for the open suggestions too |
| `welcomed` | `false` | the first-run message was answered; `modules/FirstRun.lua` alone writes it |
| `learn.on` | `true` | learning mode; `NS.Learn.SetOn` also clears what it holds. The Chat page and `/cs learn` set it; the page sets the limits |
| `learn.adRepeats`, `learn.adWithin` | `4`, `3600` | the same ad: how often, within how many seconds |
| `learn.phraseMessages`, `learn.phrasePlayers`, `learn.phraseWithin` | `5`, `3`, `86400` | the same phrase: messages, different players, seconds. Every limit's range is `NS.Learn.LIMITS` |
| `learned.phrases` | empty | `[phrase] = { time, ... }`, at most 2,000 phrases with 50 times each, none older than 7 days; `modules/Learn.lua` alone writes `learned` |
| `learned.open` | empty | open suggestions, at most 10: `{ id, name, cond, ad, tag, caught, players, alsoCatches, examples, last }`; `players` is a number, and `ad` is true for one about a single player's ad. No sender's name is in them |
| `learned.later`, `learned.never` | empty | put away with *Not now* (at most 50) and with *Never*: `{ id, name, cond, at }` |
| `learned.lastId` | `0` | the number of the newest suggestion; an id is never used twice |
| `mutes` | empty | players muted for good, `[key] = { name, realm, stopped, class }`; `modules/Store.lua` alone writes it |
| `probe.main`, `probe.lines`, `probe.watch` | absent | `/cs probe` records, five each, newest last (`modules/Probe.lua`); no reset touches them |

## Rules, tags and lists

What ships is data in `defaults/Rules_*.lua`: one shared file and one per client. The store holds only what the player
changed, so an update can improve the rest. `NS.Rules.Save`, `Remove`, `Reset` and `Together`, which is many of those as one change, are the only writers.

| Saved under an id | Means |
|---|---|
| nothing | as shipped |
| some fields, such as `{ enabled = false }` | those fields are the player's, the others follow the shipped item. `false` in any field but `enabled` means the field was taken away |
| `{ add, drop }` (lists) | words put in and taken out; words an update ships still arrive |
| `{ deleted = true }` | a shipped item the player removed; Reset puts it back |
| `{ own = true, ... }` | the player's own item, whole. Rules and tags are numbered `p1`, `p2`; a list goes by its name |

- A rule is `name`, `enabled`, `cond`, `tags` and optionally `channels`, `source` and `addons`. Its `cond` is `{ any = { { term } }, none = { term } }`
  or `{ regex = pattern }`, which may have a `none` too. Either may have a `side`, `offer` or `want`; without one it asks for neither. A shipped rule is written as text (`when`), never as a pattern.
- A term is a word, a phrase, or the name of a list in braces. `{price}` stands for any price, so no list may be called `price`
  (`NS.Rules.NameProblem`). One that an earlier build saved under that name stays until the player removes it, and nothing reads it.
- A shipped list may have `first`: its words count only at the beginning of a message. It is not saved, and stays when the player changes the words.
- `source` is whose lines a rule looks at: `"addon"` for what other addons print, nothing for what players say. `addons` lists the folders of the
  addons it looks at, nothing for any; one that is not installed stays. An addon rule may have no words. It has no `side` and no `channels`, and a rule for players no
  `addons`: `Save` leaves them out.
- A tag is `name`, `color` (hex), `icon` (a texture) and `order`. `chat` is where its chat setting starts, `show`, `once`, `hide`
  or `block`. It comes from the shipped tag, `hide` for one the player made, and is never saved here: the setting itself is per
  profile (`tags`, above) and `NS.Judge.TagChat` answers it.
- The change is kept per field on purpose: switching a shipped rule off, or renaming it, does not stop its words from
  improving. Once the player edits the words themselves, an update leaves them alone.
- A shipped id is for good. It is never given to something else, and an item is retired with `enabled = false`. Before the first release the tags and
  rules `selling` and `buying` became `goods`. What was saved for them is passed over, and an ad that had them gets its tag when it is said again.
- The lists `offers` and `wanted` hold the opening words of the two sides, and `offer hints` and `wanted hints` what tells the side of an ad with
  none ([data-flow.md](data-flow.md#offer-or-wanted)).
- A rule whose tag was removed loses that tag in use, and with none left it finds nothing. The saved rule still names the tag, so it
  returns if the tag is put back, even when the rule was edited in between: the item in use holds such tags in `lost`, and `Save`
  keeps them. Such a rule with none left is also off in use, with `held` set, and still saved as being on. The order of a rule's tags means nothing.

## Rows and mutes

| Field of a row | Holds |
|---|---|
| `id`, `key` | its number, and its sender as `name-realm` in lower case (`addon:` and the folder for an addon's line) |
| `sender`, `guid`, `kind`, `addon` | who said it, as the client named them; `kind` is `chat` or `addon`. An addon's row has only `addon`, its folder |
| `class` | the class of who said it (`MAGE`), for the color of the name; nothing when the client did not say, and on an addon's row |
| `raw`, `text`, `price` | the message as it came last, its clean text and its price |
| `side` | `offer` or `want` as it was said last; nothing when its words show neither or both, on an addon's row, and on a row saved before there were sides |
| `script` | the script the language filter found it in as it came last, a key of `NS.Script.KEYS`; nothing for any other message |
| `tags`, `tagged` | tag ids in the board's order; `tagged` when the player chose them. Empty for a message no rule took, and when the only one was removed |
| `shown` | `true` when chat has shown it since it was last quiet for 30 minutes; for *show once* |
| `count`, `channels`, `first`, `last` | how often, where (a set), and the first and last time in seconds |

- `text` is saved so that a search and a comparison after a login do not clean 2,000 lines again.
- Switching `keep` to `0` moves the rows out of the saved file, and back again when it changes back. The saved rows of other realms and factions
  are deleted then, or they would stay in the file until such a character logs in.
- A mute goes by the same `key`, so a bare name means the player's own realm. `realm` is that realm, kept when the name was given without one, so that
  the list says on another realm who is meant. A mute for this session is never saved.
- On WoW Forever AceDB's realm is the ruleset (`PvE`, `PvP`), since names there are unique in a region.

## Migrations

`core/Database.lua` runs every step above the stored version, in order, once. Version 1 is a no-op
that stamps a fresh store.
