# Debug — Ka0s Chat Sorter

## The console

LibKa0s-DebugLog-1.0's console (`core/DebugLogSetup.lua`). `/cs debug` toggles the window;
`/cs debug on` and `/cs debug off` turn logging on and off. The flag is session-only
(`NS.State.debug`, off at every login and `/reload`, never saved) and independent of the window.
Lines are tag-first: `[Set]` (the write seam), `[Test]` (test mode), `[Sim]` (the simulator), `[UI]` (the window), `[Init]` (start-up), `[Migrate]`, `[Bus]`, `[Rules]` (a rule, tag or list saved, removed, reset or stopped, by id), `[Judge]` (a tag's chat setting changed), `[Listen]` (hiding paused or on, a line left in chat by an error), `[Addon]` (an addon's chat setting changed, a line left in chat by an error), `[Learn]` (learning on or off, a suggestion made or answered, by id), plus the library's own `[TIMING]` (how long the window's opening, a tab or the fold took), `[Cmd]`, `[Cfg]`,
`[Launcher]` and `[Lifecycle]` lines.

## The diagnostics report

`/cs diagnostics` and `/cs debug diagnostics` are the same report (debug-logging-§14). Each run
**appends** to the console, between a start and an end marker carrying the full brand, and turns debug
logging on for the session so the lines after it are caught too. The console opens on the report.

The sections, in order:

- **identity**: the stored and code schema versions, the profile, `enabled`, the stood-down state and
  the holds.
- **settings**: every setting that differs from its default, plus `enabled` and the skin always.
- **state**: test mode, sim mode, whether the window is open and whether it is folded; while stood down,
  one line saying the runtime state was released and nothing else read.
- **integrations**: the client and the launcher (registered, shown).
- **skin**: the skin engine's version and the stored and applied choice.
- **rules**: how many rules, tags and lists are in use, how many the player made, changed or removed, and the ids of
  rules the step limit switched off. No name and no word: the player typed those.
- **board**: how many rows there are, how long they are kept and how many players are muted. Never who or what.
- **listening**: which chat events are read, whether hiding is paused, whether the client took the filters, and how many lines an
  error left in chat.
- **chat menu**: whether *Filter* and *Mute* are switched on, and how many of the client's menus took them. Never whose menu it was.
- **addon lines**: whether hiding them is switched on, how many windows are hooked, whether typed commands are heard, and how many lines
  were filed, taken out, too many at once, and left by an error. Never a line.
- **learning**: whether it is on, how many messages, phrases and suggestions it holds, and its limits. Never a phrase or an example.
- **notifications**: each kind's switch and how many are new, whether there is a minimap button, and how many toasts wait. Never what one says.
- **floating buttons**: which are on, shown and moved, whether the ring and the ticker are joined, how many ads are new; whether the broker's object is there and
  what its title and list show. Never what an ad says.
- **timing**: for the window's opening, each tab that was opened and the fold, how often it was timed and the first, last and longest time.
- **rejected**: any event the client refused to register.

The library caps the report's lines and wraps each section in a `pcall`, so a section that raises
says so and the rest still print.

## What it does not read or call

The report reads state only. It registers nothing, arms no timer, takes no hold, starts no load and
never prints a secret value. It will never print a chat line or a player's name.
