# Language filter and one floating bar: design

Status: approved by the owner on 2026-12-31. Two independent parts, built in this order.

## Why

- Learning mode suggests rules for Russian phrases, one phrase at a time. The owner wants whole scripts gone, without a rule for each.
- The floating ring and ticker repeat each other, cut the ad short, disagree on what is new, and list ads that cannot be clicked.

# Part 1: the language filter

## What the player gets

- A shipped tag, **Other languages**, on both clients. Its chat setting starts at **Block**. It is given by the addon and by no rule, as Addons is.
- A third view on the Tags tab, beside Tags and Other addons:

```
[ Tags ] [ Other addons ] [ Languages ]
Tag a message when at least [ 50% ] of its letters are in:
  Cyrillic   Russian, Ukrainian and others   [On]   12
  Chinese                                    [On]    4
  Korean                                     [On]    0
  Japanese                                   [On]    0
```

Decided by the owner: one tag for all of them, and all four on.

## What counts

- **The share** is the letters in the scripts that are on, all together, out of all letters. Tagged at the share or over it. 10% to 100% in steps of 5, 50% to start.
- **Letters only.** Numbers, punctuation, raid icons, color codes and emoji are no letters.
- **Links.** The name of a link counts only when it has a letter of one of the four scripts. An English item link does not make a Chinese message look English.
- **Weight.** A Chinese character, a kana or a Korean syllable counts as two letters, since each says more than one Latin letter does.
- **Short messages.** With fewer than three letters of the scripts that are on, before weighting, a message is left alone.
- **Chinese or Japanese.** Both use the same characters. In a message with kana they count as Japanese, otherwise as Chinese.
- It tells scripts, not languages: Ukrainian counts with Russian, and Spanish or German is never tagged.

## How it fits in

- Only what is judged today: the watched channels. Never whispers. Muted players go first, as now.
- Friends, guild, group and the player's own messages are never hidden, as now.
- A message that also matches a rule gets both tags. Block wins over every other setting, so it is hidden, and it is listed only under Other languages. If the player sets the tag to Hide, a more visible tag wins, as with any two tags.
- A tagged message is filed, so learning mode does not see it. What learning already holds and has suggested is dropped where the filter now covers it, and again after a change to the filter.
- Blocked, it does not count on the floating buttons.
- What other addons print is not looked at. It has its own tag.
- Pause hiding, the 24 hour limit and mutes work as for any ad.
- With the tag removed the check is off, and the Languages view says so, as Other addons does.
- The rule tester names the filter when it is what catches a message.
- A script starts off when it is the game client's own: Cyrillic on ruRU, Chinese on zhCN and zhTW, Korean on koKR.

## How it is built

- `modules/Script.lua` (new, pure): reads the raw text and answers the share. A message with no byte from 0xD0 up is let through at once, so plain English costs one search.
- `NS.Judge` asks it after the rules and before a message is let through. A secret value has been turned away by then.
- Saved for each profile, like the tags' chat settings: `profile.languages = { cyrillic, chinese, korean, japanese, share }`, through the schema's one writer.
- The number on each row is how many ads on the board have that script as their largest, kept as `script` on the row.

# Part 2: one floating bar

## The four problems and what fixes each

| Problem | Fix |
|---|---|
| The ring and the ticker both show the funnel and the count | With both on they are **one bar**: the ring at the left, the line growing out of it. One funnel, one number, one place |
| A long name leaves the ad 40% of the ticker | In the bar, the ad gets the room of the funnel and the count. In both forms a name shrinks from 90 px to as little as 50 when the ad does not fit. With a long name the ad gets about 222 px of a 364 px bar, against 118 now |
| The rim shows the last 16 ads, the number only new ones | The rim shows **new ads only**. Up to 16, one part each. Past 16, each tag's share of the 16 parts, at least one for each tag while there is room. Nothing new: an empty rim |
| The list under the ring cannot be clicked | It becomes a list of the tags with new ads: color, name, number and the latest ad. A click opens the board on that tag **with that ad picked**. It stays open while the mouse crosses to it (0.3 s) |

## The rest of the behavior

- **Joined or apart.** A switch, *Join the ring and the ticker*, on to start. Turned off, or with only one of the two on, each stands alone as now.
- **Joined, the ring leads.** Its place, scale, opacity, lock, fade and hide settings hold for the bar. The ticker's own are kept, grayed out with the reason, and return when it stands apart. Its width, name and hold settings still apply.
- **Width.** The bar is as wide as the two are side by side now: 64 px and the ticker's width. That width can go up to 500 px in place of 320.
- **Clicks on the bar.** The ring opens or closes the board. The line opens the board on its ad. Right click and drag work anywhere on it.
- **Near the right edge** of the screen the line grows to the left of the ring.
- **Alert dots** stand on the ring only.
- **The list.** Busiest tag first, as many lines as *Latest ads on hover* says (3, 5 or none), and a last line for the rest: "and 2 more". With nothing new it lists the latest ads, and a click opens the board on that one.
- **The tag stack** stays as it is, off to start.
- Nothing moves by itself in combat, as now.
- No saved setting changes its meaning, so there is no migration. Places the player dragged the ticker to are kept.

## How it is built

- `modules/Fresh.lua`: the rim's shares count from what is new. A new reader gives each tag's latest new ad.
- `modules/Float.lua` keeps one frame each. Joined, the ticker is laid out against the ring and leaves dragging, fading and placing to it.
- `modules/FloatRing.lua`: the list becomes buttons.
- One new setting, `profile.float.join`.

# Both parts

**Not in this work:** languages in Latin letters, translation, a setting for each script's chat behavior, a new look for the tag stack.

**It would be a failure if** an English message were blocked for its links or a few odd letters, a friend's or guild member's message vanished, or a click meant for the game landed on an invisible part of the bar.

**Tests first**, under both client profiles: every script, mixed text, links, the limits of the share, short text, never-hidden people, learning, the tag removed, a secret value; and for the bar joined, apart, one off, long names, 0, 1, 16 and 17 new ads, the list's clicks and its grace time, combat and the right edge. The time to judge one message stays within `tests/perf.lua`'s limits. Test mode gets a made-up ad in another script. Samples are made up, never a real message or player.

**Docs with the code:** data-flow, schema, settings-panel, scope, module-map, smoke tests (results blank) and the locale strings.

**No deviation from the standard is expected.** The floating buttons' existing one (dragged without a handle) covers the bar.

## Approaches

**Language tag.** One tag for all scripts (picked by the owner: one row, one setting), or one for each (Chinese blocked and Russian only hidden, at four more rows).

**Where the check lives.** A step of its own in the judge (picked: a share of letters is no word match), or a new kind of rule (it could be edited and shared, but the rule language has no way to say it and the owner asked for it to live in the addon).

**Floating buttons.** A: one bar. B: a ticker of two lines, with the most room for the ad but 42 px high and still a second funnel and count. C: the ring opens into a list of tags. Picked: A and C. The owner asked for all four problems to be fixed, and B leaves the first.

## Settled by the builder, to be checked by the owner

The double weight, the three-letter floor, a client's own script starting off, Block to start, the join switch, 500 px, the name shrinking to 50 px, the list's fallback to the latest ads, and the stack staying.
