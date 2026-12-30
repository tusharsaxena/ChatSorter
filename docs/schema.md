# Schema — Ka0s Chat Sorter

`ChatSorterDB` (AceDB-3.0) and `ChatSorterPerfDB` (LibKa0s-Perf-1.0's captures). Every default lives in
`defaults/Profile.lua`; every write goes through `NS.SetByPath` (`settings/Schema.lua`).

## Profile

| Path | Default | Written by |
|---|---|---|
| `enabled` | `true` | the Enable row, `/cs enable` and `/cs disable`, the launcher's Enabled entry |
| `scale`, `alpha` | `1`, `1` | the Master scale and Master opacity rows |
| `locked` | `false` | the Lock frame row, `/cs lock` and `/cs unlock`, the title bar's lock, the launcher's Locked entry |
| `window.point` | none (centered) | `modules/Window.lua`: a drag or a resize; Reset position clears it |
| `window.size` | none (1000 by 600) | `modules/Window.lua`: a resize; never under 760 by 420 |
| `window.minimized` | `false` | `modules/Window.lua`: the title bar's minimize mark |
| `general.fade`, `general.fadeIn`, `general.fadeOut` | `true`, `0.2`, `0.2` | the Window tab |
| `general.toolScale` | `1` | the Window tab's tool-window size |
| `skin.*` | the library's per-client default | the Skin tab and the first-run picker |

## Session-only state

`NS.State.debug` and `NS.State.testMode` (`core/State.lua`), never saved.

## Global

| Path | Default | Notes |
|---|---|---|
| `schemaVersion` | `0` | raised by the migration runner to `NS.SCHEMA_VERSION` (1) |
| `minimap.hide` | `false` | LibDBIcon's own table; the Minimap button row shows it inverted (launcher-§3) |
| `probe.main`, `probe.lines`, `probe.watch` | absent | `/cs probe` records, five each, newest last (`modules/Probe.lua`); no reset touches them |

## Migrations

`core/Database.lua` runs every step above the stored version, in order, once. Version 1 is a no-op
that stamps a fresh store.
