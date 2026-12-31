# Language filter and one floating bar: design

Status: approved by the owner on 2026-12-31. Four parts. Parts 3 and 4 and *Decided after the approval* came the same day, from the owner's answers to mockups.

## Why

- Learning mode suggests rules for Russian phrases, one phrase at a time. The owner wants whole scripts gone, without a rule for each.
- The floating ring and ticker repeat each other, cut the ad short, disagree on what is new, and list ads that cannot be clicked.

## Decided after the approval (these win over anything below)

| Question | The owner's answer |
|---|---|
| One line or two in the joined bar | Two: the ad on the first, name and tag under it. 42 px high beside the 56 px ring |
| The bar with no ad to show | Only the ring stays. The line folds away and comes back with the next ad |
| The list under the ring and the broker | One list for both: the tags with new ads on top, the latest ads below, all of it to click |
| How many ads that list has | The last 10 to start, for the ring and the broker, and the player can change it |
| Rules for what other addons print | In one list with the players' rules, each saying whose lines it looks at |
| What comes ready-made for them | Three rules: all of it (Hide), errors (Show), startup lines (Hide) |
| Old settings | Not released yet, so no migration and no old default kept. The owner resets the profile |
| Found in the review of part 1 | Words the sender typed beside a link must reach the share by themselves too. A letter counts to the three only beside another one, so a text face is left alone |
| A second broker object, which launcher-§1 forbids | An accepted deviation, with a row in `docs/ARCHITECTURE.md` |

The mockups are the deck "Chat Sorter floating buttons", slides 17 to 26.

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
- Plain talk in those scripts is filed too, so at most 500 rows with no other tag are kept, the oldest going first, as with one addon's lines. The players' ads are never pushed off by it.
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
| A long name leaves the ad 40% of the ticker | In the bar, the ad gets the room of the funnel and the count. In the bar the ad has a line of its own, about 296 px of a 364 px bar against 118 now. In the ticker by itself a name shrinks from 90 px to as little as 50 when the ad does not fit |
| The rim shows the last 16 ads, the number only new ones | The rim shows **new ads only**. Up to 16, one part each. Past 16, each tag's share of the 16 parts, at least one for each tag while there is room. Nothing new: an empty rim |
| The list under the ring cannot be clicked | It becomes the shared list: a chip with its number for each tag with new ads, then the latest ads with who and how long ago. A click on a chip opens the board on that tag, on an ad at that ad. It stays open while the mouse crosses to it (0.3 s) |

## The rest of the behavior

- **Joined or apart.** A switch, *Join the ring and the ticker*, on to start. Turned off, or with only one of the two on, each stands alone as now.
- **Joined, the ring leads.** Its place, scale, opacity, lock, fade and hide settings hold for the bar. The ticker's own are kept, grayed out with the reason, and return when it stands apart. Its width, name and hold settings still apply.
- **Width.** The bar is as wide as the two are side by side now: 64 px and the ticker's width. That width can go up to 500 px in place of 320.
- **Clicks on the bar.** The ring opens or closes the board. The line opens the board on its ad. Right click and drag work anywhere on it.
- **Near the right edge** of the screen the line grows to the left of the ring.
- **Alert dots** stand on the ring only.
- **The list.** Chips busiest first, in as many lines as they need. As many ads as *Latest ads on hover* says (none, 3, 5, 10 or 15; 10 to start in place of 3; none means no list, as now). With nothing new there are no chips.
- **Folded.** Before the first ad, and once the ticker's hold time is over, only the ring is on the screen.
- **The tag stack** stays as it is, off to start.
- Nothing moves by itself in combat, as now.
- No saved setting changes its meaning, so there is no migration. Places the player dragged the ticker to are kept.

## How it is built

- `modules/Fresh.lua`: the rim's shares count from what is new.
- `modules/Float.lua` keeps one frame each. Joined, the ticker is laid out against the ring and leaves dragging, fading and placing to it.
- `modules/FreshList.lua` (new): the list, one frame for the ring and the broker.
- One new setting, `profile.float.join`.

# Part 3: the broker

A second LibDataBroker object, type `data source`, beside the launcher. It is never given to LibDBIcon. Name `ChatSorterAds`, label `Ka0s Chat Sorter: Ads`, icon the funnel.

- **Title**, one of three views, picked by the player: **Count** ("14 new", to start), **Latest ad** ("14 Sampleton: WTS summon...", 20 to 80 letters, 40 to start), **Tags** ("Summons 9  Portals 3", 1 to 6 tags, 3 to start, busiest first). A switch, on to start, adds each kind of alert that has something new, in its color.
- **Nothing new:** Count and Tags say "0 new". Latest ad keeps the ad, or says "0 new" before the first. With the addon off it says "off".
- **Mouse on it:** the shared list, toward the middle of the screen. *What the list shows*: both, tags or ads; 3, 5, 10 or 15 ads, 10 to start.
- **Left click** opens or closes the board; in the Latest ad view it opens the board on that ad. **Shift-click** goes to the next title view. **Right click** opens a menu with the title views, the list views and Settings.
- **Settings:** a tab *Broker* on the Floating buttons page, for each profile (`profile.broker`). *Tags that count* holds for it too. No switch for on or off, since the bar addon has one (launcher-§1).
- What is new is counted whenever the addon is on, since the addon cannot know whether a bar shows the object. The title is written only when it changes, at most five times a second.
- It moves nothing and draws nothing in combat but the title's text and the list the player asks for.
- The launcher keeps its own count of notifications.

