# Settings panel — Ka0s Chat Sorter

| Page | Covers |
|---|---|
| Ka0s Chat Sorter (landing) | The logo, the tagline and the slash commands |
| General | Master controls, the pause, how long ads are kept and the ways to the window's tabs, the fade and the tool windows' size, the skin and the key binding |
| Chat | Which chat is read, channels by name, who is never hidden, and learning |
| Notifications | What the minimap button tells you about and in which color, the message on the screen and the sound |
| Floating buttons | The ring, the ticker and the tag stack: which are on, how they look, when they show and which tags count; and what the broker says |
| Profiles | AceDB profiles |

## The tree

- **Ka0s Chat Sorter**: the landing page (options-ui-§5).
- **General**
  - *Master controls* (options-ui-§15): Enable Ka0s Chat Sorter, Master scale, Master opacity, Lock frame,
    Minimap button, Test mode, Sim mode, Debug console; then Reset position and Reset all settings. No General
    visibility row, because only the player opens the window.
  - *Ads*: Pause hiding (the profile's; `/cs pause` and *Keep ads in chat* are the same switch) and Keep ads for (account-wide); then buttons to the board, the rules, the
    tags and the muted players. Those are edited in the window only.
  - *Window*: the fade, and the size of the library's own windows (options-ui-§24).
  - *Skin*: the Appearance tab (source, skin, scope, font, texture, outline).
  - *Keybindings*: Toggle Chat Sorter window (options-ui-§20). No key is set by default.
- **Chat** (`settings/Pages.lua`, its rows in `settings/PageRows.lua`)
  - *Watched chat*: a switch for each kind of chat, under Public chat and Guild, group and system; then Channels by name: a box to add one (AceGUI's own, stored on Enter: a settings page has no save box, options-ui-§36), and
    a switch for each player channel you are in and each you added, with Remove where it was changed. Between them, Right-click menu: Show Filter and Mute in the chat menu.
  - *Never hidden*: Friends, Guild members, Group members.
  - *Learning* (account-wide): Enable learning; The same ad: Repeats, Repeats within; The same phrase: Messages, Different players, Messages
    within.
- **Notifications**
  - *General*: for each of the four kinds a switch and its color; Show a message on the screen and Play a sound, for an ad you want; Open tags and
    Open rules, where alerts are set.
- **Floating buttons** (its rows in `settings/FloatRows.lua`)
  - *General*: Show the alert dots; Join the ring and the ticker, which waits for both of them; Side of the ticker, which waits for that; Tags that count, a switch for each tag but those that only
    rules for other addons give and no player's ad on the board has, since what addons print never counts.
  - *Ring*, *Ticker*, *Tag stack*, each: Look (Show, scale, opacity, the ticker's width, the tag stack's growth direction), What it shows (the ring's number and list; the ticker's
    name and how long it keeps an ad; how many tags the stack has and in which order), Animation (which, its length, how often and how strong; the last three are gray with none; each change plays it once), When it shows (its lock, Fade when quiet, Hide in combat, Hide in
    instances); then Reset position. All but Show wait for Show. While the ticker is joined to the ring its scale, opacity and all under
    When it shows are gray, each tooltip says why, and a line takes the place of its Reset position.
  - *Broker*: Title (what it shows, the letters of the ad, its player's name, how many tags), Alerts in the title (a switch for each kind, gray while the
    Notifications page has it off), List (what it shows, how many ads, its width, the order of the tags). The letters and the name wait for the latest ad as the title, the
    tags for the tags, and the ads for a list that has them. There is no switch for on or off: the bar addon has one.
- **Profiles**: AceDBOptions.

## The launcher

The minimap button and the broker object (`core/LauncherSetup.lua`). Left-click opens the settings. Right-click
opens a menu with Enabled, Locked, Test mode, Sim mode, Show window, Notifications, Floating buttons, Open settings and Open skin selector. Notifications runs `/cs alerts`' handler. Dots on the
button and the launcher's text on a bar count what is new ([data-flow.md](data-flow.md#notifications)). Show window, `/cs toggle` and the key
binding run one handler, `NS.Window.Toggle` (launcher-§6). Floating buttons opens a small menu with a switch for each of the three
(`NS.Float.OpenSwitches`). A right-click on any of the three opens this same menu. The Minimap button row shows and hides it.

## Whose a setting is

Each tab of the three pages says it in its first line, and the Ads tab under each of its two headings. An account-wide setting (`global.*`) also
says so first in its tooltip. *Reset all settings* resets the profile, so it leaves those alone; the Chat page's own Defaults resets the learning
settings, and says so.

| Account-wide | With the profile |
|---|---|
| Keep ads for, Enable learning and its limits, the Minimap button, whether the first message was answered; and, in the window, the rules, tags, lists and mutes | everything else, what chat does with a tag and which tags and rules alert included |

## Choices

- There is no page for the window. Its only setting was which of two sizes it had, and there is one now. The buttons that page had are on the Ads tab.
- Defaults on the Chat page asks first, because it empties the list of channels and because its learning settings are every profile's. The
  Notifications page's does not.
- The language filter's switches and share are set on the window's Tags tab, under *Languages*, beside the number of ads each script has. The Chat page
  does not draw them, though its Defaults resets them, which its tooltip and its question say.
- What chat does with other addons' lines has no page here. The rules for them are on the window's Rules tab, among those for players, and *Hide* or *Show* for one
  addon is on the Tags tab under *Other addons*.
- A player channel you are in is listed by itself and goes by Player channels, which is on, until its box is clicked.
- A channel added by name starts as the opposite of Player channels: that is what one is added for.
- Never hidden is three switches and no list of names. Whoever is known in two ways stays in chat while either is ticked. Your own messages, and a
  line whose sender the client does not name, have no switch.
- Different players is never more than Messages. It follows when Messages is lowered, and cannot be raised past it.
- A shorter Keep ads for asks nothing, though it takes older ads off the board at once. They would be gone within days at most anyway.
- Floating buttons has a tab for each of the three, so that none has to be read past. Its Defaults leaves them where they were dragged, as Reset position is for that.
- The broker's settings are on the Floating buttons page, since it shows the same things and *Tags that count* holds for both.
- What an open window shows follows every one of these at once.

## Fixed by design

What a player can see, or the addon decides, that has no setting (options-ui-§27).

| Element | Where | Fixed value | Why | Re-open when | Ruled |
|---|---|---|---|---|---|
| Whispers | `modules/Listen.lua` `EVENTS` | never read | A rule of this addon, and the reason there is no switch | never | 2026-12-30 (the owner's spec) |
| How alike a repeat is | `modules/Store.lua` `SAME` | 80% of the words, 70% for an ad of 15 words or more; for an addon's message, all of it. A group call that names another role or class is never one | The spec's number, and what a change to it does is hard to see. An addon's message leaves chat, so none may be lost in another | Offers are merged that should not be | 2026-12-30 (the owner's spec) |
| Show once shows again | `modules/Judge.lua` | after 30 minutes of quiet | The spec's number | A player asks | 2026-12-30 (the owner's spec) |
| The same ad alerts again | `modules/Notify.lua` `AGAIN_S` | after 30 minutes | As above | A player asks | 2026-12-30 (builder's call) |
| The most ads held | `modules/Store.lua` `MAX_ROWS` | 2,000 | It bounds the saved file and the cost of a search | The board is seen to run full | 2026-12-30 (the owner's spec) |
| The most rows of one addon | `modules/Store.lua` `MAX_ADDON_ROWS` | 500 | One that prints all the time would push the players' ads off the board | An addon is seen to lose rows that matter | 2026-12-30 (builder's call) |
| The most rows of the language filter alone | `modules/Store.lua` `MAX_LANGUAGE_ROWS` | 500, beside the 2,000 ads | It files plain talk too, which would push the players' ads off the board | Rows that matter are seen to go | 2026-12-31 (builder's call) |
| When an ad is dimmed | `modules/Board.lua` `OLD_S` | an hour after it was last seen | Part of how the board reads | A player asks | 2026-12-30 (builder's call) |
| Where the messages on the screen show | `modules/NotifyToast.lua`, `modules/FirstRun.lua` | the top of the screen; the first message a little above the middle | They last seconds, or are seen once | A player asks to move the toast | 2026-12-30 (builder's call) |
| Which sound | `modules/NotifyToast.lua` `soundKit` | the game's whisper sound | It means the same: somebody has something for you | A player asks | 2026-12-30 (builder's call) |
| Board filters and order | `modules/Board.lua` | last for the session | They are a look at the board, not a preference | A player asks | 2026-12-30 (builder's call) |
| The picture on the floating buttons | `modules/Float.lua` `MakePicture` | the funnel | The owner picked it from a gallery | The owner wants another | 2026-12-30 (the owner) |
| Their colors | `modules/Float.lua` | the skin's: accent, window background, border, text | They have to go with every skin, and a tag's color is set on the Tags tab | A player asks | 2026-12-30 (the owner) |
| When they count as quiet, and how far they fade | `modules/Float.lua` `QUIET_S`, `QUIET` | after 30 seconds, to 40% of their opacity | Part of how they read | A player asks | 2026-12-30 (builder's call) |
| How wide the list on the ring is, and how long it and the broker's wait for the mouse | `modules/FreshList.lua` `WIDTH`, `GRACE_S` | 380 pixels, 0.3 seconds | Enough for an ad's first words, and for the way from the ring to it | A player asks | 2026-12-31 (the owner) |
| How high the bar's line is, and what its two lines have | `modules/FloatTicker.lua` `LINE_H` | 42 pixels: the ad, and under it the name and the tag | It stays inside the ring's 56 | A player asks | 2026-12-31 (the owner) |
| How far a name gives way on the ticker by itself | `modules/FloatTicker.lua` `NAME_W`, `NAME_LEAST` | from 90 to 50 pixels, when the ad does not fit | The ad is what the ticker is for | A player asks | 2026-12-31 (builder's call) |
| How often the broker's title changes | `modules/Broker.lua` `EVERY_S` | at most five times a second | Each change makes every bar draw | A player asks | 2026-12-31 (the owner's spec) |
| The parts of the ring | `modules/Fresh.lua` `PARTS` | 16: a part for each new ad, and past sixteen each tag's share, at least one | The texture is a sixteenth of the circle | A busier picture is wanted | 2026-12-31 (the owner) |
