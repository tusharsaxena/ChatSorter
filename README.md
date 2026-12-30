# Chat Sorter (Retail and Forever)

![Interface](https://img.shields.io/badge/Midnight-12.1.7-purple)
![Interface](https://img.shields.io/badge/Forever-1.60.1-brown)
<br>
[![License](https://img.shields.io/badge/License-MIT-orange)](LICENSE)
[![Standard](https://img.shields.io/badge/Ka0s-WoW_Addon_Standard-yellow)](https://github.com/tusharsaxena/WowAddonStandards)
[![Tests](https://img.shields.io/badge/Tests-663%2F663_passing-green)](docs/testing.md)

Trade chat in a busy city is mostly the same twenty people selling the same summons. Chat Sorter is being
built to move all that out of your chat and into a window of its own, sorted by what it is, so you can look
when you want a portal and forget about it when you don't.

Version 0.1.0 is in development. Today it takes ads out of your chat, using a first rough set of rules, and lists them in its
window. What your other addons print goes there too. You can change those rules, write your own, and choose what your chat does with each kind of ad. The first time you log in it says so,
with a button to keep ads in chat.

Supports Retail and WoW Forever.

## Screenshots

None yet. They come once the rest of the window is built.

## Usage

### The window

Open it with `/cs toggle`, from the minimap button's menu, or with a key. You pick the key under
**Options → Keybindings → Ka0s Chat Sorter**, or in the addon's settings under **General → Keybindings**.

Drag it by the title bar and size it by the corner. The marks at the top right lock it, fold it down to the title bar,
open the settings and close it.

### Finding an ad

Type part of a name or a message in the search box. Click a tag at the left to see only those ads, and **All** for
everything. Beside the search, **Offers** shows people who have something to give and **Wanted** those who are looking for it. The number
beside each tag is how many ads you'd get by clicking it.

You can also ask for ads of the last few minutes, or of one channel. **Clear** takes it all off.

Click a column header to sort, and again to turn it round. A repeated ad stays one row, and the # column counts how often
it was said. Ads nobody has repeated for an hour are dimmed.

New ads wait while your mouse is on the list. A button at the bottom tells you how many there are.

### What you can do with an ad

Click one to read all of it. Links work as in chat. The buttons under it let you:

- **Whisper** or **Invite** the player. Whisper only opens the chat box, and you write the message.
- See the player in **Better Who**, if you have that addon.
- **Change tags**, for this ad and when it's said again.
- **Test** it, which shows the rules that match it and the words that did it.
- **Mute** the player, for this session or for good.

Right-click an ad in the list for the same choices.

### Choosing what stays in chat

The **Tags** tab lists every tag. Pick what your chat does with its ads:

- **Show** leaves them in chat as always.
- **Show once** shows an ad one time, and again after half an hour of quiet.
- **Hide** takes them out of chat.
- **Block** hides them whatever their other tags say, and the board only shows them when you click that tag.

When an ad has several tags, the one that shows the most wins, unless one of them blocks. These settings go with your profile.

Click a tag to change its name, color or place, or to remove it. **+ New tag** makes one of your own; then give it to a rule.

**Other addons** lists the addons that have printed something. They all start on Hide, so what
they print is on the board only. Pick Show for one you want in chat. Answers to a command you typed always stay there.

### Changing the rules

The **Rules** tab lists every rule with a colored square. Click the square to switch the rule on or off; an empty square is off. Click its name to open it.

A rule reads as a sentence: *If it says any of* these words, *and any of* those, *but not* these, *then tag it*. Type a word and press Enter to add
it, and click its cross to take it out. Nothing you change counts until you press **Save**.

You can also start from chat. Right-click a player's name there and pick **Filter**. A new rule opens with a few words from that message, and the message
in the box below to try it on. If another rule already catches it, the page names that rule.

A rule can also ask for one side. **Only offers** takes people who have something to give: a seller, a crafter looking for work, a group with room,
a guild that recruits. **Only wanted** takes those who are looking for it.

Paste a message under the rule to see whether it catches it. **What all rules say** shows which others match and what your chat would do.

The rest is under **More**:

- **Edit as text** and **Edit as regex**, if you'd rather type a rule or know patterns.
- **Use a word list** adds a ready-made list, with the short names and misspellings already in it.
- **Only in some channels**, **Alert me** and **Rename**.
- **Reset to default** and **Put back** for the rules that came with the addon.
- **Word lists**, to change the lists or add your own. `offers` and `wanted` hold the words that tell the two sides apart.
- **Import rules** and **Export rules**, to share yours as one string.

### Suggested rules

When the same kind of message keeps coming and no rule covers it, a line at the top of the **Rules** tab offers a suggestion. Click it to see
the words it would look for, its tag and some of the messages.

**Add rule** takes it as it is, and **Edit first** opens it for you to change. **Not now** puts it away until it has kept coming for a
while. **Never** drops it for good, and the list of the same name takes that back. Nothing becomes a rule unless you say so.

### Notifications

Turn on **Alert** for a tag on the **Tags** tab, or **Alert me** under **More** for a rule, and Chat Sorter tells you when such an ad comes in. A message shows on your screen with
buttons to whisper the player or open the board. The same ad won't do it again for half an hour, and in combat or an instance it waits until you're out.

Colored dots on the minimap button count what's new: gold for ads you asked for, red for warnings, green for suggested rules, and blue for
addon messages taken out of your chat. Click a dot, or type `/cs alerts`, for the list. Click a line in it to go there.

### Floating buttons

Small buttons on your screen show what comes in while the window is closed. Click one for the board, right-click for the menu, and drag it where you want it.

- **The ring** has a number for the new ads and the colors of the latest ones' tags. Hold your mouse on it to read them.
- **The ticker** shows the latest ad on one line. A click takes you to it.
- **The tag stack** lists the tags that have new ads. It's off until you type `/cs float stack`.

Each has its own size, lock and rules for when it hides.

### Muting someone

Press **Mute** beside an ad, or type a name on the **Muted** tab. You can also right-click a player's name in chat and pick **Mute**, which puts the name in
the box for you. Pick **This session** or **Always**, then press **Mute** there. The same menu says **Unmute** for someone you already muted.

That tab shows everyone you muted and how many of their messages were stopped. Change how
long it lasts there, or press **Unmute**.

### Sharing rules

On the **Rules** tab, **More** > **Export rules** puts your own rules, tags and lists, and what you changed, in one string to copy. **Import rules** takes someone else's, and shows
everything it will change first.

### Commands

`/cs` opens the settings, and `/chatsorter` does the same. `/cs help` lists every command. The ones you'll want most:

- `/cs toggle` shows or hides the window.
- `/cs pause` leaves ads and addon messages in your chat until you type it again. They still go on the board.
- `/cs mute` and a name mutes that player for good.
- `/cs try` and a message shows which rules match it.
- `/cs learn` turns suggested rules off or on.

If another addon uses `/cs` too, Chat Sorter takes it. That addon's other commands keep working.

### Settings

Everything is under **Settings → AddOns → Ka0s Chat Sorter**.

- **General** turns the addon off, pauses hiding, sets how long ads are kept, and has the window's scale, the minimap button and the skin. **Ads** has buttons to the window's tabs.
- **Chat** picks which chat is read, down to a single channel by its name. It also sets whether friends, guild and group are never hidden, when a rule is suggested, and whether the chat menu has **Filter** and **Mute**.
- **Notifications** picks what the minimap button counts and in which colors, and turns the message and the sound on or off.
- **Floating buttons** has a tab for each of the three, and picks which tags count.

Most settings go with your profile. How long ads are kept and the learning settings are the same for your whole account, and the page says so.

### Minimap button

Left-click opens the settings. Right-click gives you a short menu: turn the addon on or off, lock the window,
start test or sim mode, show the window, open your notifications, or pick your floating buttons.

Test mode fills the window with made-up ads, with every button working. Sim mode plays a
made-up trade channel step by step. Your own ads and rules come back when you turn it off, and nothing you changed there is kept.

## How Chat Sorter works

It reads trade, services, group finder, general and player-made channels, plus say and yell, and compares each
message with a list of rules. A rule gives a message one
or more tags, like Summons or Goods, and the tags decide whether it stays in your chat.

What your other addons print goes to the board as well, whichever chat window it was printed in. Answers to a command you typed stay in chat, and so does any line
it can't trace to an addon.

Your own messages always stay in your chat, and so do those from friends, your guild and your group unless you say otherwise. If something goes
wrong while a message is being checked, it stays too.

Whispers are left alone. Chat Sorter never reads them, and there's no setting that makes it.

## FAQ

| Question | Answer |
| -------- | ------ |
| Why is the window empty? | No ads have come in yet, or your filters leave none. Press **Clear**. An ad is dropped a day after it was last seen, unless you change that under **General → Ads**. |
| Where did my other addons' messages go? | To the board, under the Addons tag. To keep one addon's in chat, set it to Show under **Other addons** on the **Tags** tab. |
| Where are the gold sellers? | Blocked ads only show when you click their tag. |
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
| 0.1.0 | Unreleased | - In development: ads are taken out of chat and listed in a window; a rule editor with import and export; suggested rules; tags with a chat setting each, and a mute list; notifications; a floating ring, ticker and tag stack; settings, commands, minimap button and skins |

## Credits

- Icons from [Open Iconic](https://github.com/iconic/open-iconic) by Waybury, MIT license.
- Funnel icon by Delapouite, from [Game-icons.net](https://game-icons.net), [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). Rasterized, its background removed and recolored white.
