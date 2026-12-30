# Compat layer — Ka0s Chat Sorter

Every varying client call this addon makes outside LibKa0s's majors goes through `NS.Compat`, the compat
family: `core/Compat.lua` and, for chat, `core/CompatChat.lua` (compat).

## The rules

- Globals are read bare at call time, never cached at file load.
- A value that may be a 12.0 secret is checked with `NS.Compat.IsSecret` and never compared, added, joined
  or indexed.
- A missing API answers its documented absent value and never raises.
- `core/Compat.lua` is the one file that reads a `WOW_PROJECT_*` constant; every other file asks
  `NS.Compat` (clients-§3).

## The members

| Member | Answers | Source |
|---|---|---|
| `IsForever`, `IsRetail`, `ClientKey`, `ForClient` | the client | LibKa0s-Compat-1.0, with a stub |
| `IsSecret(value)` | whether the value is a 12.0 secret | LibKa0s-Compat-1.0, else `issecretvalue` |
| `InCombatLockdown` | the combat lockdown | the client; no when the API is absent |
| `IsInInstance`, `IsInGroup` | where the player is, for the simulator's refusals | the client; no when absent |
| `ImportSlashCommands` (`core/CompatChat.lua`) | has the client file every waiting slash command; whether it could | `ChatFrameUtil.ImportAllListsToHash`, the same on both clients |

`core/SimSetup.lua` loads straight after the family and wraps every member once in the simulator's seam, except
the facts of the install (the client questions, `IsSecret`, `ImportSlashCommands`). A new member goes in a
family file, never later, or the simulator cannot answer for it (`tests/test_sim.lua` holds that).

The chat reads come with the in-game probe (CS-PROBE), in `core/CompatChat.lua`.
