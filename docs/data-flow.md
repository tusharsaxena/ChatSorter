# Data flow — Ka0s Chat Sorter

## Lifecycle

- **File load.** Each setup file builds its module or its degradation stub.
- **`OnInitialize` (ADDON_LOADED).** The store, the migrations, the skin, the slash commands
  (`/cs`, `/chatsorter`) and the settings category.
- **`OnEnable` (PLAYER_LOGIN).** The `/cs` claim ([slash-dispatch.md](slash-dispatch.md)), whether the addon is
  on or off; the launcher; then the latch: the `disabled` hold follows the stored
  `enabled`. When it is on, chat is listened to at once. The floating buttons come in the next frame ([The floating buttons](#the-floating-buttons)); old rows are taken out and the rules' index is
  built some seconds later, out of combat (`NS.WhenIdle`). A profile that has not closed the first-run skin picker gets it here, and after it comes [the first-run message](#the-first-run-message).

## Event subscriptions

| Event | Handler | Why |
|---|---|---|
| `PLAYER_REGEN_DISABLED` | `addon:OnEnterCombat` | Combat ends test mode and a running simulation |
| `PLAYER_REGEN_DISABLED`, `PLAYER_REGEN_ENABLED`, `PLAYER_ENTERING_WORLD`, `ZONE_CHANGED_NEW_AREA` | `addon:OnNotifyPlace` | Whether toasts wait ([Notifications](#notifications)) |
| the same four | `addon:OnFirstRunPlace` | Whether the first-run message shows or waits |
| the same four, `UI_SCALE_CHANGED`, `DISPLAY_SIZE_CHANGED` | `addon:OnFloatPlace` | When the floating buttons show, and that they stand on whole pixels. What has to hide does at once, the rest comes a frame later ([The floating buttons](#the-floating-buttons)) |
| `UPDATE_CHAT_WINDOWS`, `UPDATE_FLOATING_CHAT_WINDOWS` | `addon:OnChatWindows` | Hooks a chat window that came after the login ([Addon lines](#addon-lines)) |
| `GLOBAL_MOUSE_DOWN` | the notification list's frame | Only while the list is open: a press outside closes it |
| `CHAT_MSG_CHANNEL`, `_SAY`, `_YELL`, `_GUILD`, `_PARTY`, `_PARTY_LEADER`, `_RAID`, `_RAID_LEADER`, `_RAID_WARNING`, `_SYSTEM` | the listener's own target | A chat line, while its kind is watched ([Listening](#listening)) |
| `ADDON_ACTION_BLOCKED`, `ADDON_ACTION_FORBIDDEN` | the probe's own target | Only while `/cs probe watch` runs |

The first five rows are registered from `NS.FEATURE_EVENTS`, the chat events by `NS.Listen.Sync`. The stand-up brings both and the
stand-down drops them. `modules/AddonLines.lua` also hears the client's `ChatFrame.OnEditBoxPreSendText` announcement, and has a post-hook on `FCF_DockFrame` ([Addon lines](#addon-lines)).

## The stand-down

Writing `enabled = false`, or a perf capture's hold, runs `NS.StandDown`: test mode and any simulation
ended first, so that the rest is about the player's own board, a running probe step stopped with its record kept, the chat filters taken out, addon lines that wait left in chat, the dots, the floating buttons with their timers, the notification list, the toasts and the first-run message taken down (what was new is shown again on the stand-up), the window, the sim panel and the skin picker closed, every event, timer and bus registration dropped. The stand-up replays the bus record and
re-registers from current state (slash-commands-§7).

## Listening

`modules/Listen.lua` brings chat to the judge and the answer back. A line comes in two ways: as a chat event, so that one no
window shows is filed as well, and through the client's message filter (`NS.Compat.AddChatFilter`), once for each window that shows it.
The filter is the only place a line is hidden. Both hand over the line's id, and the judge remembers it, so it is judged and
counted once. A line without an id is known by its text, sender, channel and moment instead.

**What is watched** is `profile.watch`, one switch for each kind of chat:

| Key | Chat | At first |
|---|---|---|
| `trade`, `services`, `lfg`, `general` | the game's channels | on |
| `custom` | every channel a player made | on |
| `say`, `yell` | what is said nearby | on |
| `guild`, `party`, `raid`, `system` | those; `party` and `raid` with their leaders' lines, `raid` with its warnings | off |

An event and its filter are there only while something it brings is watched. `NS.Listen.Sync()` sets them after `watch` or the
profile changed, so the rows for `watch` have it as their reaction.

**A channel's key** is also what a rule's `channels` and a row's `channels` hold. The game's channels go by the id the client sends,
the same in every language, and by the start of their English name when the id is not one we know. A player's channel is `#` and its
name in lower case. Its number is not used, since it depends on the order the player joined in. `watch["#name"]` switches one such
channel on or off by itself. `NS.Listen.Channels()` answers those and `SetChannels` writes them, for the Chat page.

**Who is never hidden** is `NS.Compat.KnownSender`: yourself, friends, Battle.net friends, the guild and the group. `profile.neverHide` has a switch for
friends, guild and group; one that is off is passed over, so somebody known in another way too still counts. What is said in guild, party or raid
chat goes by the same switches. The search for suggestions passes over all of them whatever the switches say.

**Pausing** (`NS.Listen.SetPaused`, saved in the profile) shows what the rules would hide, and what other addons print, and still files it. The row notes that chat
has shown it, so *show once* does not show it again right after the pause. Pause hiding, `/cs pause` and the
first-run message's *Keep ads in chat* call it through `NS.SetByPath`. The board's footer says so while it lasts.

**When our code raises,** the line stays in chat, in every window. The first error of a session goes to the client's error
display, the rest are counted in the diagnostics report.

**Rows changed.** `NS.Store` sends `ROWS_CHANGED` when what the board shows changed. It can come from inside the client's chat code,
so a subscriber notes it and draws on a later frame, as [the board](#the-board) does. **Old rows** are taken out some seconds after the login and every five minutes.

Choices the spec left open:

- A mute holds during a pause. It is about one person, not about ads.
- A numbered copy of a game's channel, such as LookingForGroup 6, goes by the switch of its channel.
- Officer, instance and community chat are not read, and no switch says so. Nor are the game's other channels, such as LocalDefense.
- A line whose sender the client does not identify is filed and never hidden, as it might be a friend's. So is one where the
  client hides the answer from addons.
- Everything said in guild, party or raid counts as known, while that switch is on. System lines have no sender, so once watched they can be hidden.

## The board

`modules/Board.lua` decides what the Board tab lists and when it draws; `modules/BoardView.lua` draws it. `modules/Tabs.lua` holds the tabs. A tab shows once its file registers it.

**When it draws.** `ROWS_CHANGED` starts a timer of half a second, and only while the board can be seen: the window open, not folded, on
that tab. All that comes until then is one draw. A search, a filter, another order or a menu's choice draws at once. With nothing new
it draws every 30 seconds, for the ages. Opening or unfolding the window draws, so nothing has to be kept up while it is closed.

**The list holds still under the mouse.** The rows keep their places while their numbers go on counting, and a line at the bottom says
how many are waiting. They come in when the mouse leaves the list, or at a click on that line. What the player asks for never waits.

**One tag at a time.** *All* stands over the tags and is what the board opens on. A click on another line moves the choice, and one on the line that is picked
changes nothing. When the tag that is picked is removed, the choice goes back to All.

**Unfiltered** stands below All and lists what no rule took (`Board.UNFILTERED`, `NS.Store.UNFILTERED`). It is no tag of the rules': the Tags tab has no line for it, and no rule can give it. All leaves it out, so All stays a list of ads.
*Change tags* gives such a message a tag, and an ad whose last tag is taken off goes there.

**One side.** *Both*, *Offers* and *Wanted* beside the search ask for the row's side ([Offer or wanted](#offer-or-wanted)). An ad with no side is listed under *Both* alone.

**The numbers at the left** say how many ads a click on that line would list with the search, the side and the other filters as they are. `NS.Store.Query`
answers them with the rows, from one pass over the board.

**What is picked** (search, tag, side, filters, order, the ad that is looked at) lasts for the session.

**Drawing many.** Rows are pooled by LibKa0s's virtual list, so there are as many as fit the window. What a row says is made once and kept
until its message changes.

**Links** in the message work as in chat: `NS.Tip.ShowLink` on a hover and `NS.Compat.ClickChatLink` on a click, in the pane at the right.

Choices the spec left open:

- All leaves out blocked ads, and its number with it: a gold seller shows only under the tag that blocks it, and counts only there.
- The numbers follow *Seen* and *Channel* too, not the search and the side alone, so that none promises ads a click does not bring.
- The second mockup drew no pane for the ad that is looked at and no *Clear*. Both stay: the pane has the whole message and what can be done with it.
- The table drops its Tags column when the message would get less than 160 pixels, and then the Side column. The pane at the right still has both.
- Ads sorted by side come as offers, wanted, neither; those with neither stay last when it is turned round.
- The board once had a second, small size. The owner had it removed (2026-12-30). `window.layout` and `window.compact`, where a profile still has them, are not read.
- An ad keeps at least one tag. Without one no filter could find it.
- Whisper, invite and mute are for players. An addon's line has *Test*, *Change tags* and, in its menu, *Make a rule*: a new rule for that addon with words of the line
  (`NS.RuleFrom.Line`, [The chat menu](#the-chat-menu)).
- An ad without a price comes last whichever way the prices are sorted.

## The Rules tab

`modules/RulesTab.lua` holds what is listed and open and what its buttons do, `modules/RuleEditor.lua` and `modules/ShareView.lua` draw the right side,
`modules/RuleMenu.lua` is what stands under *More*, and `modules/RuleDraft.lua` holds what the player is changing.

**The lines at the left** have a rule's color and its name. The color is that of the first tag it gives, in a square that is also the rule's switch;
an empty square is off. It shows the saved rule, also while a draft of it is changed (`NS.Draft.IsOn`). A word stands at a line's end when the rule is `not saved`, `stopped` or has something to check; else a rule for addon lines has `addons` there. *+ New rule* is at the bottom.
A line for the suggestions stands on top while there are some or their page is open, filled in green until the page is opened. It never comes or goes while the mouse is on the list, which would move a
switch under it.

**The rule reads as a sentence**: *Look at* (players or other addons), *If it says any of*, *and any of*, *but not*, *and it is* (the side), *then tag it*, and *but only in* when it is kept to some
channels. *Save* and *Undo* are there once something changed.

**A rule for other addons** reads *Look at*, *from* (any addon, or those picked), *and says any of*, *but not*, *then tag it*. Without a word it takes every line,
and the empty first row says *Any words*. It has no side, no channels and no *Alert me*, which are about what players say; `=offer` in its text is an error.
The menu of addons lists those that are loaded, those with lines on the board and those the rule names, installed or not.
More than twenty are split into menus of twenty, since a menu does not scroll. Changing whose lines a rule looks at (`NS.Draft.SetSource`) takes out what the other kind
has not. The draft keeps it, so changing back brings it back, as *Undo* does. A rule for players without a word matches nothing and is not saved.

**Under More** is the rest: the rule as text or as regex, another row, a word list for one of the rows, the channels, *Alert me*, *Rename*, *Reset to
default*, *Remove rule*; and under a line *Put back* with what came with the addon and was removed, the word lists, the suggestions, import and export. A row that cannot be used
is left out or gray.

**Nothing counts before Save.** A rule or list is edited as a draft, so one that is half written never hides anything. A draft with changes
stays for the session, is marked in the list, and goes with *Undo*, which for a new one says *Throw away*, or with [an import](#import-and-export) that changes the same rule. A word in *+ word* that was not added
is no change: it goes when another rule or list is opened. Two things work at once and save nothing else: a saved rule's switch, and its *Alert me*, which is
kept per profile (`NS.Judge.SetRuleAlert`). Only the player's own work is asked about before it is removed or reset, and *Yes* is about
what was open when the question came, wherever the player went since.

**Text and regex.** The sentence and the text have the same words, and every rule of words opens as a sentence. A text or a pattern that cannot be read says why, the draft
keeps the last condition that could be read, and Save waits. The text is there again when the player comes back to it, unless something else
changed.

**Words into a pattern.** *Edit as regex* turns a rule of words into one (`NS.Rules.ToRegex`): lists opened, whole words, and the rows in every
order they can come in, since a pattern reads from left to right. Words stand between `\b`; when one begins or ends with a digit the pattern names the spaces around
them instead, `(^| )5k( |$)`, because `\b` would find `5k` in `1.5k`. That is done for up to three rows. It says why it cannot with
more rows, with words that two rows share (a message that says them once has both rows met, and a pattern would want them twice; *wts summon* and *summon
tanaris* share *summon*), with `{price}` or a list for the beginning of a message among the words to look for, or past 500 characters. The *but not* row and the side stay beside the pattern, which has no way to say either, and are asked after the pattern. Until it is saved the
player can go back to the words; after that there is no way back.

**Word lists** are the ready-made lists, under *More*; they take the place of the rules at the left until *Back to the rules*. A list goes by its name, so only a new one can be given a name, and one
with a name that is taken, or with the name `price`, is refused. One of that name from an earlier build says *check it*, and can only be removed. A rule names a list as `{name}`, in capitals or not (`NS.RuleMenu.Names`).

**The tester** (`modules/Tester.lua`) is one box, and answers in one line for the rule that is open (`Tester.Verdict`). *What all rules say* opens the rest under it: what
chat does with the message, then each rule that matches with its words and tags. That asks the saved
rules that are on, with the open draft in place of its saved form. A draft that is off or has no tag is named and gives nothing; a tag that was removed while the draft was open does not count. No channel is
looked at; a rule kept to some channels says so. When the open rule is for addon lines, the message is taken as one that the first addon it names printed, or any addon
when it names none; only the addon rules are asked, and the language filter is not. A line that came from an addon's row on the board is tried as that addon's, when the rule
looks at it, until something else is typed. With a rule for players open it says so, and still asks the saved addon rules alone. It files nothing and counts no slow pattern against a rule, but says when the open rule's
pattern was stopped, or when another was, so that a rule may be missing. *Test* on an ad or an addon's line puts it there as it was said, links and all. The rule that is
open stays open when it looks at such lines; else the first that matches opens, leaving out one with an unsaved change to look at others. When the language filter catches the message, that has a line of its own and counts for what chat does.

**What is wrong with a rule** stands on its line (`stopped`, `check it`) and under the sentence. The footer says how many rules are on, how many
were stopped, and for how many messages some patterns were skipped (`NS.Rules.Crowded`). `RULE_STOPPED` comes from inside the judging of a message,
so the tab draws half a second later, and only while it is on the screen.

**For other parts.** `NS.RulesTab.TryMessage(raw, addon)` opens the tab with a message, or a line of that addon's, in the tester and what all rules say. A rule that is open
stays when it looks at such lines; else, and after the page of a removed rule, which has no tester, it is the first rule that matches, then the first that looks at such lines.
`NS.RulesTab.EditNew(kind, item, save)` opens an unsaved
rule or list; `save(item)` takes the place of saving it as a new one. *Edit first* on a suggestion uses it. `OpenPage(name)` and `OpenRule(id)` open a page or a rule.

Choices the second round left open:

- A name is a box only for a new rule, or after *Rename*. The mockup has no way to change it.
- The mockup dropped the *+ list* button beside each row. A list goes in through *Use a word list* under *More*, or typed as `{name}`.
- The first row has no mark to take it out: with its last word gone it is empty, and an empty row is not saved.
- Only one row for the channels is drawn, and only when the rule has some, so that a rule that counts in few places does not hide it.
- A rule that was just removed leaves a page with *Put it back*. It is not in the list any more, but under *More*.
- *Suggestions* is under *More* as well, since what was answered with *Never* has to be reached while there is nothing new.
- The tester is there for rules only. A word list has no message to match.
- Save, Undo and the tester stand right under a short rule. A long one scrolls above them.

## Suggestions

`modules/Suggest.lua` is a page of the Rules tab, behind the line at the top of its left side, which has the number of open suggestions. One card each, the
strongest first: what it would look for, the tag it would give, how many messages it caught and from how many players, up to three of them, and a warning
when ordinary chat would be caught too.

**The answers.** *Add rule* is `NS.Learn.Accept`, *Not now* and *Never* are `NS.Learn.Dismiss`. The page says what was done. The *Never* view lists what was put away for good, and
*Allow again* takes one off.

**Edit first** opens the rule on the same tab as a draft, so nothing is saved and the suggestion stays open. Its card then says *Go on editing* and its *Add rule*
is gray, so that one suggestion cannot become two rules. The draft is saved even when the suggestion went away meanwhile.

***+ New tag*** is the last row of a rule's tags and of an ad's *Change tags* (`NS.TagsTab.AddNewRow`). It asks for a name and makes the tag at once, also
when the rule is then not saved, and ticks it. A name that is taken ticks the tag that has it. If another rule was opened meanwhile, or the
ad is gone, the tag is made and given to nothing.

**A tag that is not there yet** goes with the draft as a name (`item.newTag`). It is shown as *(new tag)*, can be taken off, counts as a tag for
the tester and the warnings, and is made when the rule is saved. If saving is refused, no tag is left behind.

**When it draws.** `SUGGESTIONS_CHANGED` is noted and drawn half a second later, while the Rules tab is on the screen. The cards hold still while the mouse is on them, so that no
button moves away under it; the number on the line goes on.

Choices the spec left open:

- The mockup's "today" beside the number of players is left out, since the time that counts is a setting. After a login the players are not known, and the card gives the messages alone.
- The arrow between the words and the tag is the word *gives*, because not every game font has an arrow.
- Players' own channels are *player channels* in the footer, all together.

## The Tags tab

`modules/TagsTab.lua` draws the table of tags, `modules/TagPane.lua` the tag that is open at its right. A tag hides
nothing by itself, so a press works at once and there is no page to save.

**The name** is a save box (`UI.SaveBox`, LibKa0s-Widgets-1.0's `SaveBox`): Enter or its Save button stores it, and nothing else does. Until then it is
kept, unsaved, by tag and by world, so it is there again when the tag, the tab or the window is opened again, and it never shows on another tag. An empty name
and one that another tag has are refused: the text stays, and the pane says why. Escape puts the stored name back. Removing the tag, *Reset to default*, a logout and a
`/reload` drop it. Without LibKa0s the name can only be read.

**The table** has a row for each tag in the board's order: what chat does with it (`NS.Judge.SetTagChat`), its alert (`SetTagAlert`), and how many ads of the whole
board it lists. The first two are saved per profile, the tag itself for the whole account. What an alert does: [Notifications](#notifications).

**Moving a tag** (`NS.Rules.Move`) gives it a place halfway between its new neighbors, so no other tag is changed and the rest go on following what an
update ships. When there is no number between the two, all tags are numbered anew.

**Removing a tag** always asks, because the ads lose it for good. It says how many rules are switched off.

- Every rule loses the tag. One that is left without any is off (`enabled` is false and `held` true) and stays in the list. That is worked out
  and not saved: put the tag back, or give the rule another, and it is on again. One the player had switched off stays off.
  Its square on the Rules tab cannot switch it on before that: a press opens the rule, which says why.
- Every ad on the board loses it (`NS.Store.DropTag`). One left without a tag goes under Unfiltered, and gets the rules' tags when it is said again.
  What only the language filter took keeps to the room it had ([Filing a row](#filing-a-row)), so the players' ads lose no place to it.
- A shipped tag stands at the list's end and can be put back. One of the player's own is gone, with its settings on every profile.

**The color** comes from the client's own picker (`NS.Compat.PickColor`). What is tried is saved after a fifth of a second, and Cancel brings the
old one back.

**Other addons** (the switch over the table) lists `NS.AddonLines.List()`, each addon with *Hide* or *Show*. A sentence over the list says what those do at the
moment: that the rules for other addons decide and *Show* counts as one more tag set to Show, that the Addons tag is itself set to Show, or that the tag was removed.
The rules that give the Addons tag are named beside it, as any tag's are.

**Languages** (`modules/LanguagePane.lua`) has the settings of [the language filter](#judging-a-message): a slider for the share of the letters, 10% to 100% in steps
of 5, and a switch for each script with how many ads on the board are in it (`NS.Store.ScriptCounts`). A sentence at the top names the tag, and says so when
the check is off because the tag was removed or every script is off. The settings stay there to be changed either way.

- A press, and each step of the slider, is saved at once through `NS.SetByPath`, for the profile. The next message is judged by it.
- In test mode and the simulator the change goes to the made-up world's copy of the settings and is not kept.
- Its page is made when it is first looked at, so the tab opens as fast as before.

## The color of a name

A player's name is in the color of their class wherever it stands: on the board, the Muted tab, the floating buttons and their lists, the broker's title, the notifications
and what is printed. The judge asks the client for the class of the sender's `guid` when it files an ad (`NS.Compat.ClassOf`), and the row keeps it, since the client only knows
those it met in this session. `NS.UI.SetName` writes a name on a label and `NS.UI.NameWords` puts one in a line of text. The colors are the client's own
`RAID_CLASS_COLORS`. A class that is not known or that the client hides leaves the skin's heading color, as does an addon's name. In test mode and in a simulation the
classes are those of the library's made-up people.

## The Muted tab

`modules/MutedTab.lua` lists `NS.Store.Mutes()` by name, those for this session and those for good together, with how many messages each had stopped. The switch
in a row changes how long a mute lasts and keeps its count. Both go by the mute's key, since the list is the same on every realm
and a bare name would mean someone of this one. A player of another realm is shown with it. *Unmute* works at once and brings the player's ads back to the board, since they were
only left out. A name that is typed is muted for as long as the switch beside the box says, for good at first. *Mute* in [the chat menu](#the-chat-menu) fills the box and
no more (`NS.MutedTab.Prefill`). `/cs mute` mutes for good, whatever the switch says. What the tab says beside the box goes when somebody is muted or unmuted
afterwards, there or elsewhere, and when the tab is left.

**When the two tabs draw.** At once when the player does something, and every two seconds while the tab is on the screen (`every` in
`NS.Tabs.Register`). A message that is stopped sends nothing, and polling needs no answer to `ROWS_CHANGED` from inside the chat code. A closed or folded window draws nothing.

## The chat menu

`modules/ChatMenu.lua` adds a divider, the title *Chat Sorter*, *Filter* and *Mute* to the menu the game opens on a right-click on a player's name in chat.
*Show Filter and Mute in the chat menu* on the Chat page (`chatMenu`) turns them off.

**Where.** `Menu.ModifyMenu` on `MENU_UNIT_FRIEND`, and on `MENU_UNIT_BN_FRIEND` for a Battle.net friend. The friends list and the who list open the same menus, so the
entries need a line's id, a kind of chat or one of the game's chat windows in the menu's context. There is nothing on the player's own name. The addition is made once, a frame after
the login, so that the other addons have made theirs. The client goes through additions in a table's order, which it does not promise, so being the last is likely and not certain. An addition cannot
be taken back: each menu asks whether the addon is on and the setting is.

**What is read.** The message is asked for by its line's id only when the menu says it is a channel's, say, yell, guild, party or raid. For every other kind, whispers and
Battle.net whispers first of all, the text function is not called and there is no *Filter*. The client is asked first (`NS.Compat.ChatLineText`). When it no longer has the
line, the listener may: it keeps the last 512 lines it took in, for this session and in memory only (`NS.Listen.Said`). A line hidden from addons, or one the client covered as
offensive, is not read at all.

**Filter** (`NS.RulesTab.NewFromMessage`) opens a new rule that is not saved and puts the message in the tester. Other drafts stay. The same message once more brings its unsaved rule
back. While that message is in the tester, the page names the rules that are on and catch it.

`modules/RuleFrom.lua` picks what the rule looks for:

1. The name of the first item, craft or keystone the message links to, as a phrase.
2. Else the telling words that stand together after an opening word such as `wts`, up to three, as a phrase; without an opening word the longest such run.
3. Else, when no two stand together, up to three single telling words.
4. Else its opening word, a few common words, or a number.

A telling word is what learning would count ([Learning](#learning)), less some that stand in ads of every kind (`stack`, `offer`, `spot`). The rule asks for the message's
[side](#offer-or-wanted) when it has one. It is tried on the message before it opens, and goes without the side if it only matches so. The tag is the one of the first rule that catches the message, else the
one learning would guess when a single tag fits best. Without one the page says that a tag is needed.

**No player's name becomes a condition**: not the sender's, the player's own, one in a player's link, one of those who spoke lately, or the one after `whisper`, `pst` and the like. When only names are left
there is no *Filter*. On WoW Forever each word of a two-word name counts, also alone, unless it is in a word list or part of an item's name in a link. After `whisper` a realm joined with a hyphen goes with the name, and
on WoW Forever so does the next word, unless a comma or the like is between or only the first of the two has a capital (`pst Mocka gems`). A name of someone who has not spoken, in the middle of a sentence, cannot be told from any other word; the player sees the words before saving.

**From an addon's line** on the board, *Make a rule* picks the words the same way (`NS.RuleFrom.Line`), without the addon's own name and without a side, and names the addon. It fills in no
tag: *Everything addons print* has caught the line already, and one more rule with that tag would change nothing. A line with nothing to look for makes a rule for all the addon prints.

**Mute** opens the Muted tab with the name in its box, with the realm on Retail. Nobody is muted until the button there is pressed. A muted player has *Unmute*, which works at once. A Battle.net friend's
name is hidden from addons, so the character they are on is used; without one there are no entries.

Both are about the player's own chat, so a click ends test mode or a simulation first. Neither is refused in combat, since the window is not.

## Import and export

`NS.Share.Export(withChat)` puts the player's rules, tags and lists in one string; `Read` checks one, `Plan` says what it would change and
`Apply` changes it.

**What is in it.** What the player made, changed or removed, a rule's side with its words, and whose lines it looks at with the addons it names. A string from before there were sides is read as asking for neither. The tags and lists their rules use go along, and are only taken where the other side has none
like them. Each tag's chat setting goes in when ticked, and is taken over only when that is ticked too. Which channels are watched is never in it.

**The string** is `!ChatSorter:1!`, a checksum (Adler-32), `!` and base64, so chat and web pages leave it alone. Inside, a value is `s5:words`,
`n12;`, `T`, `F` or `{key value ...}` with the keys in order, so the same content is the same string. The number is the format's version: a
newer one is refused.

**Nothing in a string is trusted.** It is read and never run. Its length, depth and number of entries are limited: 2,000 entries, 500 of them tags, and no id twice. So is what its rules cost to build into
the index (`MAX_WORK` in `modules/Share.lua`): 200,000 characters of patterns, where a class or a repeated character counts as twenty more. A word or a phrase of a rule costs as many
as it has words, and so does each one of a list whenever a rule names that list: the words of the string, those it puts in and those that are here, also when the list is removed here. Together with
the rules that stay here it may be 300,000 (`MAX_WORK_HERE`), so that several strings cannot do what one may not. Every field is checked, a pattern has to compile or be empty, a
color has to be one, an icon has to be the game's or an addon's file, and `|` is taken out of every name and word. If anything is not right, nothing is taken over.

**A string that is given out can be read.** `NS.Rules.Save` refuses a name or a word of more than 500 bytes (`NS.Rules.MAX_TEXT`), which is what a string takes,
and `Export` puts what it gives out through the same checks first. With more in it than the limits allow it answers nil and a sentence, which the page shows.

**How it is taken over.**

- All at once (`NS.Rules.Together`): every change is worked out first, and only then is any of them saved, with one index to build after it. An error on the way leaves everything as it was.
- A shipped rule or tag is found by its id, and only the parts the other player changed are taken. The rest stays as shipped here.
- A list gets the words put in and loses the words taken out; words of one's own stay.
- The player's own rules and tags are found by their names, because their ids mean nothing elsewhere. A rule for addon lines and one for players are two rules, also under one name. The same string twice changes nothing the second time.
  An own rule is only looked for among the player's own, so a shipped one with its name is not in the way.
- An own tag with the name of a shipped one becomes that tag and keeps its look here.
- A rule that is off only because its tag was removed is written as it is saved: on, and with that tag. A shipped tag that was removed on either side stays with the rule,
  which works again when the tag is put back. The player's own tag that was removed is gone for good and is not in the string.
- A change to a shipped rule this client does not have is left out, and the page says how many.
- A list called `price` is left out, and the page says so: `{price}` means any price in every rule, those of the string too. The rest is taken over.
- Removed ones are removed, and changed ones that were removed here are put back. All of it is listed before the button is pressed.
- A rule or a list it changes loses its draft, since saving that later would put the old one back. The page says of how many, and the list of which, before the button is pressed.

## Addon lines

What other addons print never passes the client's chat filters, so `modules/AddonLines.lua` post-hooks `AddMessage` on the player's chat
windows.

**Every chat window,** once each. Those open at login are hooked then. The client opens another by docking it (`FCF_DockFrame`: a new window, a channel
popped out, the voice window, a reset), so that call is post-hooked. `UPDATE_CHAT_WINDOWS` and `UPDATE_FLOATING_CHAT_WINDOWS` tell of the
windows the client sets up from what it saved, which can come after the login. A window that is closed keeps its hook, is not heard, and is heard again when it is
opened again. A popped-out whisper, a pet battle's window and the combat log are never hooked. What players say needs none of this: the client asks the
filter for each window that would show a line ([Listening](#listening)).

**Hiding is on** for both clients. `NS.Constants.HIDE_ADDON_LINES` (`core/Constants.lua`) switches it: at `false` lines are filed and stay in chat
([common-tasks.md](common-tasks.md)). It went on after the `/cs probe` records of 2026-12-30. They did not cover whispers, guild chat or an instance;
ADDON-5 to ADDON-7 in [smoke-tests.md](smoke-tests.md) do.

**Before the login.** Many addons say that they are loaded while the client still loads addons, so the windows are hooked as soon as this addon is
loaded (`NS.AddonLines.HearEarly`, from `OnInitialize`), and what comes until the login waits and is filed then. The client loads addons by
name, so some have spoken before that; only its own addons may ask to be loaded first. What the windows hold by then is gone over once. Those
lines have no call stack any more, so one is taken only when it has no chat event and no history id, links no player or channel, and begins
with the folder name or the title of an addon that is loaded by now (`NS.Compat.NamedOwner`). Any other stays in chat.

**Whose line it is.** Asked in this order, and the first yes leaves the line alone, unfiled:

1. It carries a chat event or a chat history id. The game puts them on what players say, whispers among it. The line is passed over
   before its text or its call stack is read.
2. Its text or its call stack is hidden from addons.
3. The call stack goes through the game's chat handler, which also covers system lines.
4. The call stack names no addon. Blizzard's folders and shared libraries do not count (`NS.Compat.StackOwner`). An addon that only passes lines
   on, through its own function called `AddMessage`, is skipped too: everything goes through it, the game's lines as well.
5. It is this addon's own.
6. It answers a slash command (below).
7. It holds a link to a player or a channel. An addon may write saved chat back into the window, with whispers in it.
8. It is blank, or the window has been closed since it was hooked.

**On the next frame** each line that came is asked of the addon rules (`NS.Rules.MatchAddon`, [Rules](#rules)) and filed as a row of kind `addon` with their tags, through
`NS.Judge.AddonLine`. A line no rule matches stays in chat and is not filed, as with players. Then each window is gone over once, however many lines go. Filing, with the look for errors, takes about 4 ms a frame
(`STEP_MS`, through `NS.NewStepper`, in combat too); a longer batch goes on in the next frame and is taken out when all of it is filed. `ADDON_LINES` is sent once a batch.

**A line stays in chat** when hiding is switched off or paused, or when it is longer than what is filed (below). Else its tags decide, as with players: *block*, *show*,
*show once*, *hide*, in that order. An addon that is set to *Show* (`NS.AddonLines.SetChat`, saved in the profile) counts as one more tag set to Show
(`NS.Judge.Decide`), so only a tag that blocks takes a line of it out.

**The shipped rules for them** are three, in `defaults/Rules_Shared.lua`, for both clients:

| Rule | Looks for | Tag, and where its chat setting starts |
|---|---|---|
| Everything addons print | any line of any addon | Addons, Hide |
| Addon errors | the words of `NS.Notify.LooksLikeError`, as far as words can say them, and `out of date` | Addon errors, Show |
| Loaded and version lines | `loaded`, `version`, `update available`, `for options` | Addon startup, Hide |

An error has two tags and stays in chat, since Show wins over Hide. The warning about it does not ask the rules: it goes by `LooksLikeError`, for each line that
is filed. `lua` stands for the `.lua:12` of Lua's own messages. A line that only says something is out of date stays in chat and raises no warning.
`missing` is not among the words, since a buff check prints "Sampleton is missing a flask" for each player.

The two differ in a line that says both, such as "no errors, but could not save": a rule leaves it out whole for "no errors", so it has the
Addons tag alone and leaves chat, and the warning is there all the same. "skipped 0, failed 3" and "[0] Error: sample" say no "0 failed" and no "0 error", so they
stay in chat ([Rules](#rules)).

**Nothing leaves chat unread.** Lines of an addon share a row only when they are written the same ([Filing a row](#filing-a-row)). A line that
differs in one name or number has a row of its own. When more lines come at once than an addon has room for on the board (`MAX_ADDON_ROWS`), those
whose rows are gone again by the end of the batch stay in chat.

**Finding it again.** A line is looked for as the window stored it, also behind a time that was put in front later, as EllesmereUI's
chat does. Only the newest with that text goes, and none that carries a chat event. A line that is not in the window as it was
printed stays, so that no other is taken for it.

**Slash commands.** What any addon prints while a slash command runs and for two seconds after stays in chat. The client announces
every line the player sends (`ChatFrame.OnEditBoxPreSendText`), and a command has emptied the edit box by then; nothing else of it is read. A
macro's command is seen on the call stack.

**EllesmereUI's chat** draws its own copy of each line. From its source, the copy of a line that was taken out goes when the next
line of chat arrives. Chat Sorter does not touch it. Probe P-COPY checks it.

Choices the spec left open:

- An answer to a command is not filed either: the player has just read it.
- A line longer than 300 bytes (`MAX_TEXT`) stays in chat, since the board has no room to show all of it. Its row is cut short, never inside a link, a color or a letter.
- The same line printed into two windows counts once.
- If the player removes the Addons tag, the rule that gives it is off, so addon lines stay in chat and are not filed, but for those another rule matches.
- An alert on a rule or a tag is for what players say. An addon's line raises none, as before there were rules for them. So the alert of a tag that only
  rules for addons give (`NS.Judge.OnlyAddons`) is gray on the Tags tab, and its tooltip says why. A rule for players that gives the tag too brings it back,
  and so does a player's ad on the board that has the tag, as one the player put it on by hand: its repeats keep the tag and raise the alert.
- A click on an addon message in the notification list opens the board on what that addon printed last, on its tag when that one blocks.
- At most 1,000 lines wait at once. What comes on top stays in chat and is counted in the diagnostics report.

## Notifications

`modules/Notify.lua` holds what the player is told about, in four kinds. Each has a switch and a color in `profile.notify`, all on.

| Kind | Color | Raised by |
|---|---|---|
| Warnings | red | an addon's line that looks like an error, in chat or out of it; a rule switched off by the step limit (`RULE_STOPPED`) |
| Things you want | gold | an ad with a tag or a rule whose alert is on |
| Addon messages | blue | an addon's line that was taken out of chat |
| Suggestions | green | a new suggestion (`SUGGESTIONS_CHANGED` with an id) |

**Raising** (`NS.Notify.Raise`) may happen inside the client's chat code. It notes the line and starts a timer of a fifth of a second, and everything that
came until it fires is one draw. The same thing again is the same line. At most 50 of a kind are held (`MOST`), for the session. A kind that is
switched off is emptied at the next draw, so also when it was switched off during a demo or while the addon was off.

**An ad the player asked for.** The judge says so in its verdict (`alert`, `alertRule`), once a message, and `modules/Listen.lua` hands it on. It counts while hiding is
paused, never for the player's own ads or a muted player's, and once every 30 minutes for the same row. A blocked ad counts only
when what blocks it has the alert, so a gold seller does not get in by naming a wanted item.

**The dots** (`modules/NotifyDots.lua`) are this addon's own small frames with LibDBIcon's button as their parent: they move, hide and fade with it, and
nothing of the button is changed. Each shows how many the player has not seen. That they take a click is a documented deviation
([ARCHITECTURE.md](ARCHITECTURE.md#documented-deviations)). The launcher's text, which a bar may show, is the total, and its tooltip has a line for each kind.

**The list** (`modules/NotifyList.lua`) opens at a click on a dot, with `/cs alerts` and from the minimap button's menu. To open it is to have seen every
kind, so the dots go, and the numbers stay in the list until it closes. A click on a line leads on: an ad to its place on the board, with the
filters taken off; an addon to its lines there; a rule to the Rules tab; a suggestion to the Suggestions page (`NS.RulesTab.OpenPage`). Opening that page
clears the green dot too.

**Addon messages are seen on the board too**, as new ads are: when it opens, by any way but a click on one tag, all of them are, and on the open board those
of each addon that is listed (`NS.Notify.SeenOnBoard`, asked by `modules/Fresh.lua`). One that comes while the board is on the screen is in the list and not
counted. The other kinds wait for the list. In test mode the made-up ones stay new, as its ads do.

**The toast** (`modules/NotifyToast.lua`) shows for an ad the player asked for, and never for the other kinds. In combat and in an instance it waits, the latest
five at most, and one whose ad is gone by then is passed over.
The one on the screen goes at once when its player is muted or its ad is taken out. The dot does not wait.

Choices the spec left open:

- An error is told by words (`error`, `failed`, `could not` and a few more, and Lua's own messages), with *no errors*, *0 errors* and *without errors* taken out first
  (`NS.Notify.LooksLikeError`), by the line its row shows. Such a line is a warning only, not an addon message as well.
- Addon messages count each message, the others each line: the same error ten times is one.
- An alert's own color is its tag's, for a rule its first tag's. It is on the toast's title and the mark beside the line; the dot keeps the kind's.
- The sound is off to begin with. With the toast switched off it plays by itself, and in combat or an instance not at all.
- A group shows four lines and up to twelve once *and n more* is clicked.
- With the minimap button hidden the list opens in the middle of the screen.
- What was new when the addon was turned off is shown again when it is back on.

## The floating buttons

Three plain buttons on the screen that say what comes in and open the board: a **ring** and a **ticker**, on as they come and joined into one bar, and a **tag stack**, off. Each has its own switch,
look, lock and rules for when it shows (`profile.float`). `modules/Fresh.lua` is the one model behind them, `modules/Float.lua` what they share,
`FloatRing.lua`, `FloatTicker.lua` and `FloatStack.lua` what each one draws, and `FreshList.lua` the list that opens on the ring.

**What is new.** An ad that got a row of its own on the board while the board was not on the screen, until the board opens, by any way. The same ad said again is not new,
but is the latest again. Not counted: an addon's lines, the player's own ads, muted players, blocked ads, and ads that only have tags the player took out
under *Tags that count*. An ad with two tags is one ad, and counts under both in the stack. The model holds row ids, their tags and numbers, never an ad, and nothing is saved.
A click on a tag of the stack leaves the other tags' ads new. They are seen once the player picks a tag, a search or another filter on the open board that lists them.

**What stops counting** goes out of the number, the ticker, the ring and the stack: an ad that is said again with words that block it or give it other tags, a tag that is set to
Block, renamed, recolored or removed (`TAGS_CHANGED`), a muted player, another profile, and an ad that left the board while the addon was off. Each only notes that something changed. The next one to read the model counts anew.

**Noting is light.** `ROWS_CHANGED` comes from inside the client's chat code. The id is noted, and a timer of a fifth of a second started, so a burst
is one draw of all that shows it (`NS.Fresh.Draw`): the three, [the broker](#the-broker) and the list. It counts while the addon is on, with all three switched off too, since the
addon cannot know whether a bar shows the broker. Without LibDataBroker, and with none of the three on the screen, there is no timer and no draw.

**One bar.** With `float.join` on, as it comes, and both the ring and the ticker on (`NS.Float.IsJoined`), the ticker is a line that starts under the ring's middle. The bar is 64 pixels
and the ticker's width long. The line is 42 high: the ad on the first line, the player's name and the tag under it. The funnel, the number, the alert dots and the test strip are on the ring only.

- **The ring leads.** Its place, scale, opacity, lock, fading and hiding hold for the bar. The ticker's own are kept, grayed on its tab, and return when the two stand apart. Its width,
  its name switch and how long it keeps an ad go on to hold. A drag that starts on the line moves the ring, and the mouse on either of the two lights both.
- **Folded.** Without an ad, before the first and once `hold` is over, only the ring is there. The line is hidden at once, with no fading out, so it never takes a click meant for the
  game. While the player drags the bar by the line it stays until it is let go. In test mode it stays for as long as that is on.
- **Joined in mid-drag.** A ticker that is dragged by itself when the two are joined is let go where it is, and that is the place it has when they are apart again.
- **Which side.** It goes to the side in `float.side`, the right as it comes, and to the other where the screen ends before it and there is more room there (`NS.Float.Beside`). With too little room on both it is as
  long as the better side allows. That is worked out when the bar is placed: at a drop, a new scale, a new screen size, and when the line comes back.
- **In combat** the line still comes and goes with the ads, at once and without a fade or a flash.
- A click on the line opens the board on its ad, also when the board is open. Closing it is the ring's.

**By itself** the ticker is one line with a funnel and a count of its own. A name takes up to 90 pixels there, and when the ad does not fit it gives way down to 50.

**The ticker's ad** (`NS.AdCard`) opens beside the ticker while the mouse is on it, in the look of the ring's list: who said it, how long ago, the whole ad, its tags, and under a line what a
click does. It takes no mouse, follows the ticker to the next ad, and goes with the mouse, a click, a drag and the ticker.

**Growing up.** With `float.stack.grow` at `up` the tags stand over the head, the first beside it. The saved place is the head's top left corner either way, so a change of direction, or one tag more, leaves the head where it is.

**What moves.** Each has an animation of the player's choice for an ad that is new (`Float.ANIMS`): on the ring's rim, on its funnel, or as a light over the ticker or a line of the stack, or none. How long one play takes,
how often it plays and how strong it is are settings of each (`animTime`, `animCount`, `animStrength`), and a change is played once. `modules/Motion.lua` moves them: one frame of its own, with a script only while something plays,
takes what it needs from the settings at the start of a play. A new ad starts it over. Combat, the stand-down and a button that goes stop it at once, and nothing starts in combat.

**Clicks.** A left click opens the board, or closes the window when the board is on the screen; on the ticker by itself it opens the board on the ad that is shown. A click on a tag of the stack opens
the board on that tag and takes off that tag's number only. A right click opens the minimap button's menu. The alert dots are the notifications' own
(`NS.Notify`'s kinds, colors and switches, `NS.NotifyDots.Make`), and a click on one closes the ring's own list and opens the notification list beside it. While that is open the ring's does not open, since the mouse may cross the ring on its way there.

**The list on the ring** (`NS.FreshList`), which the broker opens too, comes while the mouse is on it: a title with how many ads are new, a chip with its number for each tag with new ads, the busiest first, in as many lines as they
need, then the latest ads, new or not, two lines each: who said it, its tag and how long ago, and the message under that, with an edge in the tag's color. The title, the chips and the hint at the foot stand on the skin's own bands for a window's title, a section's header and a window's foot; where a skin has none, a line parts them from the ads. `float.ring.peek` says how many, 10 to start; with none no list opens. A click on a chip
opens the board on that tag and takes off that tag's number only. A click on an ad opens the board at it, or the board as it is when the ad is gone. The list stays while the mouse
crosses the gap to it and closes 0.3 seconds after the mouse left both; an alert dot is part of the ring. A click on it or on the ring, a drag, the ring going away, test mode or a simulation
that comes or goes and the stand-down close it at once. The ring does not fade while it is open. It is drawn with every draw, so an ad that goes leaves it and one that comes
joins it. While the mouse is on it, it holds still as the board does: chips and ads keep their places while their numbers and ages go on, one that is gone leaves its place empty, and what came
waits until the mouse is off the list. It is under the ring, or over it where that has more room, and never changes sides while the mouse is on it. There is one frame, and `Enter` takes what it opens on and what it shows.

**Plain words.** The ticker and the ring's list say a message without colors, links, pictures and raid signs (`NS.Fresh.Words`). A secret value never gets that far: the listener
drops it, and `Words` asks again. A whisper is never read, so none can show.

**When they show.** Not in an instance as they come, and not in combat if the player asks for that. They fade when no ad came for 30 seconds, until the next or until the mouse is on them.
In combat nothing moves by itself: no wave and no flash. In test mode they show whatever they hide for, but not one that is off.

**Never in a busy frame.** Every addon works in the frames of the login, of a loading screen and of the end of combat, so nothing is built, placed or drawn in them (performance-§13). An
event hides what has to go and asks for one `Float.Sync` in the next frame, however many events come. The stand-up asks for it the same way, and the first login's made-up ads, which the skin
picker shows, wait for it too. A changed setting and the menu's switches are the player's own and work at once. The stand-down cancels the one that waits.

**Where they stand.** Dragged, unless locked. The place is saved for each profile as the distance from the nearest corner of the screen, so a change of scale or of the screen's
size leaves them there, and the client keeps them on the screen.

**Colors.** All from the skin, and at once when it changes: the funnel is the accent, its ground the window's background, the ring's track and every edge the border color, the words the text
color. Where the accent has less than 3 to 1 of contrast with the ground the funnel takes the text color (`Float.PictureColor`). Only a tag's and an alert's color are their own.

**Sizes.** At 100% the ring is 56 pixels with a funnel of 26 that sits a little low, the ticker 28 high, or 42 as a line of the bar, and the stack's head with a funnel of 18. The funnel is always a whole number of
the screen's pixels and never more than the 64 its file has, so it stays sharp at every scale.

**The ring's colors.** The client draws no arc. `media/ring/arc.tga` is one sixteenth of the ring, white. Sixteen of them lie on each other, each turned to its place and
tinted. They show new ads only, as the number does, each ad under the first of its tags that counts, a tag's parts side by side. Up to sixteen new ads have a part each. Past that
the sixteen are shared out by how many each tag has (the largest remainder), and each tag keeps at least one, unless there are more than sixteen tags: then the busiest have them.
With nothing new the ring is empty, while the ticker and the ring's list keep the latest ads. `tools/make_ring.py` made it ([DEPENDENCIES.md](../DEPENDENCIES.md)).

Choices the design left open:

- The launcher library's menu takes two entries of an addon's own and does not say who opened it. So *Floating buttons* there opens a small menu with the three switches,
  the same for each, in place of a *Turn this off* for the one that was clicked.
- The list hangs on `UIParent` and not on the ring, so it has the size of the interface and is never see-through, whatever the ring's scale and opacity are.
- Before the first ad the list, and the ticker by itself, say *Waiting for ads*.
- The line lies under the ring's near half, so with the ring's opacity turned down it shows through there.
- In test mode everything on the made-up board counts as new, though the window is open beside it. A simulation is the real thing, so its ads are seen as they come.
- A real ad that comes in during a demo counts on the player's own board and moves nothing on the screen.
- The first-run place is over the chat window at the lower left, where the ads used to be.

## The broker

`modules/Broker.lua` makes a second LibDataBroker object beside the launcher, a `data source` named `ChatSorterAds`, for bars such as Titan Panel and ElvUI. It is never given to
LibDBIcon, and it has no switch, since the bar has one ([the deviation](ARCHITECTURE.md#documented-deviations)). `profile.broker` says what it shows, and it reads the same model as the
floating buttons.

**The title** has three views: the *number of new ads* (`14 new`), the *latest ad* (`14 Sampleton: WTS summon...`, the name if the player wants it) and the *new ads by tag* (`Summons 9  Portals 3`, the
busiest first unless `broker.order` says otherwise). After any of them come the alerts that have something new, of the kinds in `broker.alerts`, each in its color. With nothing new it says `0 new`, and by tag `no new tags`, unless addon messages are there, which stand for a tag. The latest ad
stays, without a number, once it was seen. With the addon off it says `off`. A space comes before all of it, since a bar puts the title right against the picture.

- **When it is written.** Only when it changes, and no sooner than a fifth of a second after the last time (`Broker.EVERY_S`), whoever asks: an ad, an alert, a setting or a skin. Every write
  makes each bar draw. Going off, coming back, and test mode coming or going are at once.
- **Letters** are characters, not bytes, and are counted in the ad alone, without the name and the dots. The ad is in plain words (`NS.Fresh.Words`), so the only color codes are the addon's: the
  class's color for a name, or the skin's heading color, a tag's for its name and a kind's for an alert.
- **The list** is the ring's (`NS.FreshList`), toward the middle of the screen, with the tags, the ads or both. The object has `OnEnter` and `OnLeave` and no `OnTooltipShow`, or some
  bars would show two. A bar that ignores `OnEnter` shows no list. It opens while the notification list is open too, where the ring's does not.

**Clicks.** A left click opens the board, or closes the window when the board is on the screen. In the view of the latest ad it opens on the ad that the title says. Shift and a left click go to
the next view. A right click opens a menu with every setting of the title and the list, and Settings. It stays open at a pick, so that the change can be seen on the bar, and what the picked view does not use is gray. While the addon is off a click does what one on the minimap button does: the settings, or its menu.

Choices the design left open:

- During test mode and a simulation the title starts with `TEST` or `SIM`, as the strips on the floating buttons say (preview-mode).
- The icon is the white funnel with `iconR`, `iconG` and `iconB` set to the color it has on the ring. A bar that does not read them shows it white.
- The number of ads has no upper limit in the title, where the ring's stops at 99+.

## The first-run message

`modules/FirstRun.lua` shows one message, once for the account: ads, messages in another script and what other addons print now go to the board, with **Open board** and **Keep ads in chat**, which pauses hiding.
It is a LibKa0s toast that stays until it is answered.

- It waits for the skin picker, which opens at the same login, and while the player is in combat or an instance. Combat or the stand-down takes it down
  and it comes back.
- A press on either button or closing it is the answer, and sets `global.welcomed`. A logout or `/reload` before that is none, so it shows again.
- Someone who found the pause first is not told.
- Without the library it is one line in chat.

The choice is the profile's `paused`, so a profile made later hides ads again. The spec asked for a choice in the settings too: that is Pause hiding.

## Cleaning a line

`NS.Clean.Text(raw, into)` turns a chat line into `{ text, words, set, price, raw }`. The rules
clean their own words with it, and the judge cleans the messages. The steps, in order:

1. The client's codes go: colors, textures, link codes and the raid icon tags. A link keeps its name, and any
   other `{word}` keeps its word.
2. `LFTank` becomes `lf tank`. This one reads the capitals: `LFGuild` is `lf guild`, and `lfguild` stays whole.
3. Lower case, for accented Latin and Cyrillic letters too. Typographic marks, symbols and emoji become
   spaces, and characters of no width vanish. Any other letter is kept as written.
4. Numbers lose their thousands commas. In an amount of gold the spaces and dots between thousands go too, and `1,5g` becomes `1.5g`: `20 000g` and
   `2.500.000g` are one number. A space stays after `lvl`, `level`, `to` or `x`, when another number, a `-` or a `/` stands before it (`1,2,3 500g`, also with spaces after
   the commas), and before a `k` (`key 10 500k`). `000` is never a number of its own, so `up to 20 000g` and `20 000k` are one all the same. What such an amount has in
   front of it is cut off when it is the end of a level range, a key's level or one of a row: `1-60 20 000g`, `+15 100 000g` and `3v3 100 000g` cost 20,000, 100,000 and
   100,000. `up to 1 500 000g` and `500 000-1 500 000g` keep their 1. `1.500k` keeps its dot.
   `20 200g` for twenty things cannot be told from a price of 20,200.
5. The price is the first amount in `g`, `gold`, `k`, `kg`, `silver` or `2g50s`, also as `2g 50s`. A `k` before a rating word such
   as `rio`, `score` or `gs` is not money. A bare `50s` is silver only in a line that sells or buys, and not beside a word of time or level (`in 30s`, `45s cooldown`, `lvl 50s`).
6. All other punctuation becomes a space, except a dot between two digits. So `m+` is `m` and `don't` is `don t`,
   for a rule as much as for a message.
7. `wts`, `wtb` or `wtt` glued to the next word is split off, but `wtsell`, `wtbuy`, `wttrade` and their
   `-s` and `-ing` forms stay whole.

`into` is an earlier answer to fill again, so a busy channel builds no new tables.

## Offer or wanted

`NS.Side.Of(cleaned)` (`modules/Side.lua`) says what an ad does: `"offer"` for one that has something to give, `"want"` for one that looks for
it, or nil. `NS.Store.File` asks it for each ad of a player and keeps the answer in the row, a rule may ask for a side, and learning proposes one.

| Kind | Offer | Wanted |
|---|---|---|
| Items and services | `wts`, `selling`, `for sale`, a tailor `lfw` | `wtb`, `buying`, `lf enchanter` |
| Groups | `lfm`, `lf1m`, `lf tank`, `need a healer` | `lfg`, `tank looking for a group` |
| Guilds | `recruiting`, `lf raiders` | `looking for a guild` |

**The opening words** are two of the shipped lists, `{offers}` and `{wanted}`, which the player can change. English only.

**Who asks who sells is a buyer.** `anyone selling moongem` is wanted and `anyone buying moongem` an offer, whatever else the ad says. Asking for both gives
no side.

**With no opening word** two more lists are asked, `{offer hints}` (`your mats`, `pst for inv`, `tips welcome`) and `{wanted hints}` (`any portals`, `will
tip`). They count only then, since `lf enchanter, your mats` is wanted all the same.

**What follows `lf` or `looking for`** is read by the module itself, up to three words on, small words such as `a` or `good` aside. The first word that says it counts:

- a role, `more`, `members`, `people`, `raiders`, `work` or `customers` is an offer, unless `here`, `available` or `ready` comes after it: that is
  the tank who speaks;
- a number up to four, or one with a role or an `m` on it, is an offer. A larger one is not, and neither is one before `stacks` or `key`;
- a group, a guild, a crafter, a port, a summon or a boost is wanted, whatever comes after it. Only a group or guild right before `members`,
  `recruits`, `players`, `people` or `raiders` is an offer: `looking for guild members`.

- a class is an offer when the ad also names where a group goes, a word of `{dungeon}`, `{raid}`, `{battleground}` or `{keystone}`: `lf mage strat live`. A
  service comes first, so `lf mage for a brd port` is wanted.

With none of them it is wanted, because whoever looks for something wants it. After `looking for` that is a weak sign, which an opening word for the other side
outweighs: a guild that is recruiting is `looking for active people` too. `need` counts only for people and services: `need a healer`, `need a port`, not `need 2
moongems`.

Words for both sides, or for neither, give no side. It is never guessed from the tag or the price, so `Portals to every city, 2g` has none.

Choices the contract left open:

- A class after `lf` alone is wanted, as for a mage with water.
- What another addon prints has no side.
- The board shows the side in a column and in the pane at its right, as a filled chip: light words on dark green for an offer, on dark blue for a wanted ad.
  A tag's chip has an edge and no ground, so the two are never taken for each other. A tag name with no room ends in dots inside its chip.
- The shipped rules now take both sides of their kind (somebody who wants a summon is under Summons too). None asks for a side.

## The script of a message

`NS.Script.Of(raw, conf)` (`modules/Script.lua`) answers `"cyrillic"`, `"chinese"`, `"korean"` or `"japanese"`, or nil. `conf` holds a switch for
each and `share`, from 0.1 to 1. The answer is the largest script that is on, when those that are on make up at least that share of the letters.

`NS.Judge` asks it about each message that is watched ([Judging a message](#judging-a-message)), with the profile's `languages`.

- A message with no byte from 0xD0 up is let through after one search. The rest lose the client's codes first (`NS.Clean.Plain`).
- Numbers, punctuation, emoji, raid icons, full-width signs, marks that stand on a letter and the invisible Hangul filler are no letters.
- A link's name counts, whole, only when it has a letter of one of the four, on or off.
- Beside links, what the sender wrote has to reach the share by itself as well. So `WTS [link in Russian] 5k` is left alone, however long the
  link, and a message of nothing but such links is not.
- A Chinese character, a kana or a Korean letter counts as two, also when its script is off and it only adds to the whole.
- With fewer than three letters of the scripts that are on, counted singly, the answer is nil. A letter with none of the four right beside it is
  left out here, though it has its part in the share: faces such as `(ﾉ◕ヮ◕)ﾉ` are drawn with single ones. `彡`, a stroke in faces, is no letter.
- With any kana in the message its Chinese characters are Japanese. The dot between names (`・`) is punctuation, so it does not make a Chinese
  message Japanese.

## Regex conditions

`NS.Regex.Compile(pattern)` answers a compiled pattern, or nil and a sentence saying what is wrong and where.
`NS.Regex.Find(prog, text, maxSteps)` answers the first and last byte of the first match, as `string.find` does.
The rules call them, on the cleaned text.

What a pattern may hold: plain characters, `.`, classes (`[a-z]`, `[^0-9]`), `\b \d \w \s` and their opposites
`\B \D \W \S`, groups, `|`, `? * + {m,n}`, `^` and `$`. A `\` before any mark makes it a plain character. A match
is the one Python's `re` finds: the leftmost, repeats taking as much as they can, choices tried in the order written.

Choices, and where they differ from Python:

- Case is ignored, for the letters the cleaner lowers: ASCII, accented Latin and Cyrillic.
- `.` and a class take a whole character, never half of one. Every character outside ASCII counts as `\w`,
  because the cleaner leaves only letters there. `\d` is `0` to `9` alone.
- `$` holds only at the very end, and `\B` holds in an empty text (as in Python 3.14).
- `(?:...)` is read as a plain group. Everything else that starts with `(?` is refused, and so are back-references,
  `*?`, `*+` and unknown letters after a `\`: each is an error with a message, never a different meaning.
- A `{` that holds no numbers is a plain character. A pattern is at most 500 characters.
- A pattern that can take nothing, such as `a*`, finds an empty match in every text: the last byte is then one
  before the first. `modules/Rules.lua` turns that away.

**Steps.** Each part tried is one step, and so is each character a repeat takes. After 5,000 (`NS.Regex.MAX_STEPS`)
`Find` answers `nil, nil, "steps"`. Places where a match cannot start are skipped and cost nothing, and a pattern
that starts with `.*` is tried once a line, so ordinary patterns stay well below the limit on the longest message.
`NS.Regex.Spent()` answers what the last `Find` cost: its steps, and one for each place it looked at.

**What a match needs.** Compiling also notes the plain text a pattern cannot match without: `\b(wts|selling)\b.*\bport` needs
`port`, and `wts` or `selling`. `NS.Regex.MayMatch(prog, text)` answers false when some of it is missing, at a small part of the
cost of `Find`. It never turns away a text that has a match. The text has to be in lower case, as the cleaner leaves it.
Of a choice only one need of each way is kept, the longest, so `(want to buy|want to sell)` turns away more than `want to (buy|sell)`.

**Compiled once.** `Compile` keeps what it made until memory is wanted, so a change to one rule does not compile every pattern again.

The cleaned text holds no punctuation but the dot in a number, so a pattern that asks for a comma or a `+` never matches.

## Rules

`NS.Rules.Match(cleaned, channel)` answers every rule a message matches, in the rules' order, as `{ { rule, why } }`; `why`
holds the words that did it, one for each group. The judge calls it. A message no rule matches gets one
shared empty table, so it costs no memory.

**Two kinds of line.** A rule looks at what players say or at what other addons print, never both (`source`). `Match` asks the first kind and
`NS.Rules.MatchAddon(cleaned, addon)` the second, in the same way, each over an index of its own. An addon rule may name addons, by folder, and then counts only for
those; without an addon to go by, as in the tester, it counts for every one. It may do without words: then it takes every line those addons print, but for
the words it leaves out. A phrase it leaves out has to stand within one part of the line (`NS.Clean.InOnePart`): "0 failed" does in "12 read, 0 failed" and not in "skipped 0, failed 3". A part
ends at punctuation, at a dash that stands alone, and after the number of "read:0". A phrase with such a sign in it, "SampleAddon: ready", is
left out wherever its words stand together. Players write commas and dots anywhere, so for them punctuation says nothing. Learning looks at no addon rule.

**What matches.** At least one term of every *any of* group, and none of the *none of* terms. A term is cleaned as a
message is, then has to stand in the text as whole words; a phrase is its words in order, next to each other. A rule with
channels counts only there, but without a channel to go by, as in the tester, it counts everywhere. A rule may ask for [a side](#offer-or-wanted) (`cond.side`);
an ad with none then does not match. A regex may have *none of* terms and a side too; they are asked after the pattern has matched.

**What never matches.** A rule for players with no words, only words to leave out, or a group whose terms all come to nothing (an
empty or missing list, only punctuation). A regex that can match nothing at all is refused, since it would match every
message. A missing list beside other terms only drops out. `NS.Rules.Problem(id)` says which it is.

**The text form** (`modules/RuleText.lua`), as in `{selling} / cheap + {summon} -lf`:

- `/` is or, `+` is and, `-` in front of a term leaves it out. Spaces around the signs do not matter, and a `-` inside a word is
  part of the word.
- Two terms need a sign between them, so `dire maul` without quotes is an error, never a guess.
- A phrase, and anything holding a sign, goes in quotes; `""` inside quotes is one quote. `{name}` is a list.
- `{price}` is any price, as cleaning finds it: `5g`, `50 silver`, `2.5k` ([Cleaning a line](#cleaning-a-line)). It always means that, so a list
  cannot be called `price`, in capitals or not. It is offered among the word lists (`NS.Rules.MeansPrice`).
- Words to leave out may stand anywhere, and `+ -lf` means the same as `-lf`. `a / -b` is an error.
- `=offer` or `=wanted` asks for that side. It may stand anywhere, once, and is written at the end. Without it either side matches. A word that begins with
  `=` needs quotes.
- `Parse` answers an error with the character it is at. It checks the writing only; an unknown list is `Problem`'s to report.
- `Format` leaves out the builder's empty rows. A regex condition has no text form.

**The index.** Each rule that is on is filed under the words of one of its groups, the group whose words the fewest rules
share. So fifty rules that all begin with `{selling}` are not tried on every `wts`. Regex rules have no words to file, so each is
asked about every message, but only run when the text it needs is there. A rule that asks for nothing but a `{price}` is tried on the messages that have one. The index is built again on the first message after a change.

**The step limit.** A regex that runs into it three times in a session switches its rule off until the next login:
`RULE_STOPPED` is sent and `NS.Rules.IsStopped(id)` holds. Nothing is saved, and changing the pattern starts afresh. Only
`Match` counts, and not when it is told the message was seen before; `NS.Rules.Compile` and `NS.Rules.Test`, which try a condition without saving
it, do not. The second answer of `Match` is true when a pattern was given up on or left out, so that a rule may be missing.

**Steps for one message.** All patterns together may cost 8,000 steps on one message (`NS.Rules.PATTERN_STEPS`), so that many of
them cannot slow a busy channel. They are tried in the rules' order, and past that the rest count as no match for this message. A
pattern cut short by this is not at fault and is not counted against its rule. The diagnostics report says how many messages it
happened to. Word rules are never affected. No shipped rule is a pattern, so nothing that is said in chat can switch one off.

## The shipped rules

The words in `defaults/Rules_Shared.lua` and `defaults/Rules_Forever.lua` were counted in one player's chat log of WoW Forever, public channels only, and
filled up with the common short names of dungeons, places and crafts. No message, player or guild from it is in this repo. Of the rules for Retail alone,
those for runs that are sold and for `lfc` come from a small Retail log. It had next to no groups, orders or goods. The group rules (`group_calls`, `group_lfg`, `group_roles`) and
`crafting_mats_wts` are therefore those of WoW Forever, and the words for battlegrounds, jewelcrafting, inscription and orders are common ones, not counted ones. Summons, portals, food, lockboxes and
the names of the old dungeons stay with WoW Forever: nobody sells or asks for those on Retail.

**How well they do.** The log had 581 different messages in 3,260 lines. Its people were split in two halves: the rules were written on one half and
measured on the other, judged by hand. The placeholders had 58% of that half's messages tagged, 8% of these wrongly; the first real rules 80%, 1.3% of
these wrongly. What that half still showed then went into the rules as well, which gives 84% of its messages and 97% of its lines, so those two figures are
no longer from messages the rules had not seen. The rest is talk and a few ads. The Retail log is small, 49 different messages in 755 lines, so all of
it was read: 36 of the messages and 98% of the lines are tagged, and what is left is talk, one ad with its words run together and one request for a guild. No message was kept apart to test on, so how well the Retail
rules do on other chat is not known. On the newest log of WoW Forever, 882 different messages in 5,422 lines, 77% of the messages and 96% of the lines are tagged. Of the half
kept apart it is 75% and 95%, and 2.7% of the tagged messages there wrongly. How it is done again with more log, and what came of each run:
[chatlog-rules.md](chatlog-rules.md).

Choices behind them:

- **An ad missed is better than talk hidden.** Outside `wts`, `wtb` and their kind a rule needs two signs, such as `{summon}` with `{selling}`, `{calls}` (`pst`,
  `inv`, `tips`) or `{place}`, and leaves out `{talk}`: words such as `where`, `he`, `lol`, `trainer` or `i got`, which people use when they talk about a thing. Few of the
  log's lines were talk, so `tests/test_defaults.lua` holds made-up talk as well.
- **An opening word is enough.** With one of the `{trade words}` (`wts`, `wtb`, `wtt`, `whisper me if you want to buy` and the like) or `lfm` an ad is one, whatever else it says, so those
  rules do not leave out `{talk}`. Goods leaves out every service, so each service has a rule for its opening words beside the one for plain words. `selling`,
  `lf` and `lfg` stand in plain talk too and count as plain words.
- **So do `for sale`, `want to buy`, `want to sell`, `looking to buy` and `looking to sell`** (`{trade phrases}`): "do you want to buy a boost or run it ourselves".
  Beside a word of a service they count as `selling` does, without `{talk}`. For anything else (`goods_phrases`) `want to` has to begin the message, after `hey` or
  `anyone` at most (`{opens with}`, a list that counts only there), and no `a` or `the` may follow: "want to buy sample ore" is an ad, "looking to buy a new chair" cannot be told from talk and stays in chat.
- **A price makes an ad of them.** "I want to buy sample ore, 5g each" and "Sample Blade for sale 20g, dont be shy" are goods although they hold words of talk
  (`goods_priced`), unless they say that the price is only talked about (`{price talk}`: `but`, `why`, `i saw`, `need`, `keep buying`, `not sure`). Each service has a rule of the same kind: a word of the
  service, one of the phrases and a `{price}`, in any order. So have goods with a craft's or a service's word in their name (`goods_craft_priced`, `goods_service_priced`), where
  `selling` and `buying` count too.
- **A word of talk may be part of a name or of an ad.** "Elixir of might", "short sword", "just dropped" and "crafted it myself" are no talk, so such a word is only left out with
  the words beside it: `you might`, `im short`, `i dropped`, `do it myself`. At the beginning it is enough by itself (`{talk opens}`, a list that counts only there): "so many capes for sale" is talk,
  "patterns for sale, too many to list" is an ad. A word with an apostrophe stands in these lists both ways, `didnt` and `didn t`. Every rule that leaves out `{talk}` or `{price talk}` leaves out this one too. Where a line can be read either way, it stays in chat.
- **People ask questions about a craft.** For enchanting and crafting `tips`, `fast` and `free` alone are no sign of an ad; `tips welcome` and `pst` are.
- **Junk blocks, so it is the most careful.** It asks for a gold phrase and for a sign of a seller (`fast delivery`, `www`), and never takes an ad with a trade
  word: punctuation is gone by then, so `linen, cheap, gold only` holds the words `cheap gold`. No such ad was in the log, and some will be missed.
- **`sum` is slang for some**, so without a trade word it needs a place and somebody who asks or answers.
- **An ad needs no opening word.** `Ratchet summon, 5g, inv me` and `any summons to Kargath` are found by their signs.
- **One kind is one tag.** A summon, a portal, water, an enchant, a craft or a boost for sale is not under Goods as well, or Goods would
  be mostly summons. A pattern, a carry bag or a rune of portals is Goods, though it has a craft's or a service's word
  (`{craft goods}`, `{service goods}`). They too have a rule for the opening words and one for plain words.
- **What is made for somebody is not Goods**: with `my mats`, `your mats` and the like (`{whose mats}`) beside `wts` or `wtb` it is Crafting. `fiery` or
  `agi gloves` stand in the names of items too, so they are an enchant only beside those words (`{enchant short}`).
- **An enchanter's ad is Enchanting and nothing else.** One that begins with the craft (`enchanter opens`) may offer ports or food at its end; that is an extra. A mage who names enchanting among
  other services keeps every tag.
- **Who looks for an enchanter wants an enchant** (`enchanting_wanted`), also when they name the recipe; `enchanting` leaves recipes out, since those are goods.
- **What only an ad says needs no check for talk.** `summons_open` ("available now", "inv for summon") and `lockboxes_free` ("free opening") take a line whatever else is in it.
- **Gold for another game's gold has no tag**, nor has a kiss for the new year: both stay in chat.
- **A sleeping bag tour is a summon**, and needs an opening word, somebody who looks for one or a call: people talk about the quest as well.
- **On Retail a sold run is not Goods.** Mythic+ and leveling runs (`{runs}`) and a raid that is sold (`{raid sales}`, `{raid runs}`) are Boosts, also from a team that
  only says what it offers (`{raid sales}`). They are not under Mythic+ or Raids & delves as well: those two show once, as Groups does, and with both tags a sold run would be in chat again. `lfc`, `lfrc` and a recraft wanted are Crafting. `m0` alone also says where an
  item drops, so it counts only as `m0 runs`, `m0s` and the like.
- **`looking for` is talk as well** ("looking for the raid entrance"). On Retail a group in those words needs somebody it asks for (`{company}`), while `lf`, `lfm` and
  their kind are enough by themselves.
- **Raids and battlegrounds are Groups** on WoW Forever, which has no tag of their own. On Retail battlegrounds and arenas are Groups, and a group for a key or a raid has its own tag and not Groups. Groups show once, so these rules may be a little wider.
- **A guild's ad is Recruiting**, a guild that looks for people for one run is Groups.
- `lf` with only the name of a thing matches nothing: nothing tells it from talk but the name.
- The log had no kind of ad that is common and has no tag, so there is none more. A buff or a layer looked for, a quest shared and begging were rare.

## Judging a message

`NS.Judge.Message(msg)` answers a verdict: `{ tags, show, hidden, filed, row, muted, known }`. `show` is the chat setting that
won, and `hidden` says whether chat hides the message this time. `modules/Listen.lua` calls it. The steps:

1. A message with any secret field passes, unread and unremembered.
2. A line judged before gets the same verdict, so three chat windows count it once. The latest 512 line ids are remembered. Id 0
   is the client's "no line" and is never remembered.
3. Chat that is not watched passes.
4. A muted sender's message is hidden, counted on the mute and not filed.
5. The text is cleaned and matched against the rules, and the language filter looks at the raw text (`NS.Judge.ScriptOf`,
   [The script of a message](#the-script-of-a-message)). It gives the tag Other languages, `NS.Judge.LANGUAGE_TAG`, beside those of the rules. With
   neither a rule nor the filter the message is filed without a tag and passes: chat shows it, and learning reads it. A repeat of a row the player tagged by hand goes by that
   row's tags instead.
6. It is filed (*Filing a row* below).
7. The row's tags decide: any *block* hides, else *show*, *show once*, *hide*, in that order. *Show once* shows a row that
   chat has not shown yet, and again after 30 minutes without it (`NS.Judge.QUIET`), counted from the last time it was said. A
   row that was hidden so far, because its tag was on *hide*, is shown the next time it is said.
8. A message of yours, a friend's, the guild's or the group's is filed and never hidden, whatever the tags say.

**The seam.** The judge asks the client nothing. `NS.Judge.SetSeam{ watched, known, now }` hands it three functions: whether a
message's chat is watched, whether its sender is `"self"`, `"friend"`, `"guild"`, `"group"` or `"unsure"`, and the time. `now` has to go on
counting between sessions, because rows are saved with it. Without a seam every message passes. `known` is asked for every
message that is read, before it is filed.

**The clean text** is a second answer, there only when the message was read now and good until the next one. A message that got no
tag comes with it, which is what learning reads.

**The language filter** reads nothing while its tag is removed or every script is off. Its tag starts on *block*, so a message that a rule
matched too is hidden, and listed under Other languages alone. What other addons print is not looked at.

Choices the spec left open:

- A mute holds for a friend, a guild member or someone in the group too, since the player chose it. It never hides the player's
  own messages.
- A row whose tags the player changed is judged by those tags.

`NS.Judge.AddonLine(msg, keep)` does the same for a line another addon printed, with the addon rules and without the language filter, mutes, known senders and
alerts. A hidden value in it is turned away first. `keep` is for a line that has to stay in chat ([Addon lines](#addon-lines)).

## Filing a row

`NS.Store.File(msg, cleaned, tags, now)` adds a message to the board. It is a repeat when the same sender has a row with at least
80% of the same words: the different words both hold, over the different words of the longer one. So a changed price in a line
of five words is a repeat, and another city in a line of four is a new offer. For a long ad, both with at least 15 different words, of the same side and with the same tags, 70% is enough: its
seller keeps most of it when they word it anew. Two long ads of one seller that differ in the raid alone are then one row, which shows the newer. The closest row wins. Only the sender's 50 latest rows
are compared. A call for a group (`{looking}`) that names another role or class than the row is never a repeat: "LF1M tank" and then "LF1M healer" is news, and
show once would have hidden it. "tank" and "tanks" are the same. A row older than ads are kept is no match either.

**What an addon prints** is a repeat only when it is written the same, colors included, however far back. Once hidden, a word that is not on
the board could be read nowhere. An addon has at most 500 rows (`MAX_ADDON_ROWS`), and its oldest makes room, so that one which prints a new line every
second does not push the players' ads off the board.

**What only the language filter took** is plain talk as often as it is an ad. At most 500 rows have its tag and no other (`MAX_LANGUAGE_ROWS`), the oldest
going first. A row with a script and no tag at all, as removing the tag leaves it, is one of them. They have that room beside the 2,000 of the rest, so neither takes a place from the other. A row keeps the script it was found in as `script`,
and `NS.Store.ScriptCounts()` counts the board's rows by it.

**What no rule took** has no tag (`NS.Store.IsLoose`) and is listed under Unfiltered alone. It is never a repeat of an ad, whose tags it would take away, but for one the player tagged by hand;
an ad may be a repeat of it, and then it has the ad's tags. It is looked back at apart from the ads, 50 rows each, so a player's talk does not come between an ad and its repeat. At most 1,000 such rows are
held (`MAX_LOOSE_ROWS`), beside the rest, so no ad goes for them. When a suggestion is accepted, the held messages take the place of their rows here (`NS.Store.DropLoose`). Nothing of them counts as new and none raises
an alert. An addon's line that no rule matches is not filed.

A repeat raises the count, adds the channel and moves the time. The row then holds the newer text and price, and the tags the rules
give now, unless the player changed them (`NS.Store.SetTags`). Its side is the newest message's, also when that has none.

At most 2,000 rows are held, those 500 and those 1,000 aside; the one not seen for longest makes room. Each row that does is announced. `NS.Store.Prune(now)` takes out what is older than
`global.keep`; the listener calls it some seconds after the login and every five minutes out of combat, and `NS.Store.ApplyKeep` when the setting changes. `NS.Store.PruneOthers(now)` does the same for
the saved boards of other realms and factions, after the login and when the setting changes. `NS.Store.Query` answers the rows for the board, newest first. It leaves out muted players'
rows, which return when the mute is lifted, and blocked rows unless a tag that blocks them is asked for. Beside the rows it answers how many each tag would list, and how many there would be without one.

## Learning

`modules/Learn.lua` looks for messages that keep coming and that no rule matches, and suggests a rule. It never adds one, hides a line or
changes a tag by itself. The listener hands it each message that got no tag (`NS.Learn.See`), once, so none that the language filter takes.

**What it reads.** The game's channels, players' own channels, say and yell, while they are watched. Guild, party, raid and system lines
are left out even when they are watched. So is everyone `NS.Compat.KnownSender` names, and a sender the client does not identify.

**What it holds.** The last 500 different messages, for this session: what a sender says again, with 80% of the same words, is one
entry with its times. And up to 2,000 phrases with the latest 50 times each was said, which are saved. Who said them is known for
this session only, so after a login a phrase needs its different players anew.

**Which phrases count.** One to three words in a row that start and end with a word worth looking for. The first may be an opening word
(`wts`, `wtb`, `wtt`, `lf`, `lfm`, `lfg`, `lfw`, `lf2m`). Common English words such as `where` or `cheap` do not count as one, and a phrase
holds no number, price or name of its sender. A single word counts after an opening word or beside a price, past a number:
`wts 5 moongem`. A phrase is counted from the second time it turns up within 250 to 500 messages, so that the many said once
do not push out the rest.

**Looking for suggestions** (`NS.Learn.Step`) starts once a minute, out of combat, when something came or a rule, a limit or the language filter changed, and does about 1 ms a frame until
it is done (`NS.NewStepper`). A fight makes it wait. It drops what a new rule matches or the filter takes now, with the suggestions about it, clears old and rare phrases, and then collects:

- **The same ad:** a sender's entry said often enough within the window. The rule asks for up to three words that were there every time,
  the ones rarest among the messages held.
- **The same kind of ad:** a phrase said often enough by enough players within the window, together with its other spellings.
  Two phrases are spellings of one when one word differs by one letter, starts with the same letter and has at least four letters, five
  when a letter is changed and not added. Each has to be seen twice. At most four are offered.

**What a suggestion would catch** is measured on the messages held. One looks like an ad when it has an opening word or a price, it begins
with a word of the list for the side the suggestion asks for, its
sender said it as often as the limits ask of the same ad, or someone else said nearly the same in five words or more. The others are ordinary chat, and their
number is `alsoCatches`. With more ordinary messages than ads, or no ad at all, nothing is offered, and an open suggestion is taken back.
So a question that many people ask, even two or three times each, is not suggested.

**The side.** When all the ads a suggestion would catch are [offers, or all wanted](#offer-or-wanted), its rule asks for that side, and an opening word that says no
more than that is taken out: `wts moongem` becomes `moongem =offer`, which finds `selling moongem` too. The words stay as they
were when the side would catch more ordinary chat than they do: `mage =wanted` finds *is anyone looking for the mage trainer*, `lf mage` does not. Talk that
is on a side counts as ordinary, so the card warns of what comes later. `lf` stays in `lf tank`, since alone it would read as wanted.

**Which ones are offered.** The strongest first, by ads less ordinary messages, then the longer phrase. One is left out when at least half
of its ads are caught by a suggestion that is open or was put away. At most ten are open; a stronger one takes the place of the weakest.

**The tag** is the one whose rules share the most words with the suggestion and with at least half of its ads. An opening word counts
half. Without a word in common a new tag is proposed, with the suggestion's name.

**The answers.**

- `NS.Learn.Accept(id)` saves the player's own rule, makes the tag if need be, and files the messages still held that it matches, at the
  times they were said. `Accept(id, item)` does it with the rule as the player edited it.
- `NS.Learn.Dismiss(id)` is *Not now*: it comes back once it has been said again as often as the limits ask, counted from the answer.
- `NS.Learn.Dismiss(id, true)` is *Never*. `NS.Learn.Never()` lists them and `NS.Learn.Allow(id)` takes one off.
- Open suggestions go when their last ad is older than ads are kept, and what is that old is not offered until it is said again. With ads kept for this session only they are not saved.
  A change of that setting holds for them at once (`NS.Learn.ApplyKeep`, which `NS.Store.ApplyKeep` calls).

**The limits** are the five settings in `global.learn`, read at every search, so a change holds for what was already counted.
`NS.Learn.Limits()` keeps each within `NS.Learn.LIMITS` and never lets the players exceed the messages. `NS.Learn.SetOn(false)` turns learning
off and clears all but the *Never* list, which is the player's. The Chat page's Learning tab sets all six, and `/cs learn` the switch.

**No sender is saved.** Their name never becomes part of a phrase or a rule, and an example shows `...` for it. On WoW Forever a name is two
words, and each of them counts. So does a longer word that holds one of four letters or more: a player named Port never adds to `portal`. Another player's name in a
message cannot be told from any other word.

## Two worlds

Test mode and the simulator show ads that are made up, on a board where every button works. What is done there is not kept, and the
player's own board is untouched. `core/World.lua` does this for both.

**What a demo has of its own:** the rows, the mutes, the rules, tags and lists, the tags' chat settings and alerts, the addons' chat
settings, what learning holds and suggests, the notifications, what is new on the floating buttons and the broker, and what is picked, open or half written in the window. The modules
that keep these read their saved data through `NS.World.Db()`, which is `NS.db` or, during a demo, a table with the same parts that no
SavedVariable knows. Their session tables they hand over with `NS.World.Hold`, and a page's with `HoldPage`, as one function that puts one
set in and answers the other. A demo ends by putting the player's sets back; the rest is dropped.

**What a demo starts from.** Test mode copies the player's rules, tags and their settings, so the made-up ads look as theirs would. A
simulation starts from what is shipped, so that its steps come out the same for everyone. Both watch every public channel and are not
paused, whatever the player's settings.

**Real chat goes on.** A line from the client, what another addon prints, and the timers that prune rows and look for suggestions run through
`NS.World.Live`: the player's sets are put in, the work is done with the client's own answers, and the demo's come back. So a real ad is hidden by
the player's own rules, filed and saved, and is on the board when the demo ends. If the player asked to be told about it, its toast shows
during the demo too.

**Settings are settings.** What is on the settings pages, how the window stands, and `/cs` commands that change a setting are kept, during a demo as well. Turning
learning off clears the player's own learning, not the demo's. `/cs mute` during a demo mutes in the demo, and says that it does not last.

Before one world gives way to the other, what was just tried or typed (a tag's color, the search) is taken in where it belongs, and menus and open
questions are closed (`BEFORE_TURN`). A tag's name that is not saved yet stays with the world it was typed in: the player's is there again after the demo, a demo's is forgotten. After it everything on the screen is drawn again (`AFTER_TURN`). The diagnostics report is always about the player's own.

## Test mode

`NS.ToggleTestMode` is the one handler behind `/cs test`, the launcher entry and the settings checkbox. It opens
the window under the test strip, and closes it again at the end if it was the one that opened it. Combat, the
stand-down, *Reset all settings* or a second toggle ends it. Each change is sent as `TEST_MODE_CHANGED`. It cannot start in combat or
while a simulation runs. The first-run skin picker turns it on as its preview.

`modules/Demo.lua` fills it: an ad for every shipped tag of the client, offers, wanted ones and some that show neither, one said many times, one that is blocked, one in Russian that the language filter takes, a few older than an hour, a long one, one with an item's
link and one with raid signs, one from a channel players made, an addon's lines, one for each of the three shipped tags of theirs, two muted players, a suggestion, and a notification of each kind.

## The simulator

`modules/Sim.lua` hosts LibKa0s-Sim-1.0 (`/cs sim`, the launcher's Sim mode, the settings checkbox). A start is refused while the addon is off, in test
mode, in combat, in an instance and in a group. `modules/SimScenario.lua` has the scenarios:

- `chat`, *A busy trade channel*: three ads, one of them again, a group said twice, a friend's ad, a gold site, an ad with an alert, an addon's
  two lines, one of which stays in chat as an error, a muted player, and then six messages no rule knows, from which learning suggests a rule.
- `empty`, *The empty window*: the window with nothing on the board yet.

A step invents the line and its sender, never what comes of it. `NS.Sim:Fire` hands it to `NS.Listen.Simulate`, which takes it in as the client's own are, by
the event and then by the filter, and everything after that is the real thing. Each step says in the sim panel how many lines there were and how many chat would hide.
An addon's lines go through `NS.AddonLines.Simulate`; they stand in no window, and one that would be hidden counts as taken out. `Compat.KnownSender` has a provider that knows the made-up players: one is a friend.

Choices the plan left open:

- The made-up messages are data, as a line in chat is, so they are not translated: the shipped rules look for English words.
- The people are LibKa0s-Sim-1.0's. Without the library test mode shows the ads without a name, and there is no simulator.
- Whisper, Invite and Better Who on a made-up ad only print a line that the player is made up (`modules/Board.lua`). `core/SimSetup.lua`'s guarded members stand behind that in a simulation.
- A toast for a made-up ad begins with `TEST:` or `SIM:`, and goes when the demo does. *Open board* on a real ad's toast during a demo says that the board is back when the demo ends.
- A simulation never folds, unfolds or resizes the window, since that would be saved. It opens the suggestions page only when the window is not folded.
