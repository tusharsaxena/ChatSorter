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
| `Resolve(name)` | a global or one member of a table, nil when absent | the client |
| `LoadedAddOns` | every loaded addon's name and version | `C_AddOns` |
| `JoinedChannels` | the player's channels, each with the client's record of it; nil when there is no list | `GetChannelList`, `C_ChatInfo.GetChannelInfoFromIdentifier` |
| `DefaultChatFrame`, `OpenChatFrames` | the main chat window; the open ones, less the combat log and temporary (whisper) windows | the client |
| `HookChatLines(frame, armed, fn)` | a post-hook on one window's `AddMessage`; `armed` is asked before anything else | `hooksecurefunc`, `debugstack` |
| `EachChatLine(frame, fn)` | a window's readable lines, oldest first; a secret one is skipped | `GetNumMessages`, `GetMessageInfo` |
| `RemoveNewestLines(frame, wants)` | takes the newest lines with given texts out, in one pass; nil when it cannot | `RemoveMessagesByPredicate` |
| `OtherMessageFrames` | message windows that are not the game's; walks every frame, so for a typed command only | `EnumerateFrames` |
| `StackOwner(stack)` | the first addon on a call stack that is neither Blizzard's nor a library, and whether the game's chat handler is on it | text only |
| `KnownSender(guid)` | `self`, `friend`, `guild`, `group`, nil for a stranger, `unsure` without a guid; a hidden answer counts as yes | `UnitGUID`, `C_FriendList.IsFriend`, `C_BattleNet.GetAccountInfoByGUID`, `IsGuildMember`, `IsGUIDInGroup` |
| `ServerTime` | seconds that go on counting between sessions | `GetServerTime`, else `time` |
| `ReportError(err)` | nothing; hands a caught error to the client's error display | `geterrorhandler` |
| `AddChatFilter`, `RemoveChatFilter` | one chat event's filter; whether the client has the call | `ChatFrameUtil` |

`core/SimSetup.lua` loads straight after the family and wraps every member once in the simulator's seam, except
the facts of the install (the client questions, `IsSecret`, `ImportSlashCommands`, `Resolve`, `StackOwner`). A new member goes in a
family file, never later, or the simulator cannot answer for it (`tests/test_sim.lua` holds that).

The listener uses the filters, `KnownSender`, `ServerTime` and `ReportError`; the other chat members are the in-game probe's alone so far. What they assume of each client is in
[retail-probes.md](retail-probes.md) and [forever-probes.md](forever-probes.md).
