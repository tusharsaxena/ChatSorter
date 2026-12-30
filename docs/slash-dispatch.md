# Slash dispatch — Ka0s Chat Sorter

`/cs` and `/chatsorter` reach one LibKa0s-Slash-1.0 dispatcher over `NS.COMMANDS`
(`settings/Slash.lua`). The bare command opens the settings panel. The dispatcher's own refusals are
`[Cmd]` lines in the debug console.

## The /cs claim

Two addons can hold one command, and the client keeps whichever it filed last. It files a command the next time
anything is typed, reading the waiting ones in no fixed order, so neither the name nor the load order settles
it. `NS.ClaimSlash` runs at login, once the other addons have registered theirs:

- it has the client file everything that waits (`NS.Compat.ImportSlashCommands`);
- it registers `/cs` again, which is then filed alone, and last.

The claim is made while the addon is off too, so `/cs enable` always reaches it. The other addon keeps its own
long command. An addon loaded on demand later can still take `/cs`; `/chatsorter` is the way back. This departs
from slash-commands-§2 by the owner's ruling (`ARCHITECTURE.md`, *Documented deviations*).

## The verbs

| Verb | Handler | While disabled |
|---|---|---|
| `help` | the library's help | answers |
| `config` | `NS.OpenOptionsPanel` | answers |
| `skin` | `NS.RunSkinVerb` | refused (one line) |
| `show` / `hide` / `toggle` | `NS.Window.Show`, `Hide`, `Toggle` | refused |
| `alerts` | `NS.NotifyList.Show` | refused |
| `float` | `NS.Float.Switch` for `ring`, `ticker` or `stack`, the other way round, or as `on` or `off` after it says; `reset` is `NS.Float.ResetPosition`; without a word, which are on | refused |
| `pause` | `NS.SetByPath("paused", ...)`; the other way round, or as `on` or `off` says | refused |
| `mute` | `NS.MutedTab.Mute` with the name typed after it, for good whatever is picked on the Muted tab; without one, how to use it | refused |
| `try` | `NS.RulesTab.TryMessage` with the message typed after it, as typed; without one, how to use it | refused |
| `learn` | `NS.SetByPath("global.learn.on", ...)`, as `pause` | refused |
| `lock` / `unlock` | `NS.SetByPath("locked", ...)` then the echo | refused |
| `test` | `NS.ToggleTestMode` | refused |
| `sim` | `NS.Sim:RunVerb` (the library's verbs) | refused |
| `enable` / `disable` | `NS.SetByPath("enabled", ...)` then the echo | answers |
| `list` / `get` / `set` / `reset` | the library's schema CLI | answers |
| `resetall` | the confirmation popup, then the profile reset | answers |
| `debug` | `DebugVerb` (`diagnostics`, `on`, `off`), else the console toggle | answers |
| `diagnostics` | `NS.DebugLog:RunDiagnostics` | answers |
| `perf` | `NS.Perf.OnCommand` | answers |
| `probe` | `NS.Probe.Verb` (nothing, `lines`, `seen yes` or `seen no`, `watch`) | refused |
| `version` | the library's version line | answers |

Under the `perf` hold alone, a feature verb answers "Not available during a performance capture."
(slash-commands-§7). On a library-absent load the host's minimal router answers, and `enable` /
`disable` still write through the schema's `writeThrough` list.
