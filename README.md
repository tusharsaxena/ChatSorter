# Chat Sorter (Retail and Forever)

![Interface](https://img.shields.io/badge/Midnight-12.1.7-purple)
![Interface](https://img.shields.io/badge/Forever-1.60.1-brown)
<br>
[![License](https://img.shields.io/badge/License-MIT-orange)](LICENSE)
[![Standard](https://img.shields.io/badge/Ka0s-WoW_Addon_Standard-yellow)](https://github.com/tusharsaxena/WowAddonStandards)
[![Tests](https://img.shields.io/badge/Tests-213%2F213_passing-green)](docs/testing.md)

Trade chat in a busy city is mostly the same twenty people selling the same summons. Chat Sorter is being
built to move all that out of your chat and into a window of its own, sorted by what it is, so you can look
when you want a portal and forget about it when you don't.

It isn't there yet. Version 0.1.0 is in development, and what you can install today is the groundwork: an
empty window, settings, commands and the minimap button. Your chat looks the same as before.

Supports Retail and WoW Forever.

## Screenshots

None yet. An empty window doesn't make much of a picture.

## Usage

### The window

Open it with `/cs toggle`, from the minimap button's menu, or with a key. You pick the key under
**Options → Keybindings → Ka0s Chat Sorter**, or in the addon's settings under **General → Keybindings**.

Drag it by the title bar and size it by the corner. The marks at the top right lock it, fold it down to the
title bar, open the settings and close it.

### Commands

`/cs` opens the settings, and `/chatsorter` does the same. `/cs help` lists every command.

If another addon uses `/cs` too, Chat Sorter takes it. That addon's other commands keep working.

### Settings

Everything is under **Settings → AddOns → Ka0s Chat Sorter**. The General page works now: turn the addon off,
size or fade the window, hide the minimap button, or pick a skin.

Chat, Notifications and Window are there so you can see where things are going. They have nothing to set yet.

### Minimap button

Left-click opens the settings. Right-click gives you a short menu: turn the addon on or off, lock the window,
start test or sim mode, or show the window.

## How Chat Sorter works

It will read the channels you choose and compare each message with a list of rules. A rule gives a message one
or more tags, like Summons or Gold selling, and decides whether it stays in your chat. You'll be able to change
the rules and write your own.

Whispers are left alone. Chat Sorter never reads them, and there's no setting that makes it.

## FAQ

| Question | Answer |
| -------- | ------ |
| Why is the window empty? | The sorting hasn't been built yet. This version only has what goes around it. |
| Does it hide anything from my chat? | Not in this version. |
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
| 0.1.0 | Unreleased | - In development: an empty window, settings, commands, minimap button and skins, with nothing sorted yet |

## Credits

- Icons from [Open Iconic](https://github.com/iconic/open-iconic) by Waybury, MIT license.
