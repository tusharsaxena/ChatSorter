# Smoke tests — Ka0s Chat Sorter

The in-client checks the headless suite cannot make. Run them on a clean `/reload`, with debug logging off
unless a check says to turn it on (`/cs debug on`). Record each result on its `Result:` line with the date,
the client build and pass or fail (and what was seen when it failed). IDs are `<THEME>-<n>`: a new check
takes the next free number in its theme, and a retired number is never reused. These checks are the owner's
to run; an agent never marks one passed.

Each check names its client after its title. `Client: both.` means run it on Retail and on WoW Forever and
record each on its own `Result:` line.

## Index

| ID range | Theme | What it covers |
|---|---|---|
| INSTALL-1..4 | [Install](#install) | Load, reload, the logo, the first-run skin picker and message |
| SLASH-1..5 | [Slash](#slash) | `/cs` and `/chatsorter`, the claim on `/cs`, the game's own commands, `/cs probe`, the commands for ads |
| PANEL-1..10 | [Settings panel](#settings-panel) | The pages, Master controls, Reset all settings, the key binding, and what each new setting does |
| WIN-1..5 | [Window](#window) | Opening, moving, folding, the lock, Escape, the smallest size in several skins. WIN-4 is retired |
| BOARD-1..13 | [Board](#board) | The ads: finding, sorting, reading them, and what can be done with one |
| RULES-1..14 | [Rules tab](#rules-tab) | Changing, switching, testing and removing rules, the More menu, word lists, import and export, rules for other addons, a price in a rule |
| SHARE-1..2 | [Import](#import) | Unsaved changes to a rule that an import changes, and a long string |
| SIDE-1..3 | [Offer or wanted](#offer-or-wanted) | The side of an ad, a rule that asks for one, the lists of opening words |
| DEF-1..2 | [Offer or wanted](#offer-or-wanted) | The shipped rules in a busy channel on WoW Forever |
| SUGGEST-1..4 | [Suggestions](#suggestions) | The suggestions page and its four answers |
| TAGS-1..9 | [Tags and Muted tabs](#tags-and-muted-tabs) | What chat does with each tag and each other addon, changing and removing tags, a name that is not saved yet, the languages, muted players |
| MENU-1..6 | [Chat menu](#chat-menu) | Filter and Mute on a right-click on a name in chat, and the game's own entries beside them |
| LISTEN-1..7 | [Listening](#listening) | Ads out of chat, several windows, off and on, whispers, instances, messages in another script |
| ADDON-1..9 | [Addon lines](#addon-lines) | What other addons print: on the board and out of every chat window but for errors, never a player's line, whispers, guild chat, a dungeon, `/cs` beside CombatStatus |
| LEARN-1 | [Learning](#learning) | It counts and stays quiet |
| STATE-1..6 | [State](#state) | Off and on again, test mode and its ads, sim mode and combat |
| NOTIFY-1..7 | [Notifications](#notifications) | The dots, the list, the toast and its wait, the broker |
| FLOAT-1..16 | [Floating buttons](#floating-buttons) | The ring, the ticker, the bar they make, the list and the tag stack: clicks, colors and sizes, dragging, combat and instances, the settings, the login |
| BROKER-1..5 | [Broker](#broker) | What is new on a bar such as Titan Panel: the title, the clicks and the list, off and combat |
| LAUNCH-1 | [Launcher](#launcher) | The minimap button and its menu |
| SKIN-1 | [Skin](#skin) | The skin on the window, the settings and the debug console |
| DIAG-1..2 | [Diagnostics](#diagnostics) | The report, how long the window takes |
| DEGRADED-1 | [Degraded](#degraded) | An install without LibKa0s |
| LOC-1 | [Non-English client](#non-english-client) | What a deDE or frFR client changes |

## Install

**INSTALL-1. Load and reload.** Client: both. Log in with only Chat Sorter and a bug catcher enabled, then
`/reload` → no Lua error either time; the AddOns list shows **Ka0s Chat Sorter**, version 0.1.0, not marked out of
date, with the shield logo. The minimap button shows the same shield.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**INSTALL-2. The first-run skin picker.** Client: both. On a profile that never ran the addon, log in → the skin
picker opens, with the window behind it. Close it and `/reload` → it does not open again.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**INSTALL-3. The first message.** Client: both. After closing the skin picker of INSTALL-2 → a message a little above the middle of the screen says
ads now go to the board, and with them messages in another script and what your other addons print, nothing cut off, with **Open board** and **Keep ads in chat**. `/reload` without answering → it comes again. Press **Open
board** → it goes and the board opens. `/reload` → it does not come again, on another character either.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**INSTALL-4. Keep ads in chat.** Client: both. On a second account, or with `ChatSorterDB` moved away, enter combat while the message is up → it goes,
and comes back after. Press **Keep ads in chat** → chat shows ads again, one line says how to change it, Pause hiding is ticked in the settings, and ads still
come in on the board.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

## Slash

**SLASH-1. The two commands.** Client: both. Type `/cs help`, then `/chatsorter help` → the same list, each line
starting with a cyan `[CS]`. Type `/cs` alone → the settings open.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**SLASH-2. `/cs` with CombatStatus loaded.** Client: both. Enable CombatStatus too, log in and type `/cs` as the
very first command → Chat Sorter's settings open. Type `/cs` again, then `/reload` and `/cs` → the same.
`/combatstatus` still opens CombatStatus.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**SLASH-3. The game's own commands.** Client: both. After a login with Chat Sorter enabled, use a macro with
`/target` and `/cast`, in and out of combat, and type `/dance` → each works, and no "action blocked" message
appears.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**SLASH-4. The probe.** Client: both. Follow the steps at the top of [retail-probes.md](retail-probes.md) or
[forever-probes.md](forever-probes.md) → every step says it is saved and what to type next, with no Lua error.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**SLASH-5. The commands for ads.** Client: both. `/cs pause` → ads and addon messages show in chat and the board's footer says hiding is paused; again → they are hidden.
`/cs mute` and a name → that player is on the Muted tab. `/cs try` and a message with a linked item → the Rules tab opens with that message, and the link as you put it
in. `/cs learn` twice → off, then on.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

## Settings panel

**PANEL-1. The pages.** Client: both. Open the settings → under Ka0s Chat Sorter: General, Chat,
Notifications, Floating buttons, Profiles, in that order. Open each of the middle three and every tab → no text cut off or on top of
another, and the first line says whether the settings go with your profile or are account-wide.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**PANEL-2. Master controls.** Client: both. General → Master controls has Enable, Master scale, Master opacity,
Lock frame, Minimap button, Test mode, Sim mode, Debug console, Reset position and Reset all settings, and no
General visibility. The tabs are Master controls, Ads, Window, Skin and Keybindings.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**PANEL-3. Reset all settings.** Client: both. Set Master scale to 1.5, press Reset all settings and confirm → it
reads 1 again and the window is back to its size.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**PANEL-4. The key binding.** Client: both. General → Keybindings: set a key for Toggle Chat Sorter window, press
it → the window opens; press it again → it closes. Options → Keybindings lists it under **Ka0s Chat Sorter**. `/cs
disable`, press the key → one line saying the addon is off.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**PANEL-5. Watched chat.** Client: both. Chat → Watched chat: untick Trade → an ad said there shows in chat and is not on the board; tick it → it is
again. The same for Say.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**PANEL-6. A channel by name.** Client: both. In a channel you made, open Chat → Watched chat → it is listed under Channels by name, ticked. Untick it → an ad said there
stays in chat. Tick it → it goes to the board. Remove → it goes by Player channels, and is still listed. Type the name of a channel you are not in and press Enter → it is
listed, not ticked. Type `two words` → a line says that is no channel's name.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**PANEL-7. Never hidden.** Client: both. With a friend or guild member saying an ad in trade: it shows in chat. Untick Friends or Guild members → the next one
is hidden. Your own ad always shows.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**PANEL-8. Keeping ads.** Client: both. General → Ads: Keep ads for is 1 hour, and the board's footer says so. Set it to 1 day, wait until an ad is over an hour old, set 1 hour again → ads older than that leave the board at once. Set This
session only, `/reload` → the board is empty.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**PANEL-9. Notifications.** Client: both. Untick Show things you want → its color, the message and the sound are gray and no gold dot comes. Pick another
color → the dot takes it at once. In General → Ads each button opens its tab of the window. Chat → Defaults asks before it does anything.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**PANEL-10. The box that adds a channel.** Client: both. Chat → Watched chat: the box under Channels by name looks like any other box of the settings, with no word in it. Type a name you are not in and
press Enter → it is in the list, and the box is empty. Type `two words` and press Enter → a line says that is no channel's name. In combat the page is covered, and takes nothing.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

## Window

**WIN-1. Open and close.** Client: both. `/cs toggle` → a window titled Chat Sorter with lock, minimize, settings
and close marks, and a Board tab. With no ads yet, a line in the list says so. It closes with the X, with Escape and with `/cs
toggle`, and opens in combat too.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**WIN-2. Move, size and fold.** Client: both. Drag it by the title bar, size it by the corner, minimize it to its
title bar and expand it, then `/reload` and open it → place, size and fold are as they were.
Hold the title bar, move the window and press its key binding, let go, and open it again → it stands where it was let go and does not follow the mouse.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**WIN-3. The lock.** Client: both. Press the lock mark → the window no longer moves, the corner grip is gone, and
Lock frame is ticked in the settings. Press it again → both are back.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**WIN-5. The smallest window, in several skins.** Client: both. Make the window as small as it goes. In at least three skins, a light one among them if there is one, and EllesmereUI's look if you have it, look at: the
Tags tab's three views; the Rules tab with a rule for other addons open that names four addons and has a dozen words, and a line in the box under it; the board with an addon's line picked → nothing is cut off or on top of
anything else, *addons* stands clear of the names in the list of rules, the slider and the switches are easy to see, and every word reads well.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

## Board

Stand in a city with trade chat on and wait for a dozen ads.

**BOARD-1. The board.** Client: both. All and the tags are at the left with how many ads each has, the ads in the middle with player,
side, message, tags, price, how often it was said under #, and age, and a click on one shows all of it at the right. Icons such as a star or a skull show as pictures.
Make the window narrow → the tags leave the table, then the side, and nothing overlaps.
Type `/reload`, open the board and click a long ad first → the box at the right has all of its text at once. Give an ad a tag with a name of 28 letters → the name ends in dots inside its place, in the table and at the right.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**BOARD-2. Finding.** Client: both. Type part of a word or a player's name → the list follows. Click a tag, then another → only the second one's ads.
Set Seen and Channel → their buttons light up. Clear → everything is back.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**BOARD-3. Sorting.** Client: both. Click each column header → the list is in that order with an arrow at the header, and a second click
turns it round. Ads without a price stay last.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**BOARD-4. The list holds still.** Client: both. Rest the mouse on the list while ads come in → no row moves, and a button at the bottom
says how many are new. Click it, or move the mouse off the list → they are in.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**BOARD-5. Links.** Client: both. Find an ad with an item link. Point at the link in the message at the right → its tooltip. Click it → the
item window; Shift-click with the chat box open → the link is in the chat box.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**BOARD-6. Whisper, Invite, Better Who.** Client: both. Whisper → the chat box opens with the name and nothing is sent. Invite → the game says
it invited the player. With Better Who loaded there is a button for it, and it shows the player's card; with Better Who off there is
none. A right-click on a row has the same.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**BOARD-7. Change tags and Mute.** Client: both. Change an ad's tags → it moves to them, and still has them when the same ad comes again. Mute
a player for this session → their ads leave the board and stay out of chat. After a `/reload` they are back.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**BOARD-8. An addon's line.** Client: both. Click a row that another addon printed → its name stands where the player's would, and Test and
Change tags are the only buttons.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**BOARD-9. All, and one tag.** Client: both. Open the window after a `/reload` → All is picked, on top. Click a tag → it alone is picked, and the list has as many
ads as the number beside it said. Click All → everything is back but blocked ads. Click Junk → those, and no others.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**BOARD-10. Offers and Wanted.** Client: both. Press Offers beside the search → only rows that say Offer, and the numbers at the left go down with them. Press Wanted → the
other side. Type in the search → the numbers follow. Offer and Wanted are filled chips, green and blue, in the list and at the right, and read well, also under another skin and on the row that is picked. Both → ads
with neither side are back.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**BOARD-11. Tooltips at the edges.** Client: both. Put the window against the left edge of the screen, then the right, the top and the bottom. Each time point at an item link in the message at the right, at a mark in the title
bar and at a button → every tooltip is beside or above what you point at, whole on the screen, and never under the pointer.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**BOARD-12. Class colors.** Client: both. With new ads on the board, look at the players' names there, in the open ad at the right, on the ticker, on its card, and on the ring's list
→ each is in the color of its class, the same as in chat. Log out and in → the ads that are left keep their colors. Mute one → the name on the Muted tab has the color too. Switch the skin → the
colors stay. Test mode → the made-up players have class colors.

- Result (Retail): Pass, 2027-01-01, the owner's sign-off
- Result (WoW Forever): Pass, 2027-01-01, the owner's sign-off

**BOARD-13. Unfiltered.** Client: both. Stand in a city with the board open → Unfiltered is below All with a gray square and its number, and a line under it parts the two from the tags. Plain talk from Trade, General, say
and yell stays in chat and its number goes up, and All's does not. Click Unfiltered → the talk is listed, with an Unfiltered chip. Right-click one and give it a tag → it goes to that tag; take the tag off again → it is back. Whisper
somebody → the whisper is nowhere on the board. The ring, the ticker and the bar entry do not count the talk.

- Result (Retail): Pass, 2027-01-01, the owner's sign-off
- Result (WoW Forever): Pass, 2027-01-01, the owner's sign-off

## Rules tab

**RULES-1. Changing a rule.** Client: both. Open the Rules tab → a line for each rule with a colored square and a name, and the open rule as a sentence that reads well from top to
bottom. Add a word with Enter and take one out with its cross → Save and Undo appear under the sentence, the line says not saved, and chat goes on as before. Save → an ad with the new word
leaves chat, and both buttons are gone. Type a word in + word without Enter and click another rule → the box is empty.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**RULES-2. The squares.** Client: both. Click a rule's square → it is empty and the rule is off at once, while the rule that was open stays open. Click again → on. The square is easy to
hit, and clicking the name never switches anything. The footer counts along.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**RULES-3. More.** Client: both. Press More → the menu opens under the button, on the screen. Point at Use a word list, Only in some channels and Put back → each opens a second menu beside it, and ticks stay
open for the next one. Rename → the name is a box with the cursor in it. Pick a channel → a line *but only in* appears in the sentence.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**RULES-4. Text that is not finished.** Client: both. More, Edit as text, type `wts "` → a line says what is wrong, what you typed stays as it is, and Save is gray. Undo → the rule as it was.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**RULES-5. Regex.** Client: both. More, Edit as regex on a rule with two rows → a pattern, with each `|` shown once. Edit as words → the words are back. Edit as regex again, add a tag, and Edit as words → the tag is still there, and the rule says it is not saved. Undo. Type `(a+)+b` in a new rule, give it a tag, save, and let someone
say a long row of the letter a and then b three times → its line says stopped, and the game does not stutter.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**RULES-6. Long rules.** Client: both. Give a rule more words than fit, then make the window as small as it goes → the words go over more lines, the sentence scrolls, and the
buttons and the message box stay at the bottom. With a short rule they stand right under it. Paste a line longer than the text box → it wraps, and the box follows the cursor.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**RULES-7. Trying a message.** Client: both. Type a message in the box under a rule → one line says whether this rule catches it. What all rules say → what chat does and every rule that matches, with
their words. On the board press Test beside an ad with an item link → the Rules tab opens with the message, the link drawn as in chat, and those lines open.
Remove a rule that came with the addon and leave its page open, then type `/cs try WTS boost` → a rule with the answer under it.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**RULES-8. Word lists.** Client: both. More, Word lists → the lists at the left. Open one, add a word and save → the rules that use the list find it. Back to the rules, point at a list word in a sentence → its
words in a tooltip.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**RULES-9. Removing and putting back.** Client: both. More, Remove rule on one that came with the addon → its line goes, and Put it back returns it. Remove it again, open another rule, then More, Put back → it is
back and open. Change one and pick Reset to default → a question, then the rule as it came. Remove one of your own → a question first.
Change the rule Enchanting and save, remove it, and with the question open pick More, Word lists, then Yes → the rule is gone and the list enchanting is as it was.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**RULES-10. Export and import.** Client: both. Make a rule, More, Export rules, click the text, Ctrl+A and Ctrl+C. On another character with its own rules, or after removing the rule, More, Import rules and Ctrl+V → what
will change is listed and nothing has changed yet. Take it over → it is there. Take a letter out of the string and paste it → a sentence, and nothing changes.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**RULES-11. Look at, and the addon menu.** Client: both. Press + New rule → *Look at* is the first line, with Players picked. Set Only offers, then press Other addons → the side is gone, *from* says Any addon and the first row of
words Any words, and More has neither Only in some channels nor Alert me. Press Any addon → a menu with Any addon and your addons by name, whole on the screen, in menus of twenty when there are more. Tick two → the menu
stays open, and both stand after *from*; a cross takes one off. Press Players → Only offers is back; Other addons → the addon is. Add a tag and Save → the rule has *addons* at the end of its line. Press Players
on it → a line says it needs a word before it can be saved. Undo.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**RULES-12. Test and Make a rule on an addon's line.** Client: both. On the board right-click a line that an addon printed → Test, Make a rule and Change tags, and nothing to whisper, invite or mute. Test → the Rules tab with the
line in the box and a rule for addons open; under the box what chat does and the rules that match, *Everything addons print* as one that matches every line. Go back and press Make a rule → a new rule, not saved, that looks at Other
addons, from that addon, with a few of the line's words, never the addon's own name, and no tag. Give it a tag that is set to Show and save → the next such line stays in chat and is on the board.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**RULES-13. A price in a rule.** Client: both. New rule with one word, More, Add a row, then More, Use a word list and tick `price` for the second row → `{price}` stands in the row in the color of a list,
and its tooltip says any price. Try the word alone in the box under the rule → not caught. Try it with `5g`, `50 silver` and `2g 50s` → caught each time. More, Edit as regex → a sentence says why it stays words.
More, Word lists, + New list, and call it `Price` → a sentence says that a list cannot have this name, and Save does not save it.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**RULES-14. A new tag from the menu, and the suggestions' line.** Client: both. Open a rule, press Change beside its tags, then + New tag → the game asks for a name, with the keys already in the box. Accept it empty → it
stays open. Type one and press Enter → the tag is ticked for the rule, and is on the Tags tab and the board. On the board do the same under Change tags, from the button and from the right-click menu → the ad
has the tag. Escape → nothing is made. With a suggestion waiting → its line on the Rules tab is green with dark words, readable in every skin, brighter under the mouse, and outlined
like any picked button while its page is open.

- Result (Retail): Pass, 2027-01-02, the owner's sign-off
- Result (WoW Forever): Pass, 2027-01-02, the owner's sign-off

## Import

**SHARE-1. Unsaved changes.** Client: both. Make a rule, More, Export rules and copy the string. Change a word of that rule and save it, then add another word and do not save. More, Import rules and
Ctrl+V → the line over the list says you have unsaved changes to 1 of these, and the rule's line says so too. Both can be read in full. Take it over and open the rule → it is as in the string, and nothing is unsaved.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**SHARE-2. A long string.** Client: both. Export everything you have, with the chat settings, and take it over on a character of another account, or here after removing some of your own rules → the game does not
stand still for more than a moment, neither when it is pasted nor when it is taken over nor at the next message, and every rule, tag and list is there. Import it once more → *You have all of this already.*

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

## Offer or wanted

**SIDE-1. The side of an ad.** Client: both. In a busy city click ten ads on the board that begin with WTS, WTB, LFM, LFG or LF → **Side** at the right says Offer for one that has
something to give, a group with room among them, Wanted for one that looks for it, and not clear when the words show neither. Note any that is wrong.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**SIDE-2. A rule for one side.** Client: both. Open the Goods rule on the Rules tab and press Only wanted → under More, Edit as text ends in `=wanted`. Save → the next WTB leaves chat and
a new WTS stays. Press Offer or wanted and Save → both leave chat again.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**SIDE-3. The opening words.** Client: both. Under More, Word lists open `offers` and `wanted` → each says what its words do. The three buttons in a
rule and those sentences fit, also with the window as small as it goes.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**DEF-1. The shipped rules in a busy channel.** Client: WoW Forever. With no changes to the rules, stand in a capital for half an hour with Trade, General and
LookingForGroup joined, then read the board → each ad is under the tag you would give it, and a summon for sale is under Summons alone, not under Goods. No ordinary
talk is on it. Any that is: note the words, not the player.

- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**DEF-2. What stays in chat.** Client: WoW Forever. In that half hour read chat → what is left is talk, groups shown once, and few ads.

- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

## Suggestions

**SUGGEST-1. They turn up.** Client: both. Play in a busy city for an hour, then open the Rules tab → a line at the top says how many suggestions there are, or there is no line and More, Suggestions says there is nothing yet. Click it. Each card
shows its words, a tag, some messages and four buttons, nothing over anything else, also with the window as small as it goes.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**SUGGEST-2. Add rule.** Client: both. Press Add rule → the card goes, the number falls or the line goes with the page, the rule is in the list, and the next such message is on the board and not in chat.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**SUGGEST-3. Edit first.** Client: both. Press Edit first → the rule as a sentence, marked not saved, and chat as before. Click the line at the top → the card says Go on editing. Press it, take a word out and Save →
the rule is in the list and the card is gone.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**SUGGEST-4. Not now and Never.** Client: both. Press Not now on one and Never on another → both go. Press Never at the top → the second is listed. Allow again → it leaves the list.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

## Tags and Muted tabs

**TAGS-1. The table.** Client: both. Open the Tags tab, also with the window as small as it goes → each tag with its color, four settings, its alert and its number, nothing over anything
else. Set Goods to Show → the next new ad stays in chat and is on the board. Set it to Block → its ads leave the board until you click that tag there. The Alert of Addons, Addon errors and
Addon startup is gray, and the mouse on it says why.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**TAGS-2. Per profile.** Client: both. Change a setting, then switch to another profile in the settings → the setting is as it came, and the tags are the same.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**TAGS-3. A tag of your own.** Client: both. Press + New tag, type a name over the marked one and press Enter → it is in the table. Change color, drag in the picker → the
tag follows. Press Cancel there → the old color. Move it up and down → the board's left side is in the same order.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**TAGS-4. Removing.** Client: both. Remove a tag that one rule gives alone → a question that says one rule is switched off. Yes → the tag is gone from the board and its ads, and the rule is dimmed on the Rules
tab. Put it back → the rule works again. Do it once more with a word added to that rule and not saved → its square is empty too, and a press on it opens the rule and says that its tag was removed.
Remove one of your own → it is gone.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**TAGS-5. Other addons.** Client: both. Press Other addons → the addons that have printed something, and a sentence that says the rules for other addons decide. Set one to Show → what it prints next stays in
chat, and is on the board. `/reload` → it is still on Show. Set the tag Addons to Block → its lines leave chat all the same. Set the tag back to Hide.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**TAGS-6. Muted.** Client: both. Mute someone from the board, then open the Muted tab → the name, and the number goes up by itself while they talk. Set This session and `/reload` → the name is gone. Type a
name and press Enter → it is there with Always. Unmute → their ads are back on the board. On a character of another realm the
player is listed with the realm, and Unmute there works too. Pick This session beside the box, type `/cs mute Samplename`, then `/reload` → Samplename is still there, with Always.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**TAGS-8. A name is saved on Enter or Save.** Client: both. On the Tags tab, open a tag → its name with a check mark and Saved in the right end of the box. Type another name → the edge turns
orange and the button says Save. Click elsewhere, open another tag and come back, close the window and open it again, turn test mode on and off → the text is still there, still orange, never on another tag, and
the table shows the old name. Press Save → a green edge for two seconds, Saved, and the table has the new name. Type another and press Enter → the same. Type again and press Escape → the saved name is back. The text is never under the button.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**TAGS-9. A name that is refused.** Client: both. Type the name of another tag and press Enter → the text stays, orange, and a line says there is a tag with that name already. The same with only spaces: it says to give
it a name first. Press Escape → the saved name is back and the line is gone.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**TAGS-7. Languages.** Client: both. Press Languages → a sentence with the tag's name, a slider at 50% and four scripts, each with a switch and its number of ads. All are on, but for the one of the game's own language. Drag the
slider → it goes in steps of 5 from 10% to 100%, and the number beside it follows. Switch all four off → the sentence says that no message gets the tag. `/reload` → all is as you left it. Remove the tag Other languages →
the sentence says the check is off; put it back. Chat → Defaults in the settings → 50%, and the switches as they came.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

## Chat menu

**MENU-1. The menu and the game's own entries.** Client: both. Right-click a player's name in Trade → the game's entries, then a line, the title Chat Sorter, Filter and Mute. In that same menu, with only
Chat Sorter and a bug catcher on, try Whisper, Invite, Copy Character Name and Report (cancel the report) → each does what it always did, with no "action blocked" message and no Lua error. With other addons that add
entries, ours are at the end or near it.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**MENU-2. Filter.** Client: both. Pick Filter on an ad with an item link → the window opens on the Rules tab with a new rule named after the ad's words; the message is in the try-box with its link, and the answer
under it says the rule catches it. An ad that is on the board already shows which rule has it. Nothing is hidden and no rule is in the list as saved before Save. Pick Filter on small talk → the page says the rule has no tag.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**MENU-3. Mute.** Client: both. Pick Mute → the Muted tab with the name in the box, with the realm on Retail. Leave it → they still talk. Press Mute → their messages stop. Right-click an older line of theirs → Unmute, which works at once. This
session, Mute and `/reload` → they are off the list.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**MENU-4. Whispers.** Client: both. Right-click the name in a whisper, sent and received, and in a Battle.net whisper → Mute and no Filter. The game's own entries there still work.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**MENU-5. Where it is not.** Client: both. Your own name in chat, a unit frame, the friends list and the who list → no Chat Sorter entries. Chat page → untick Show Filter and Mute in the chat menu → none in chat either; tick
it → they are back without a reload.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**MENU-6. A draft stays, and combat.** Client: both. Start a rule and leave it unsaved, then Filter on a message → a second new rule opens, and the first is still in the list as you left it. In combat, right-click a name →
Filter and Mute open the window as they do outside it.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

## Listening

**LISTEN-1. Ads go, talk stays.** Client: both. Stand in a city with trade chat on. A line with `wts` or `wtb` in it does not show in
chat, and ordinary talk does. Say `wts sample gem` yourself → your own line shows. `/cs diagnostics` → under board the
number of rows grows.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**LISTEN-2. Several windows.** Client: both. Show the trade channel in two chat windows → an ad is missing from both, and no
line shows twice.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**LISTEN-3. Off and on.** Client: both. `/cs disable` → ads show in chat again at once. `/cs enable` → they are gone again.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**LISTEN-4. Whispers and replies.** Client: both. With the addon on for a while, whisper someone, get an answer and reply with the
reply key, in and out of combat → everything arrives and shows, with no Lua error and no blocked action.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**LISTEN-5. In an instance.** Client: both. Enter a dungeon and talk in say and party chat → every line shows and there is no Lua error.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**LISTEN-6. Talk stays, sold runs go.** Client: Retail. From another account or a friend, or typed under the rule with `/cs try`: "thanks for buying lunch" and "looking for the raid entrance" → no rule matches. "LFM +10 key, need a tank"
→ Mythic+, shown once. "WTS heroic raid" → Boosts, and hidden.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off

**LISTEN-7. Another script.** Client: both. Have another account that is no friend, guild or group member say `Продам ткань, дешево` in Trade, or wait for a message in Cyrillic, Chinese, Korean or Japanese → it is not in chat. On
the board it is under Other languages once you click that tag, not under All, and the ring does not count it. Say it yourself → your line shows. `/cs try` with it → the answer names the language filter. `/cs try` with an
English ad that has one Cyrillic letter in it → the filter is not named. Set the tag to Show → the next one stays in chat. Set it back to Block and switch the script off under Languages → that has the next one stay too.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

## Addon lines

**ADDON-1. They go to the board.** Client: both. Log in with your usual addons → what they print after Chat Sorter has started is not in chat, or goes with the next line of chat
where EllesmereUI draws it, and there is no Lua error. The board lists it under Addons, a line that says loaded or names a version under Addon startup too, and a blue dot on the minimap button counts
what left chat. A line that looks like an error stays in chat: it is on the board under Addon errors as well, and a red dot counts it. One that
only says something is out of date stays in chat and is under Addon errors too, with no red dot. No other line stays. `/cs diagnostics` → under addon lines, hiding switched on is true, commands
heard is true, and filed and taken out are above zero. Several messages of one addon that differ in a name or a number each have a line on the board.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**ADDON-2. Chat is untouched.** Client: both. Whisper someone and get an answer, talk in guild and party, loot something, type `/played` → every line
shows, and filed under addon lines in `/cs diagnostics` did not grow because of them.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**ADDON-3. Answers to a command.** Client: both. Note the filed number in `/cs diagnostics`, type another addon's help command, and look again → the help
is in chat and the number is the same.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**ADDON-4. A new window.** Client: both. Right-click a chat tab, Create New Window, and give it a name → `/cs diagnostics` says one more window is heard. Tick System or another kind of chat for it, and have an addon
print into it (or show Trade there and wait for an ad) → it goes from that window as from the main one. Close the window, create it again, and `/cs diagnostics` → the number is the same as before. No Lua error.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**ADDON-5. A whisper and its reply.** Client: both. With addons printing now and then, whisper someone, get an answer, and reply with the reply key, in and out of
combat → every line shows, in order, with no Lua error and no blocked action. Right-click the name, pop the conversation out into its own window, and go on there → the old lines are copied over and the new ones show.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**ADDON-6. Guild chat.** Client: both. Talk in guild chat and have someone answer, with the guild's message of the day at login → all of it shows, and none of it is on the board.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**ADDON-7. A dungeon.** Client: both. Run a dungeon with your usual addons, a boss included → party, say, loot and boss lines all show, there is no Lua error, and `/cs diagnostics` afterwards says left by an
error is 0.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**ADDON-8. `/cs` beside CombatStatus.** Client: Retail. With CombatStatus enabled, log in and type `/cs help` → Chat Sorter's list, all of it in chat. Type `/combatstatus` → what it answers is in chat
too, and is not on the board.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off

**ADDON-9. Before the login.** Client: both. Have addons that say they are loaded, one whose folder name comes before ChatSorter in the alphabet and one after, and `/reload` → neither line
stays in chat, both are on the board under Addon startup, or under Addons where the line says nothing of the kind, and the game's own lines at the login are all there.

- Result (Retail): Pass, 2027-01-01, the owner's sign-off
- Result (WoW Forever): Pass, 2027-01-01, the owner's sign-off

## Learning

**LEARN-1. It counts and stays quiet.** Client: both. Stand in a busy city for ten minutes → chat runs as smoothly as before and there is no
Lua error. `/cs diagnostics` → under learning, messages held and phrases are above zero. `/reload` → the phrases are still
there and messages held starts again from zero.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

## State

**STATE-1. Off and on again.** Client: both. `/cs disable` with the window open → it closes; `/cs test` → one line
saying the addon is off and how to turn it on. `/cs enable`, then `/cs test` → the window opens under the test
strip.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**STATE-2. Test mode and combat.** Client: both. Turn test mode on and enter combat → the window it opened closes
and the Test mode checkbox is unticked afterwards. In combat, `/cs test` → "Test mode cannot start in combat."

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**STATE-3. Sim mode.** Client: both. `/cs sim` → the sim panel opens. Start **The empty window** → the window
shows under the cyan sim strip with no ads. Stop it → the strip goes, and the window too if the simulation opened it. Start it
again and enter combat → it stops.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**STATE-4. Test mode's ads.** Client: both. With some ads of your own on the board and an unsaved new rule on the Rules tab, `/cs test` → the board shows made-up ads, and a toast that
begins with `TEST:`. A click on Other languages lists one in Russian, and Addons has three lines, one of them under Addon errors and one under Addon startup. The Rules tab has a line for one suggestion, a rule that is off, one that is not saved, and a message the open rule catches. Mute one of the players, change a tag's chat setting on the Tags tab, remove a tag, add the suggested rule. Whisper, Invite and Better Who
on an ad each print one line that the player is made up, and nothing opens. `/cs test` again → your own ads, tags, mutes and the unsaved rule are as they were, also after a `/reload`.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**STATE-5. Real chat during test mode.** Client: both. In a city, with test mode on, watch trade for a few minutes → real ads still leave chat and do not show on the
made-up board. Turn test mode off → they are on your board.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**STATE-6. The busy trade channel.** Client: both. `/cs sim`, start **A busy trade channel** and let it run → ten steps, each with how many lines were said and how many
hidden; the ads come onto the board, the *An ad you asked for* step shows a toast that begins with `SIM:`, the addon's step a red dot and a blue one, and the last one opens the Suggestions page with one card.
None of the ads appears in your chat window; only the simulator's own step lines do. Stop it → your own board and rules are back.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

## Notifications

**NOTIFY-1. The dots.** Client: both. Tags tab → set Alert to On for a tag whose ads come often, and wait for one → a gold dot with a 1 sits
on the right of the minimap button's rim, readable and not over the shield. Drag the button around the minimap → the dot goes with it.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**NOTIFY-2. The button is as it was.** Client: both. With a dot on it, left-click, right-click, drag and hover the button beside the dot →
each does what it did before. Untick Minimap button in the settings → the dot goes too; tick it → both are back.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**NOTIFY-3. The list.** Client: both. Click the dot → a small list opens beside the button, on the screen, and the dot goes. `/cs alerts`
and Notifications in the right-click menu open the same. It closes at a press anywhere else and at Escape, and the press still does what it hits.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**NOTIFY-4. Where a line leads.** Client: both. In the list, click an ad → the board opens with that ad picked and in view, also with a
filter on before. Wait for a suggestion, then click its green dot and its line → the Suggestions page opens. **Clear all** empties the list.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**NOTIFY-5. The toast.** Client: both. When an ad with an alert comes in → a message shows at the top of the screen with the tag's name in
its color, the player and the ad, **Whisper** and **Open board**, nothing cut off. Each button does what it says. The same ad again within half an hour shows nothing.
Mute the player on the board while the message is up → it goes at once.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**NOTIFY-6. The wait.** Client: both. Enter combat, and have such an ad come in → the dot shows and no toast; leave combat → the toast
shows. The same in and out of an instance.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**NOTIFY-7. A rule's alert.** Client: both. Rules tab → open a rule and pick Alert me under More → it is ticked at once without Save, and an ad it
matches raises the gold dot. A new rule's Alert me is gray until it is saved.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

## Floating buttons

**FLOAT-1. The ring.** Client: both. Stand in a city with the window closed → the ring is over the chat window at the lower left: a funnel in the
skin's accent color on a round ground, sharp and not cut off, sitting a little low. As ads come in, colored parts fill the ring clockwise from the top
with no gap and no seam between them, the number at the lower right goes up, and a ring in the tag's color goes outward. An ad said again adds nothing
to the number.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**FLOAT-2. The ring's list.** Client: both. Hold the mouse on the ring → a list opens beside it: a title, a chip with a number for each tag with new ads,
busiest first, and under them up to ten of the latest ads, newest first, each with its tag's color, the player and how long ago, in plain words with no
codes and no cut-off frame. Move slowly from the ring onto the list → it stays, and the line under the mouse lights up. Move away → it goes a moment later.
Click a chip → the board opens on that tag, and only that tag's number goes. Click an ad → the board opens at that ad. Near the bottom edge of the
screen the list opens upward. Rest the mouse on the list while ads come in → no line and no chip moves, and what came is there once you go back to the ring. Rest it on an alert dot of the ring → the list
stays open.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**FLOAT-3. Clicks on the ring.** Client: both. Left-click → the board opens, the number goes and the ring has no colored part. Left-click again → the window closes. Right-click →
the minimap button's menu opens at the pointer; Floating buttons there opens three switches, each of which works at once.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**FLOAT-4. The ticker by itself.** Client: both. Untick Join the ring and the ticker in the settings and leave the board closed → the ticker shows the latest ad on one line, with a flash in its tag's color, the
player's name in front and how many are new at the end. A long ad ends in dots inside the frame. Have a friend whisper you a word a rule knows → the
whisper never shows. Click the ticker → the board opens on that ad. Hold the mouse on it → a box in the look of the ring's list opens beside
it with the player, how long ago, the whole ad and its tags, and under a line what a click does; it changes with the next ad and goes with the mouse.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**FLOAT-5. The tag stack.** Client: both. Type `/cs float stack` → a small list shows the tags with new ads, busiest first, each with its number.
Click a tag → the board opens on that tag, its line goes and the others keep their numbers. Click the head → the board opens and the list is empty.
Click a tag again and then All on the open board → every number goes. With new ads of two tags, set one to Block on the Tags tab → it leaves the stack, the ring
and the ticker within a second. Give the other another color → all three take it.
Type `/cs float stack on` twice, then `/cs float stack off` → it is on, still on, then off.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**FLOAT-6. Alert dots.** Client: both. Set an alert on a tag and wait for such an ad → a gold dot with a number shows on the ring and the
minimap button, and with the ring and the ticker apart on the ticker too. Click it on the ring → the notification list opens beside the ring, inside the screen, and the dots go.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**FLOAT-7. Dragging and places.** Client: both. Drag each to another edge of the screen, then `/reload` → each is where you left it. Drag one past the
edge → it stays on the screen whole. Lock the ring in its tab → it does not move and still takes clicks. Change the UI scale and the window's size →
each stays by its edge. Switch the profile → they go to that profile's places. `/cs float reset` → back over the chat window.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**FLOAT-8. Every skin.** Client: both. With all three on, go through every skin in `/cs skin`, and EllesmereUI if you have it, once with the ring and the ticker joined and once apart, and open the ring's list in each → funnel, ground, ring,
borders and words change at once, the funnel is easy to see in each, and they look at home beside the window.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**FLOAT-9. Combat.** Client: both. Enter combat with all three on → no error and no blocked action, nothing waves or flashes, the numbers go on, and a
click still opens the board. Tick Hide in combat for one and fight again → it goes at once and comes back after.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**FLOAT-10. Instances and quiet.** Client: both. Enter a dungeon → all three go; leave → they are back. Untick Hide in instances for one → it stays in
the next. Wait half a minute with no ad → they go fainter; the mouse or an ad brings them back.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**FLOAT-11. The settings.** Client: both. Open Floating buttons in the settings → tabs General, Ring, Ticker, Tag stack and Broker. Change every setting once
→ each does what it says at once. At 60% and at 160% the funnel and the words are sharp. Untick every tag but one → only its ads count. Turn all three
off → nothing is on the screen, and Disable in the menu takes them away too.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**FLOAT-12. Test and sim mode.** Client: both. With the window closed, turn test mode on → the ring is full, the ticker and the stack have made-up
ads, and each has the test strip, the bar one on the ring. Turn it off → the strips and the made-up ads are gone. Run `/cs sim chat` → the ring and the ticker show each
made-up ad under the sim strip.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**FLOAT-13. The bar.** Client: both. With Join the ring and the ticker on, as it comes, and no ad yet → only the ring is there, and a click beside it goes to the game. The
first ad → a line comes out from under the ring with the ad on top and the player's name and the tag under it, with one funnel and one number in all, sharp edges
and no gap at the ring. Drag the bar by the line to the right edge of the screen → the ring is where you left it and the line goes to its left; the same at 160% ring scale and
after a change of the window's size. Click the line → the board opens on that ad; click the ring → the window closes. Set Keep an ad for to 3 seconds → the line goes by
itself and comes back with the next ad, in combat too and with no flash there. Turn Join off → the ticker is back at its own place with its own scale; on again → one bar.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**FLOAT-15. Animations, growth and side.** Client: both. Pick each Animation for a new ad on the Ring, Ticker and Tag stack tabs → it plays once on the button, looks smooth and ends clean, and the next new
ad plays it; none → nothing moves and its three settings are gray. Change the length, the times and the strength → it is slower or faster, plays that often and is brighter or goes further. With ten plays
of three seconds going, enter combat → it stops at once. Set the tag stack's growth direction to up → the head stays where it is and the tags stand over it; drag it, type `/reload`, go back to down → the head is still there. Set Side
of the ticker to left → the bar's line comes out of the ring's left; with the ring at the left edge of the screen → it comes out of the right.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**FLOAT-16. The list's look.** Client: both. Hold the mouse on the ring, and on the bar's entry → a title in the middle of a dark band, as on Character Ledger's list, with how many ads are new at its right; the tags on a band a little lighter than that; then two lines for each ad: the name in its class's color, the tag in its own and the time at the
right, and under them the message. An edge in the tag's color is at the left, every other ad is a little lighter, and the one under the mouse is lit. Nothing overlaps, also at the least and the greatest width, with 15 ads, and under another skin.

- Result (Retail): Pass, 2027-01-01, the owner's sign-off
- Result (WoW Forever): Pass, 2027-01-01, the owner's sign-off

## Broker

These need a bar addon that shows LibDataBroker objects, such as Titan Panel or ElvUI, with **Ka0s Chat Sorter: Ads** turned on in it.

**BROKER-1. The title.** Client: both. Stand in a city with the window closed → the bar shows a funnel, a small gap and `0 new`, and the number goes up with each new ad. Shift-click → the latest ad, with the
player's name in a color of its own and dots where it was cut; again → the tags with new ads, busiest first, each in its color. Set an alert on a tag and wait for such an ad → `1 wanted` follows in its
color. Open the board → `no new tags`, and `0 new` in the first view. Change the letters, the name, the tags and the alerts on the settings' Broker tab → each shows at once.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**BROKER-2. Clicks and the list.** Client: both. Hold the mouse on it → the ring's list opens toward the middle of the screen and stays while you move onto it, with no tooltip over it. Click a tag, then an
ad → the board opens there. Left-click the bar's entry → the board opens; again → the window closes. With the latest ad as the title → the board opens on that ad. Right-click → a menu with all that the title and the list can show, the picked ones ticked and what the view does not use gray.
Pick each in turn → the menu stays open and the title changes on the bar; the list has the width, the ads and the order you picked. The minimap button's menu and the launcher's own entry on the bar are as before.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**BROKER-3. Off, combat and test mode.** Client: both. Turn all three floating buttons off → the title goes on counting. Enter combat and hold the mouse on it → no error and no blocked action. Turn test mode
on → the title starts with TEST; off → the made-up ads are gone from it. Disable the addon → it says `off`, no list opens, a left click opens the settings and a right click the minimap button's menu. Enable
it → the number is back.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**BROKER-4. Closing a menu.** Client: both. Right-click the bar's entry → the menu. Click the game world → it closes. Open it again and click the bar, then a window → it closes each time. Open it, open one of
its submenus and pick an entry → both stay open; click outside → both close. Do the same with *Floating buttons* in the minimap button's menu, and with the menu of an ad on the board.

- Result (Retail): Pass, 2027-01-01, the owner's sign-off
- Result (WoW Forever): Pass, 2027-01-01, the owner's sign-off

**FLOAT-14. After a login, a loading screen and a fight.** Client: both. With all three on, log in, then take a portal or a boat, then fight something → each time they are there as soon as you can
see the world or the fight ends, in their places, and none is seen for a moment in an instance it hides in.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**BROKER-5. Addon messages are seen.** Client: both. With the title on tags and the board closed, `/reload` with addons that print at the login → the title counts the addon messages, without
`no new tags` beside them, and so does the blue dot. Open the board → both counts go. Leave it open while an addon prints → no count. Close it and let one print → it counts again.

- Result (Retail): Pass, 2027-01-01, the owner's sign-off
- Result (WoW Forever): Pass, 2027-01-01, the owner's sign-off

## Launcher

**LAUNCH-1. The minimap button.** Client: both. Left-click → the settings open. Right-click → a menu with Enabled,
Locked, Test mode, Sim mode, Show window, Notifications and Floating buttons, each doing what it says, and the first five ticked while they are on. Untick Minimap
button in the settings → it goes.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

## Skin

**SKIN-1. The skin.** Client: both. `/cs skin`, pick another skin with the window and the debug console open →
both change at once, and with a wide font no word in a rule on the Rules tab is cut off. Untick Ignore settings panel → the settings pages wear it too.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

## Diagnostics

**DIAG-1. The report.** Client: both. `/cs diagnostics` → the debug console opens on a report between a start and
an end marker, with the right client on its `client=` line, and Copy holds all of it.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

**DIAG-2. How long the window takes.** Client: both. `/reload`, `/cs debug on`, wait ten seconds, then open the window, click each tab and fold and unfold it → the console has a `[TIMING]` line for each:
`window (first)`, `tab rules (first)` and so on, and `fold`. Note the numbers of the first ones, and any line that says it is over the budget. `/cs diagnostics` has them again under timing.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

## Degraded

**DEGRADED-1. Without LibKa0s.** Client: both. Rename `libs/LibKa0s` and log in → no Lua error, and `/cs version`
answers after one line saying the library is missing. `/cs show` opens a plain window. Put the folder back.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

## Non-English client

**LOC-1. A deDE or frFR client.** Client: both. Nothing this build does reads a localized game string, and its own
strings are English through `NS.L`. `/reload`, run `/cs help` and `/cs diagnostics` → English text, no Lua error,
and no stray `%s` or `%d`.

- Result (Retail): Pass, 2026-12-31, the owner's sign-off
- Result (WoW Forever): Pass, 2026-12-31, the owner's sign-off

## Pending sign-off

None. On 2027-01-02 the owner signed off RULES-14, for `master` at 8c394e7. On 2027-01-01 the owner signed off ADDON-9, BOARD-13, BROKER-4, BROKER-5 and FLOAT-16, for `master` at 158eafa, and BOARD-12 (class colors), for `master` at 794d345. On 2026-12-31 the owner signed off the 87 checks that were blank, for `master` at b492050, which has the fixes of the second review and audit, the
broker's menu and the animations of the floating buttons. The other 37 keep the sign-off of the same day for 07fbc3c. The client builds and what was
seen in each check were not noted.
