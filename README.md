# Chat Sorter (Retail and Forever)

![Interface](https://img.shields.io/badge/Midnight-12.1.7-purple)
![Interface](https://img.shields.io/badge/Forever-1.60.1-brown)
![CurseForge Version](https://img.shields.io/curseforge/v/1929857)
<br>
[![License](https://img.shields.io/badge/License-MIT-orange)](LICENSE)
[![Standard](https://img.shields.io/badge/Ka0s-WoW_Addon_Standard-yellow)](https://github.com/tusharsaxena/WowAddonStandards)
[![Tests](https://img.shields.io/badge/Tests-888%2F888_passing-green)](docs/automated-tests/RESULTS.md)

Trade chat in a busy city is mostly the same twenty people selling the same summons. Chat Sorter
moves all that out of your chat and into a window of its own, sorted by what it is, so you can look
when you want a portal and forget about it when you don't.

Version 0.1.0 is in development. It takes ads out of your chat and lists them in its
window. What your other addons print goes there too, except errors, which stay in chat. You can change those rules, write your own, and choose what your chat does with each kind of ad. The first time you log in it says so,
with a button to keep ads in chat.

Supports Retail and WoW Forever.

## Screenshots

None yet. They come with the first release.

## Usage

### Getting started

There's nothing to set up. The first time you log in you can pick a look, or close the picker to leave it as it is. Then a message says
that ads now go to the board. **Open board** takes you there, and **Keep ads in chat** leaves your chat as it was.
You can change your mind later: `/cs pause` switches between hiding ads and addon messages and leaving them in your chat. They go on the board either way.

Open the window with `/cs toggle`, from the minimap button's menu, or with a key you pick under **General → Keybindings** in the settings.
Drag it by the title bar and size it by the corner. The marks at the top right lock it, fold it down to the title bar,
open the settings and close it.

### The board

This is where the ads are. Click a tag at the left to see only its ads, and **All** for all of them. **Unfiltered** has the messages no rule matched, which stay in chat too. **Offers** shows people who have
something to give and **Wanted** those who are looking for it. Type part of a name or a message in the search box, or ask for ads of the last few
minutes, or of one channel. **Clear** takes it all off.

Click a column header to sort, and again to turn it round. A repeated ad stays one row, and the # column counts how often
it was said. New ads wait while your mouse is on the list, and a button at the bottom tells you how many there are.

Click an ad to read all of it, or right-click it for a menu. Links work as in chat. You can:

- **Whisper** or **Invite** the player. Whisper only opens the chat box, and you write the message.
- See the player in **Better Who**, if you have that addon.
- **Change tags**, for this ad and when it's said again.
- **Test** it, which shows the rules that match it and the words that did it.
- **Make a rule** from it, if one of your addons printed it.
- **Mute** the player, for this session or for good.

### Tags and muted players

The **Tags** tab lists every tag. Pick what your chat does with its ads:

- **Show** leaves them in chat as always.
- **Show once** shows an ad one time, and again after half an hour of quiet.
- **Hide** takes them out of chat.
- **Block** hides them whatever their other tags say, and the board only shows them when you click that tag.

When an ad has several tags, the one that shows the most wins, unless one of them blocks.
Click a tag to change its name, color or place, or to remove it. **+ New tag** makes one of your own. It is also at the bottom of the menus that pick tags, for a rule and for an ad.

**Other addons** lists the addons that have printed something. Most of what they print is on the board only, but
errors stay in chat. Pick Show for an addon to keep the rest of its lines there too.

**Languages** is for messages written mostly in Cyrillic, Chinese, Korean or Japanese letters. They get the tag Other languages, which starts
on Block. If you read one of the four, switch it off there. The one your game itself is in, if any, starts off. Spanish or German is never caught.

To mute a player, press **Mute** beside an ad, type the name on the **Muted** tab, or type `/cs mute` and the name,
which is for good. You can also right-click a name in chat and pick **Mute**: that opens the tab with the name filled in, and you press **Mute** there. On the tab you choose **This session** or **Always**, and see everyone you muted and how many of their messages were stopped. **Unmute** takes one off.

### Your own rules

The **Rules** tab lists every rule. Click its colored square to switch it on or off, and its name to open it.

A rule reads as a sentence: *If it says any of* these words, *and any of* those, *but not* these, *then tag it*. Type a word and press Enter to add
it, and click its cross to take it out. **Only offers** and **Only wanted** ask for one side. Nothing counts until you press **Save**.
Paste a message under the rule to see whether it catches it, or type `/cs try` and a message to see which rules match.

**Look at** says whose lines a rule reads: players or your other addons. One for addons can be kept to a few of them, and without any words it takes
everything they print. Three come ready-made: one for all lines, one for errors, and one for "loaded" messages.

You can also start from chat: right-click a player's name there and pick **Filter**. A new rule opens with a few words from that message.

When the same kind of message keeps coming and no rule covers it, a line at the top of the tab offers a suggestion.
**Add rule** takes it as it is, and **Edit first** lets you change it. **Not now** puts it away for a
while, and **Never** drops it for good. Nothing becomes a rule unless you say so. `/cs learn` turns suggestions off or on.

**More** has rules as text or regex, ready-made word lists, single channels, alerts, and putting back the rules that came with the addon.
**Export rules** there puts your own rules, tags and lists, and what you changed, in one string to copy. **Import rules** takes someone else's, and
shows everything it will change first.

### Alerts and floating buttons

Turn on **Alert** for a tag, or **Alert me** under **More** for a rule, and a message shows on your screen when such an ad comes in, with
buttons to whisper the player or open the board. In combat or an instance it waits until you're out.

Colored dots on the minimap button count what's new: gold for ads you asked for, red for warnings, green for suggested rules, and blue for
addon messages. Click a dot, or type `/cs alerts`, for the list. Opening the board clears the blue one too.

The floating buttons show what comes in while the window is closed. Click one for the board, right-click for the menu, and drag it where you want it.
Each has its own size, lock and rules for when it hides. While the ring and the ticker are joined, the ring's hold for both.

- **The ring** has a number for the new ads and the colors of their tags. Hold your mouse on it for a list, and click a tag or an ad there.
- **The ticker** shows the latest ad, coming out of the ring on two lines, to the right or the left. Hold your mouse on it for the whole ad; a click takes you to it. With no ad to show it folds away. In the settings you can take the two apart.
- **The tag stack** lists the tags that have new ads. It grows down or up, and it's off until you type `/cs float stack`.

Titan Panel, ElvUI and other broker bars can show the same thing. Turn on **Ka0s Chat Sorter: Ads** in the bar addon. Its title is the number of new ads, the latest ad or the busiest
tags; Shift-click changes which. Hold your mouse on it for the list, click it for the board, and right-click for what the title and the list show.

### Settings and commands

- **General** turns the addon off, pauses hiding, sets how long ads are kept, and has the window's scale, the minimap button and the skin.
- **Chat** picks which chat is read, down to a single channel. The player channels you're in are listed there; untick one to leave it alone.
- **Notifications** picks what the minimap button counts and in which colors, and turns the message and the sound on or off.
- **Floating buttons** has a tab for each of the three and one for the bar, and picks which tags count.

Most settings go with your profile. How long ads are kept and the learning settings are the same for your whole account.

If another addon uses `/cs` too, Chat Sorter takes it. That addon's other commands keep working, and `/chatsorter` does the same as `/cs`.

### Looks and test mode

`/cs skin` opens the skin picker. The window fills with made-up ads meanwhile so you can see each skin, and **Apply** saves the one you pick.

Test mode, in the minimap button's right-click menu, does the same without the picker. Sim mode plays a
made-up trade channel step by step. Your own ads and rules come back when you turn it off, and nothing you changed there is kept.

Settings are under **Settings → AddOns → Ka0s Chat Sorter**, and `/cs help` or `/chatsorter help` lists every command.

## How Chat Sorter works

It reads trade, services, group finder, general and player-made channels, plus say and yell, and compares each
message with a list of rules. A rule gives a message one
or more tags, like Summons or Goods, and the tags decide whether it stays in your chat. A message in another script gets its tag without a rule.

What your other addons print has rules of its own and goes to the board as well, whichever chat window it was printed in. Errors stay in chat all the same. So do answers to a command
you typed and lines it can't trace to an addon.

Your own messages always stay in your chat, and so do those from friends, your guild and your group unless you say otherwise. If something goes
wrong while a message is being checked, it stays too.

Whispers are left alone. Chat Sorter never reads them, and there's no setting that makes it.

## FAQ

| Question | Answer |
| -------- | ------ |
| Why is the window empty? | No ads have come in yet, or your filters leave none. Press **Clear**. An ad is dropped an hour after it was last seen, unless you change that under **General → Ads**. |
| Where did my other addons' messages go? | To the board, under the Addons tag. Errors stay in chat. To keep everything one addon prints, set it to Show under **Other addons** on the **Tags** tab. |
| Where are the gold sellers? | Blocked ads only show when you click their tag. |
| Why don't I see messages in Russian? | They have the Other languages tag, which blocks them. Switch Cyrillic off under **Languages** on the **Tags** tab, or set the tag to Show. |
| How do I get the ads back in my chat? | Type `/cs pause`. They still go on the board. Type it again to hide them. |
| Why did my rule stop working? | If it says *stopped*, its pattern was too slow. Make it simpler and save it. If you removed its only tag, give it another one. |
| Will it read my whispers? | No, never. |
| I use CombatStatus. What happens to `/cs`? | It opens Chat Sorter. Use `/combatstatus` for CombatStatus. |

## Troubleshooting

| Symptom | Fix |
| ------- | --- |
| A command says the addon is off | Type `/cs enable`. |
| `/cs` opens another addon | Use `/chatsorter`. It does the same. |
| The window won't move | It's locked. Press the lock at its top right, or type `/cs unlock`. |
| Test mode won't start | Wait until you're out of combat, and stop any simulation first. |
| Something looks wrong and I want to report it | Follow [Reporting a bug](#reporting-a-bug) below. |

## Reporting a bug

- Type `/cs debug on` and reproduce the bug.
- Type `/cs diagnostics`.
- If the debug window isn't open, open it with `/cs debug`. Press **Copy**, copy the entire output, and include it with your bug report.

The report is added after the debug trace in the same window, so one copy carries both.

## Issues and feature requests

Bugs and feature requests are tracked at
[github.com/tusharsaxena/ChatSorter/issues](https://github.com/tusharsaxena/ChatSorter/issues).
Please file them there rather than in comments. That's where the project's whole to-do list
lives.

## Version History

| Version | Date | Highlights |
|---|---|---|
| 0.1.0 | Unreleased | - In development: ads are taken out of chat and listed in a window; a rule editor with import and export; suggested rules; tags with a chat setting each, and a mute list; a filter for messages in other scripts; rules for what other addons print; notifications; a floating ring, ticker and tag stack; an entry for broker bars; settings, commands, minimap button and skins |

## Credits

- Icons from [Open Iconic](https://github.com/iconic/open-iconic) by Waybury, MIT license.
- Funnel icon by Delapouite, from [Game-icons.net](https://game-icons.net), [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). Rasterized, its background removed and recolored white.
