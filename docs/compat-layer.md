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
| `Locale` | the locale of the client's own language; nil when it cannot be asked | `GetLocale` |
| `InCombatLockdown` | the combat lockdown | the client; no when the API is absent |
| `IsShiftKeyDown` | whether a Shift key is held | the client; no when the API is absent |
| `IsInInstance`, `IsInGroup` | where the player is, for the simulator's refusals | the client; no when absent |
| `ImportSlashCommands` (`core/CompatChat.lua`) | has the client file every waiting slash command; whether it could | `ChatFrameUtil.ImportAllListsToHash`, the same on both clients |
| `Resolve(name)` | a global or one member of a table, nil when absent | the client |
| `LoadedAddOns` | every loaded addon's name and version | `C_AddOns` |
| `JoinedChannels` | the player's channels, each with the client's record of it; nil when there is no list | `GetChannelList`, `C_ChatInfo.GetChannelInfoFromIdentifier` |
| `DefaultChatFrame`, `OpenChatFrames` | the main chat window; the open ones, less the combat log and temporary (whisper) windows | the client |
| `IsOpenChatFrame(frame)` | whether a window is one of those now | the client |
| `OnChatWindowOpened(fn)` | calls `fn` after the client docks a chat window, which is how it opens one; for the session; whether the client has it | `hooksecurefunc`, `FCF_DockFrame` |
| `HookChatLines(frame, armed, fn)` | a post-hook on one window's `AddMessage`; `armed(event, accessID)` is asked before the call stack is read | `hooksecurefunc`, `debugstack` |
| `EachChatLine(frame, fn)` | a window's readable lines, oldest first; a secret one is skipped | `GetNumMessages`, `GetMessageInfo` |
| `NewestChatLine(frame)` | the newest line as stored, and its chat event | `GetNumMessages`, `GetMessageInfo` |
| `RemoveNewestLines(frame, wants)` | takes the newest lines with given texts out, in one pass, also behind a time; never one with a chat event; nil when it cannot | `RemoveMessagesByPredicate` |
| `OtherMessageFrames` | message windows that are not the game's; walks every frame, so for a typed command only | `EnumerateFrames` |
| `StackOwner(stack)` | the first addon on a call stack that is neither Blizzard's nor a library, whether the game's chat handler is on it, and whether that addon only passed the line on | text only |
| `IsCommandStack(stack)` | whether a call stack goes through the chat edit box | text only |
| `OnTypedCommand(owner, fn)` | calls `fn` after each slash command the player sends; nil takes it out; whether the client has it | `EventRegistry` |
| `KnownSender(guid, counts)` | `self`, `friend`, `guild`, `group`, nil for a stranger, `unsure` without a guid; a hidden answer counts as yes. A kind set to `false` in `counts` is passed over | `UnitGUID`, `C_FriendList.IsFriend`, `C_BattleNet.GetAccountInfoByGUID`, `IsGuildMember`, `IsGUIDInGroup` |
| `ServerTime` | seconds that go on counting between sessions | `GetServerTime`, else `time` |
| `ReportError(err)` | nothing; hands a caught error to the client's error display | `geterrorhandler` |
| `SendTell(name)` | opens the chat box with a whisper begun; sends nothing. No without a name or the call | `ChatFrameUtil.SendTell`, else `ChatFrame_SendTell` |
| `InviteByName(name)` | invites a player; no without a name or the call | `C_PartyInfo.InviteUnit`, else `InviteUnit` |
| `HasPlayerCard`, `OpenPlayerCard(name)` | whether Better Who can show a player's card; whether it did | `BetterWho.API.v1.OpenCard` |
| `ClickChatLink(link, text, button)` | does what a click on a link in the main chat window does | `SetItemRef` |
| `ChatIcons(text)` | a message with `{star}` and the like as pictures | `C_ChatInfo.ReplaceIconAndGroupExpressions` |
| `PickColor(r, g, b, onPick, onCancel)` | opens the client's color picker; whether the client has it | `ColorPickerFrame:SetupColorPickerAndShow` |
| `AddToMenus(tags, fn)` | has `fn` add to the client's menus with these tags, for the session; how many took it | `Menu.ModifyMenu` |
| `IsChatFrame(frame)` | whether a frame is one of the game's chat windows, whisper windows too | the client |
| `ChatLineText(lineID)` | what was said in a chat line; nil when there is none, and nil and `true` for one that is hidden or covered. Never asked about a whisper | `C_ChatInfo.IsChatLineCensored`, `C_ChatInfo.GetChatLineText` |
| `BattleNetCharacter(account)` | the character a Battle.net friend is on, named as chat does; nil without one | the menu's own `accountInfo`, `RegionalUniqueNamesEnabled` |
| `AddChatFilter`, `RemoveChatFilter` | one chat event's filter; whether the client has the call | `ChatFrameUtil` |

`core/SimSetup.lua` loads straight after the family and wraps every member once in the simulator's seam, except
the facts of the install (the client questions, `IsSecret`, `ImportSlashCommands`, `Resolve`, `StackOwner`, `IsCommandStack`). A new member goes in a
family file, never later, or the simulator cannot answer for it (`tests/test_sim.lua` holds that). While a simulation runs, `SendTell`, `InviteByName` and `OpenPlayerCard` only say so in chat, and `KnownSender` answers for the made-up players from `modules/SimScenario.lua`.

The listener uses the filters, `KnownSender`, `ServerTime` and `ReportError`; the addon lines use the windows, the hook, the stack and the commands; the board the calls behind its clicks; the Tags tab `PickColor`; the chat menu `AddToMenus`, `IsChatFrame`, `ChatLineText` and `BattleNetCharacter`. The rest is the in-game probe's alone. What they assume of each client is in
[retail-probes.md](retail-probes.md) and [forever-probes.md](forever-probes.md).