# Part 4: rules for what other addons print

Until now every such line got the Addons tag and no rule was asked. Now rules decide that too.

- **One list.** A rule looks at players' chat or at other addons, never both. The sentence of every rule starts with *Look at*: *Players* or *Other addons*. In the list an addon rule has the word *addons* at its end, in the muted color, unless a state such as *not saved* stands there.
- **An addon rule reads:** *from* any addon or the ones picked, *and says any of* words, *but not* words, *then tag it*. With no words it takes every line of those addons. More rows, word lists, text and regex work as for players. *And it is* (offer or wanted) and *but only in* (channels) are not there, and go when the rule is changed to addons.
- **The addon menu** lists the addons that are loaded and those with lines on the board. One that is picked and not installed stays in the rule.
- **What decides** is the same as for players: Block wins, then Show, Show once, Hide. *Show* for one addon under *Other addons* on the Tags tab counts as one more tag set to Show. So a tag on Block wins over it, which is new.
- **A line no rule matches** stays in chat and is not filed, as with players.
- **Not changed:** whose line it is, answers to a slash command (they stay, and no rule is asked), lines over 300 bytes, the warning for a line that looks like an error, and taking a line out of chat. Learning and suggestions are for players only. The language filter does not look at these lines.

| Ready-made rule | Looks for | Tag, and where its chat setting starts |
|---|---|---|
| Everything addons print | any addon, any words | Addons, Hide |
| Addon errors | the words `Notify.LooksLikeError` knows, as far as a rule can say them | Addon errors (new), Show |
| Loaded and version lines | loaded, version, new version, update available, type / for options | Addon startup (new), Hide |

- **The tester** tries a pasted line as if the first addon the rule names had printed it, or any addon when it names none. *What all rules say* asks the rules of the same kind only.
- **From the board:** right click on an addon's line has *Make a rule*, with the addon and the line's words filled in. *Test* works on it too.
- **Saved** on the rule: `source = "addon"` (nothing for players) and `addons = { folder, ... }` (nothing for any). Export and import carry both.

# All parts

**Not in this work:** languages in Latin letters, translation, a setting for each script's chat behavior, a new look for the tag stack.

**It would be a failure if** an English message were blocked for its links or a few odd letters, a friend's or guild member's message vanished, or a click meant for the game landed on an invisible part of the bar.

**Tests first**, under both client profiles: every script, mixed text, links, the limits of the share, short text, never-hidden people, learning, the tag removed, a secret value; and for the bar joined, apart, one off, long names, 0, 1, 16 and 17 new ads, the list's clicks and its grace time, combat and the right edge. The time to judge one message stays within `tests/perf.lua`'s limits. Test mode gets a made-up ad in another script. Samples are made up, never a real message or player.

**Docs with the code:** data-flow, schema, settings-panel, scope, module-map, smoke tests (results blank) and the locale strings.

**Deviations.** The second broker object (launcher-§1, anti-pattern #81), ratified by the owner on 2026-12-31. The floating buttons' existing one (dragged without a handle) covers the bar.

## Approaches

**Language tag.** One tag for all scripts (picked by the owner: one row, one setting), or one for each (Chinese blocked and Russian only hidden, at four more rows).

**Where the check lives.** A step of its own in the judge (picked: a share of letters is no word match), or a new kind of rule (it could be edited and shared, but the rule language has no way to say it and the owner asked for it to live in the addon).

**Floating buttons.** A: one bar. B: a ticker of two lines, with the most room for the ad but 42 px high and still a second funnel and count. C: the ring opens into a list of tags. **Where addon rules go.** A switch over the list, as on the Tags tab (short lists, no extra part in the sentence), or one list for both. Picked by the owner: one list.

Picked for the bar: A and C, with B's two lines inside the bar, where they cost no height.

## Settled by the builder, to be checked by the owner

**The broker's list.** A plain tooltip (the same in every bar addon, only to read), or a list to click. Picked by the owner: a list with both views. A display that ignores `OnEnter` shows no list; that is accepted.

The double weight, the three-letter floor, a client's own script starting off, Block to start, the join switch, 500 px, the name shrinking to 50 px, the list's fallback to the latest ads, and the stack staying, the 500 row cap, and all of part 3 but the list and the deviation. The list serves the ring too.
