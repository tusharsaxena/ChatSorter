# Settings panel — Ka0s Chat Sorter

| Page | Covers |
|---|---|
| Ka0s Chat Sorter (landing) | The logo, the tagline and the slash commands |
| General | Master controls, the pause and how long ads are kept, the fade and the tool windows' size, the skin and the key binding |
| Chat | Which chat is read, channels by name, who is never hidden, and learning |
| Notifications | What the minimap button tells you about and in which color, the message on the screen and the sound |
| Window | The window's size, and the ways to its tabs |
| Profiles | AceDB profiles |

## The tree

- **Ka0s Chat Sorter**: the landing page (options-ui-§5).
- **General**
  - *Master controls* (options-ui-§15): Enable Ka0s Chat Sorter, Master scale, Master opacity, Lock frame,
    Minimap button, Test mode, Sim mode, Debug console; then Reset position and Reset all settings. No General
    visibility row, because only the player opens the window.
  - *Ads*: Pause hiding (the profile's; `/cs pause` and *Keep ads in chat* are the same switch) and Keep ads for (account-wide).
  - *Window*: the fade, and the size of the library's own windows (options-ui-§24).
  - *Skin*: the Appearance tab (source, skin, scope, font, texture, outline).
  - *Keybindings*: Toggle Chat Sorter window (options-ui-§20). No key is set by default.
- **Chat** (`settings/Pages.lua`, its rows in `settings/PageRows.lua`)
  - *Watched chat*: a switch for each kind of chat, under Public chat and Guild, group and system; then Channels by name: a box to add one, and
    for each a switch and Remove.
  - *Never hidden*: Friends, Guild members, Group members.
  - *Learning* (account-wide): Enable learning; The same ad: Repeats, Repeats within; The same phrase: Messages, Different players, Messages
    within.
- **Notifications**
  - *General*: for each of the four kinds a switch and its color; Show a message on the screen and Play a sound, for an ad you want; Open tags and
    Open rules, where alerts are set.
- **Window**
  - *General*: Window size (Full or Small); buttons to the board, the rules, the tags and the muted players. Those are edited in the window only.
- **Profiles**: AceDBOptions.

The Window tab on General and the Window page are two things: the tab is the fade every Ka0s addon has, the page
is this window's own.

## The launcher

The minimap button and the broker object (`core/LauncherSetup.lua`). Left-click opens the settings. Right-click
opens a menu with Enabled, Locked, Test mode, Sim mode, Show window and Notifications. Notifications runs `/cs alerts`' handler. Dots on the
button and the broker's text count what is new ([data-flow.md](data-flow.md#notifications)). Show window, `/cs toggle` and the key
binding run one handler, `NS.Window.Toggle` (launcher-§6). The Minimap button row shows and hides it.

## Whose a setting is

Each tab of the three pages says it in its first line, and the Ads tab under each of its two headings. An account-wide setting (`global.*`) also
says so first in its tooltip. *Reset all settings* resets the profile, so it leaves those alone; the Chat page's own Defaults resets the learning
settings, and says so.

| Account-wide | With the profile |
|---|---|
| Keep ads for, Enable learning and its limits, the Minimap button, whether the first message was answered; and, in the window, the rules, tags, lists and mutes | everything else, what chat does with a tag and which tags and rules alert included |

## Choices

- Defaults on the Chat page asks first, because it empties the list of channels and because its learning settings are every profile's. The other
  two pages' does not.
- A channel added by name starts as the opposite of Player channels: that is what one is added for.
- Never hidden is three switches and no list of names. Whoever is known in two ways stays in chat while either is ticked. Your own messages, and a
  line whose sender the client does not name, have no switch.
- Different players is never more than Messages. It follows when Messages is lowered, and cannot be raised past it.
- A shorter Keep ads for asks nothing, though it takes older ads off the board at once. They would be gone within days anyway.
- What an open window shows follows every one of these at once.

## Fixed by design

What a player can see, or the addon decides, that has no setting (options-ui-§27).

| Element | Where | Fixed value | Why | Re-open when | Ruled |
|---|---|---|---|---|---|
| Whispers | `modules/Listen.lua` `EVENTS` | never read | A rule of this addon, and the reason there is no switch | never | 2026-12-30 (the owner's spec) |
| How alike a repeat is | `modules/Store.lua` `SAME` | 80% of the words | The spec's number, and what a change to it does is hard to see | Offers are merged that should not be | 2026-12-30 (the owner's spec) |
| Show once shows again | `modules/Judge.lua` | after 30 minutes of quiet | The spec's number | A player asks | 2026-12-30 (the owner's spec) |
| The same ad alerts again | `modules/Notify.lua` `AGAIN_S` | after 30 minutes | As above | A player asks | 2026-12-30 (builder's call) |
| The most ads held | `modules/Store.lua` `MAX_ROWS` | 2,000 | It bounds the saved file and the cost of a search | The board is seen to run full | 2026-12-30 (the owner's spec) |
| When an ad is dimmed | `modules/Board.lua` `OLD_S` | an hour after it was last seen | Part of how the board reads | A player asks | 2026-12-30 (builder's call) |
| Where the messages on the screen show | `modules/NotifyToast.lua`, `modules/FirstRun.lua` | the top of the screen; the first message a little above the middle | They last seconds, or are seen once | A player asks to move the toast | 2026-12-30 (builder's call) |
| Which sound | `modules/NotifyToast.lua` `soundKit` | the game's whisper sound | It means the same: somebody has something for you | A player asks | 2026-12-30 (builder's call) |
| Board filters and order | `modules/Board.lua` | last for the session | They are a look at the board, not a preference | A player asks | 2026-12-30 (builder's call) |
