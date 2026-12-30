# Settings panel — Ka0s Chat Sorter

| Page | Covers |
|---|---|
| Ka0s Chat Sorter (landing) | The logo, the tagline and the slash commands |
| General | Master controls, the fade and the tool windows' size, the skin and the key binding |
| Chat | Which chat is read, and who is never hidden (a shell) |
| Notifications | What the minimap button tells you about, and how (a shell) |
| Window | How the Chat Sorter window lists messages (a shell) |
| Profiles | AceDB profiles |

## The tree

- **Ka0s Chat Sorter**: the landing page (options-ui-§5).
- **General**
  - *Master controls* (options-ui-§15): Enable Ka0s Chat Sorter, Master scale, Master opacity, Lock frame,
    Minimap button, Test mode, Sim mode, Debug console; then Reset position and Reset all settings. No General
    visibility row, because only the player opens the window.
  - *Window*: the fade, and the size of the library's own windows (options-ui-§24).
  - *Skin*: the Appearance tab (source, skin, scope, font, texture, outline).
  - *Keybindings*: Toggle Chat Sorter window (options-ui-§20). No key is set by default.
- **Chat, Notifications, Window**: one *General* tab each, with a sentence saying what the page is for and that
  there is nothing to set yet (`settings/Pages.lua`).
- **Profiles**: AceDBOptions.

The Window tab on General and the Window page are two things: the tab is the fade every Ka0s addon has, the page
is this window's own.

## The launcher

The minimap button and the broker object (`core/LauncherSetup.lua`). Left-click opens the settings. Right-click
opens a menu with Enabled, Locked, Test mode, Sim mode, Show window and Notifications. Notifications runs `/cs alerts`' handler. Dots on the
button and the broker's text count what is new ([data-flow.md](data-flow.md#notifications)). Show window, `/cs toggle` and the key
binding run one handler, `NS.Window.Toggle` (launcher-§6). The Minimap button row shows and hides it.
