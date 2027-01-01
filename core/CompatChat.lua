local _, NS = ...
-- core/CompatChat.lua — the compat family's chat half (compat): the client's slash command tables, its chat
-- windows and filters, its channels and the call stack a line came from. Publishes into NS.Compat, which
-- core/Compat.lua creates.
--
-- NEVER HERE. A whisper's event is not filtered or registered, AddMessage is only post-hooked, and no field is
-- written on a Blizzard frame (CLAUDE.md, *Four hard rules*).
--
-- LOAD-BEARING POSITION: straight after core/Compat.lua and before core/SimSetup.lua, which wraps every
-- NS.Compat member once.
local Compat = NS.Compat
local isSecret = Compat.IsSecret

--- Have the client file every slash command that still waits in SlashCmdList now, as it does itself before
--- it runs a typed one (Blizzard_ChatFrameBase's ChatFrameUtil.ImportAllListsToHash, the same on both
--- clients). A command filed later takes the place of one filed before it, so what is registered after this
--- call holds its command. Answers whether the client has the call.
--- @return boolean
function Compat.ImportSlashCommands()
    local util = ChatFrameUtil
    if type(util) ~= "table" or type(util.ImportAllListsToHash) ~= "function" then return false end
    util.ImportAllListsToHash()
    return true
end

-- ── What the client has ────────────────────────────────────────────────────────────────────────

--- @param name string a global's name, or one member of a table ("C_ChatInfo.IsChatLineCensored")
--- @return any the value, or nil where the client has none
function Compat.Resolve(name)
    local space, member = name:match("^([^.]+)%.(.+)$")
    if not space then return _G[name] end
    local holder = _G[space]
    if type(holder) ~= "table" then return nil end
    return holder[member]
end

--- Every addon that is loaded now, as { name, version }. Empty where the client has no list.
--- @return table
function Compat.LoadedAddOns()
    local out, api = {}, C_AddOns
    if type(api) ~= "table" or not (api.GetNumAddOns and api.GetAddOnInfo and api.IsAddOnLoaded) then return out end
    for i = 1, api.GetNumAddOns() do
        if api.IsAddOnLoaded(i) then
            local name = api.GetAddOnInfo(i)
            out[#out + 1] = { name = name, version = api.GetAddOnMetadata and api.GetAddOnMetadata(name, "Version") }
        end
    end
    return out
end

--- The channels the player is in, as the client names them: { id, name, disabled, info }, where `info` is
--- the client's own channel record, or nil. Any field may be a secret: the caller asks IsSecret.
--- @return table|nil nil where the client has no channel list
function Compat.JoinedChannels()
    if GetChannelList == nil then return nil end
    local list = { GetChannelList() }
    local ask = C_ChatInfo and C_ChatInfo.GetChannelInfoFromIdentifier
    local out = {}
    for i = 1, #list, 3 do
        local name = list[i + 1]
        out[#out + 1] = { id = list[i], name = name, disabled = list[i + 2],
                          info = ask and not isSecret(name) and ask(name) or nil }
    end
    return out
end

--- The line of text a question of the client's has: a method on today's clients, a field on older ones. Nil without one.
function Compat.PopupEditBox(dialog)
    if type(dialog.GetEditBox) == "function" then return dialog:GetEditBox() end
    return dialog.editBox or dialog.EditBox
end

-- ── The chat windows ───────────────────────────────────────────────────────────────────────────

--- The main chat window, where print and most addons write. Nil when there is none.
function Compat.DefaultChatFrame() return DEFAULT_CHAT_FRAME end

local MAX_CHAT_WINDOWS = 10   -- the client's Constants.ChatFrameConstants.MaxChatWindows, on both clients

local function isOpenWindow(frame, i)
    local active = FCF_IsChatWindowIndexActive
    return type(frame) == "table" and frame ~= COMBATLOG and not frame.isTemporary
        and (frame == DEFAULT_CHAT_FRAME or active == nil or active(i))
end

--- The chat windows the player has open. Three kinds are left out:
---  - one that is not open;
---  - a temporary one, which is a whisper's or a pet battle's: the client copies lines into it when it pops a conversation
---    out, and a hook there makes that copy fail half way. It is numbered past the ten looked at here, too;
---  - the combat log, which gets a line for every blow.
--- @return table
function Compat.OpenChatFrames()
    local out = {}
    for i = 1, MAX_CHAT_WINDOWS do
        local frame = _G["ChatFrame" .. i]
        if isOpenWindow(frame, i) then out[#out + 1] = frame end
    end
    if #out == 0 and DEFAULT_CHAT_FRAME then out[1] = DEFAULT_CHAT_FRAME end
    return out
end

--- Whether this is one of them now. A hook outlives its window.
--- @return boolean
function Compat.IsOpenChatFrame(frame)
    if frame == DEFAULT_CHAT_FRAME then return true end
    for i = 1, MAX_CHAT_WINDOWS do
        if _G["ChatFrame" .. i] == frame then return isOpenWindow(frame, i) and true or false end
    end
    return false
end

--- Call fn() after each chat window that is docked, which is how the client opens one: the player's new window, a channel
--- popped out, the voice window, the windows a reset puts back (Blizzard_ChatFrameBase's FCF_OpenNewWindow and its kin all
--- end in FCF_DockFrame, on both clients). A popped-out whisper is docked too, so the caller asks OpenChatFrames which are
--- its own. A post-hook, so it stays for the session. Whether the client has the call.
--- @return boolean
function Compat.OnChatWindowOpened(fn)
    if hooksecurefunc == nil or type(FCF_DockFrame) ~= "function" then return false end
    hooksecurefunc("FCF_DockFrame", function() fn() end)
    return true
end

--- Hear every line a chat window is given, after the window has it: a post-hook, so AddMessage itself is
--- never replaced. There is no way to take a hook out again, so `armed` is asked first and a line costs
--- one call while nothing listens. It is handed the chat event and the client's chat history id, which only the
--- game's own chat lines carry (either may be secret), so a line can be passed over before its stack is read. `fn` gets the window, the text (which may be secret), the chat event
--- the game's own handler passes with a player's line (nil for anything else) and the call stack.
--- @return boolean hooked
function Compat.HookChatLines(frame, armed, fn)
    if hooksecurefunc == nil or type(frame) ~= "table" or type(frame.AddMessage) ~= "function" then return false end
    hooksecurefunc(frame, "AddMessage", function(self, text, _, _, _, _, accessID, _, event)
        -- level 2 leaves this function out of the stack
        if armed(event, accessID) then fn(self, text, event, debugstack and debugstack(2, 30, 10)) end
    end)
    return true
end

local function canRead(frame)
    return type(frame.GetNumMessages) == "function" and type(frame.GetMessageInfo) == "function"
end

--- The newest line a window holds as it is stored, and its chat event; either may be secret. Nil when there is none.
function Compat.NewestChatLine(frame)
    if not canRead(frame) then return nil end
    local text, _, _, _, _, _, _, event = frame:GetMessageInfo(frame:GetNumMessages())
    return text, event
end

--- Call fn(text, r, g, b, event, accessID) for every line a window holds, oldest first. A secret line is skipped; `event`
--- and the chat history id may be secret.
--- @return boolean whether the window can be read
function Compat.EachChatLine(frame, fn)
    if not canRead(frame) then return false end
    for i = 1, frame:GetNumMessages() do
        local text, r, g, b, _, accessID, _, event = frame:GetMessageInfo(i)
        if not isSecret(text) and type(text) == "string" then fn(text, r, g, b, event, accessID) end
    end
    return true
end

-- What may stand between the time another addon puts in front of a stored line and the line itself.
local STAMP_REST = "[%d%s:.%])|rcAPMapm-]"
local STAMP_MOST = 16

-- Which of the wanted texts a stored line is: the same text, or the same behind a time ("[12:05] text", EllesmereUI's
-- chat does that after the line was written). Never a secret line, and never one with a chat event: that is chat.
local function wantedText(wants, text, event)
    if isSecret(text) or type(text) ~= "string" or isSecret(event) or event ~= nil then return nil end
    if wants[text] then return text end
    local start = text:match("^|c%x%x%x%x%x%x%x%x()") or 1
    local from = text:match("^[%[(]?%d%d?:%d%d()", start)
    if not from then return nil end
    for at = from, from + STAMP_MOST do
        local rest = text:sub(at)
        if wants[rest] then return rest end
        if not rest:find("^" .. STAMP_REST) then return nil end
    end
end

--- Take lines out of a chat window through its own RemoveMessagesByPredicate, in one pass. `wants` says how
--- many of each exact text to take; the newest go, so an older line with the same text stays. The client
--- walks the lines oldest first on both clients (Blizzard_SharedXML's CircularBufferMixin:RemoveIf). A
--- secret line is never compared and never goes, and neither does one that carries a chat event. A line that got a
--- time in front of it after it was written still counts as the same text.
--- @param wants table { [text] = count }
--- @return number|nil removed nil where the window cannot do it
function Compat.RemoveNewestLines(frame, wants)
    if type(frame.RemoveMessagesByPredicate) ~= "function" then return nil end
    local left, removed = {}, 0
    if not Compat.EachChatLine(frame, function(text, _, _, _, event)
        local key = wantedText(wants, text, event)
        if key then left[key] = (left[key] or 0) + 1 end
    end) then return nil end
    frame:RemoveMessagesByPredicate(function(text, _, _, _, _, _, _, event)
        local key = wantedText(wants, text, event)
        if not key then return false end
        local n = left[key] or 0
        left[key] = n - 1
        if n > wants[key] then return false end
        removed = removed + 1
        return true
    end)
    return removed
end

local function isCopy(frame)
    return not frame:IsForbidden() and type(frame.GetMessageInfo) == "function"
        and type(frame.GetNumMessages) == "function" and type(frame.AddMessage) == "function"
end

--- Every scrolling message window in the interface that is not one of the game's chat windows, so the copy
--- another chat addon draws can be read. It walks every frame there is: for a typed command only.
--- @return table
function Compat.OtherMessageFrames()
    local out, game = {}, {}
    if EnumerateFrames == nil then return out end
    for _, name in pairs(CHAT_FRAMES or {}) do
        if _G[name] then game[_G[name]] = true end
    end
    if DEFAULT_CHAT_FRAME then game[DEFAULT_CHAT_FRAME] = true end
    local frame = EnumerateFrames()
    while frame do
        local ok, copy = pcall(isCopy, frame)
        if ok and copy and not game[frame] then out[#out + 1] = frame end
        frame = EnumerateFrames(frame)
    end
    return out
end

-- ── Whose line it is ───────────────────────────────────────────────────────────────────────────

-- A shared library's folder, or a library inside an addon's folder. Which addon's copy of a library is
-- running says nothing about who called it, so the walk goes on to the caller.
local function isLibrary(folder, line)
    folder = folder:lower()
    return folder:find("^!?lib") ~= nil or folder == "ace3" or folder:find("^callbackhandler") ~= nil
        or line:lower():find("[/\\]libs?[/\\]") ~= nil or line:lower():find("[/\\]librar%a+[/\\]") ~= nil
end

-- The file that holds the game's chat event handlers (Mainline's, which both clients load), or the
-- handler's own name when the path is cut short.
local function isChatHandler(line)
    return line:find("ChatFrameOverrides.lua", 1, true) ~= nil or line:find("MessageEventHandler", 1, true) ~= nil
end

-- A function called AddMessage, such as the one an addon that changes chat puts in the window's place. Every line goes
-- through it, the game's too, so it says nothing about who wrote one.
local function isRelay(line) return line:find("in function .?[%w_.:]*AddMessage") ~= nil end

--- Read a call stack: the first addon on it that is neither Blizzard's nor a library, and whether it goes
--- through the game's chat event handler. An addon that only passed the line on is named when there is no other, and
--- then `relayed` is true.
--- @return string|nil addon, boolean handler, boolean relayed
function Compat.StackOwner(stack)
    if isSecret(stack) or type(stack) ~= "string" then return nil, false, false end
    local addon, relay, handler = nil, nil, false
    for line in stack:gmatch("[^\r\n]+") do
        handler = handler or isChatHandler(line)
        local folder = not addon and line:match("AddOns[/\\]([^/\\%]:]+)[/\\]")
        if folder and not folder:find("^Blizzard_") and not isLibrary(folder, line) then
            if isRelay(line) then relay = relay or folder else addon = folder end
        end
    end
    return addon or relay, handler, addon == nil and relay ~= nil
end

local LETTER = "%w\128-\255"
local CODES = { "|c%x%x%x%x%x%x%x%x", "|cn[^:|]*:", "|r", "|T.-|t", "|A.-|a" }

local function plain(text)
    for _, code in ipairs(CODES) do text = text:gsub(code, "") end
    return text
end

-- The start of a line that says this name: its words with anything but letters between them, and no letter after it, so
-- "Mock: Talker" is found in "[Mock Talker] ready" and not in "Mock Talkers". Nil for a name too short to tell.
local function nameAtStart(name)
    local words = {}
    for word in plain(name):lower():gmatch("[" .. LETTER .. "]+") do words[#words + 1] = word end
    if #table.concat(words) < 3 then return nil end
    return "^[^" .. LETTER .. "]*" .. table.concat(words, "[^" .. LETTER .. "]*") .. "%f[^" .. LETTER .. "]"
end

--- Who wrote lines that were in chat before this addon could hear them, so with no call stack: a function that answers
--- the addon a line begins with the name of, its folder's or its title, the longest where several fit, and nil for any
--- other line. Only the addons loaded by now are known to it.
--- @return function
function Compat.NamedOwner()
    local known, api = {}, C_AddOns
    for _, one in ipairs(Compat.LoadedAddOns()) do
        local folder = one.name
        local title = api.GetAddOnMetadata and api.GetAddOnMetadata(folder, "Title")
        for _, name in ipairs({ folder, not isSecret(title) and type(title) == "string" and title or nil }) do
            local start = nameAtStart(name)
            if start then known[#known + 1] = { start = start, folder = folder } end
        end
    end
    return function(text)
        -- without the time another addon may have put in front of it
        local line = plain(text):lower():gsub("^[%[(]?%d%d?:%d%d[%d:]*", ""):gsub("^%s*[ap]m%f[^%w]", "")
        local owner, longest = nil, 0
        for _, one in ipairs(known) do
            local _, to = line:find(one.start)
            if to and to > longest then owner, longest = one.folder, to end
        end
        return owner
    end
end

--- Whether a call stack goes through the game's chat edit box, which runs every slash command, a macro's too.
--- @return boolean
function Compat.IsCommandStack(stack)
    return not isSecret(stack) and type(stack) == "string" and stack:find("ChatFrameEditBox", 1, true) ~= nil
end

local PRE_SEND = "ChatFrame.OnEditBoxPreSendText"

--- Call fn each time the player sends off a slash command, after it ran; nil takes the call out again. The client
--- announces every line that is sent, for addons to hear, and a command has emptied the edit box by then. Only whether
--- it is empty is asked. One owner at a time. Answers whether the client has the announcement.
--- @return boolean
function Compat.OnTypedCommand(owner, fn)
    local registry = EventRegistry
    if type(registry) ~= "table" or type(registry.RegisterCallback) ~= "function" then return false end
    if not fn then
        registry:UnregisterCallback(PRE_SEND, owner)
        return true
    end
    registry:RegisterCallback(PRE_SEND, function(_, editBox)
        local text = editBox and editBox.GetText and editBox:GetText()
        if not isSecret(text) and text == "" then fn() end
    end, owner)
    return true
end

-- ── Who said it, and when ──────────────────────────────────────────────────────────────────────

-- An answer that is hidden from addons counts as yes: it is asked to keep a friend's line in chat.
local function yes(answer) return isSecret(answer) or answer == true end

local function isFriend(guid)
    if C_FriendList and C_FriendList.IsFriend and yes(C_FriendList.IsFriend(guid)) then return true end
    local info = C_BattleNet and C_BattleNet.GetAccountInfoByGUID and C_BattleNet.GetAccountInfoByGUID(guid)
    return isSecret(info) or type(info) == "table" and yes(info.isFriend)
end

local function inGuild(guid) return IsGuildMember ~= nil and yes(IsGuildMember(guid)) end
local function inGroup(guid) return IsGUIDInGroup ~= nil and yes(IsGUIDInGroup(guid)) end

local KNOWN = { { "friend", isFriend }, { "guild", inGuild }, { "group", inGroup } }

--- Whether the sender of a line is someone the player knows: "self", "friend" (Battle.net friends too), "guild" or
--- "group", nil for a stranger, and "unsure" when the client says nothing about who it was.
--- @param counts table|nil which of "friend", "guild" and "group" count; one set to false is passed over. Nil: all of them.
--- @return string|nil
function Compat.KnownSender(guid, counts)
    if type(guid) ~= "string" or guid == "" then return "unsure" end
    local me = UnitGUID and UnitGUID("player")
    if not isSecret(me) and guid == me then return "self" end
    for _, kind in ipairs(KNOWN) do
        if not (counts and counts[kind[1]] == false) and kind[2](guid) then return kind[1] end
    end
    return nil
end

--- The class of the player behind a guid, as the client names it in every language ("MAGE"), or nil when it does not know, or hides it. It knows
--- whoever spoke in chat in this session.
--- @return string|nil
function Compat.ClassOf(guid)
    if isSecret(guid) or type(guid) ~= "string" or guid == "" or not GetPlayerInfoByGUID then return nil end
    -- one that is no player's may raise
    local ok, _, class = pcall(GetPlayerInfoByGUID, guid)
    if not ok or isSecret(class) or type(class) ~= "string" or class == "" then return nil end
    return class
end

--- The color the game gives a class, or nil.
--- @return number|nil, number|nil, number|nil
function Compat.ClassColor(class)
    local c = class and type(RAID_CLASS_COLORS) == "table" and RAID_CLASS_COLORS[class]
    if not c then return nil end
    return c.r, c.g, c.b
end

--- The time in seconds, which goes on counting between sessions: the server's, else the computer's.
--- @return number
function Compat.ServerTime()
    return GetServerTime and GetServerTime() or time()
end

--- Hand an error that was caught to the client's own error display.
function Compat.ReportError(err)
    local handler = geterrorhandler and geterrorhandler()
    if handler then handler(err) end
end

-- ── What a click on the board reaches ──────────────────────────────────────────────────────────

local function hasName(name) return not isSecret(name) and type(name) == "string" and name ~= "" end

--- Open the chat box with a whisper to this player begun. Nothing is sent. Whether the client has the call.
--- @return boolean
function Compat.SendTell(name)
    local tell = ChatFrameUtil and ChatFrameUtil.SendTell or ChatFrame_SendTell
    if type(tell) ~= "function" or not hasName(name) then return false end
    tell(name)
    return true
end

--- Invite this player to the group. Whether the client has the call; the client says in chat how it went.
--- @return boolean
function Compat.InviteByName(name)
    local invite = C_PartyInfo and C_PartyInfo.InviteUnit or InviteUnit
    if type(invite) ~= "function" or not hasName(name) then return false end
    invite(name)
    return true
end

-- Ka0s Better Who's public call, or nil while that addon is not loaded.
local function cardOpener()
    local api = type(BetterWho) == "table" and BetterWho.API
    local v1 = type(api) == "table" and api.v1
    local open = type(v1) == "table" and v1.OpenCard
    return type(open) == "function" and open or nil
end

--- Whether Better Who is loaded and can show a player's card.
--- @return boolean
function Compat.HasPlayerCard() return cardOpener() ~= nil end

--- Have Better Who show this player's card. Whether it did: it says no without a word (turned off, or no such name).
--- @return boolean
function Compat.OpenPlayerCard(name)
    local open = cardOpener()
    if not open or not hasName(name) then return false end
    local ok, shown = pcall(open, name)
    return ok and shown == true
end

--- Do what a click on a link in the main chat window does.
--- @return boolean
function Compat.ClickChatLink(link, text, button)
    if type(SetItemRef) ~= "function" then return false end
    SetItemRef(link, text, button, DEFAULT_CHAT_FRAME)
    return true
end

--- A message with its {star} and {rt1} signs as the pictures chat shows. {group} signs stay as they were typed.
--- @return string
function Compat.ChatIcons(text)
    local replace = C_ChatInfo and C_ChatInfo.ReplaceIconAndGroupExpressions
    if type(replace) ~= "function" or not text:find("{", 1, true) then return text end
    local out = replace(text, false, true)
    return type(out) == "string" and out or text
end

--- Open the client's color picker. `onPick(r, g, b)` comes with every color tried on it, `onCancel()` when the player
--- backs out. Whether the client has it.
--- @return boolean
function Compat.PickColor(r, g, b, onPick, onCancel)
    local picker = ColorPickerFrame
    if not picker or type(picker.SetupColorPickerAndShow) ~= "function" then return false end
    picker:SetupColorPickerAndShow({
        r = r, g = g, b = b, hasOpacity = false,
        swatchFunc = function() onPick(picker:GetColorRGB()) end,
        cancelFunc = onCancel,
    })
    return true
end

-- ── The menu of a player's name in chat ────────────────────────────────────────────────────────

--- Have fn(owner, root, context) add to every menu the client builds with one of these tags, after its own entries
--- (Menu.ModifyMenu, the client's own way for an addon). There is no way back, so call it once. How many tags took it.
--- @return number
function Compat.AddToMenus(tags, fn)
    local menu, n = Menu, 0
    if type(menu) ~= "table" or type(menu.ModifyMenu) ~= "function" then return 0 end
    for _, tag in ipairs(tags) do
        if pcall(menu.ModifyMenu, tag, fn) then n = n + 1 end
    end
    return n
end

--- Whether a frame is one of the game's chat windows, a popped-out conversation's too.
--- @return boolean
function Compat.IsChatFrame(frame)
    if isSecret(frame) or type(frame) ~= "table" then return false end
    if frame == DEFAULT_CHAT_FRAME then return true end
    for _, name in pairs(CHAT_FRAMES or {}) do
        if _G[name] == frame then return true end
    end
    return false
end

--- What was said in a chat line, by the line's id. NEVER ASK FOR A WHISPER'S: the caller has to know what kind of chat it
--- was. Nil when the client has no such line, and then a second answer of true when it has one it does not want read: a
--- line hidden from addons, or one it covered until the player asks for it.
--- @return string|nil text, boolean|nil closed
function Compat.ChatLineText(lineID)
    local info = C_ChatInfo
    if type(info) ~= "table" or type(info.GetChatLineText) ~= "function" then return nil end
    local covered = type(info.IsChatLineCensored) == "function" and info.IsChatLineCensored(lineID)
    if isSecret(covered) or covered == true then return nil, true end
    local text = info.GetChatLineText(lineID)
    if isSecret(text) then return nil, true end
    return type(text) == "string" and text ~= "" and text or nil
end

--- The character a Battle.net friend is on, from the account the client put with their menu, or nil: a name as chat writes
--- it. Where a name is two words, one that came with the first alone is nobody's.
--- @return string|nil
function Compat.BattleNetCharacter(account)
    local game = not isSecret(account) and type(account) == "table" and account.gameAccountInfo
    if isSecret(game) or type(game) ~= "table" then return nil end
    local name, realm = game.characterName, game.realmName
    if isSecret(name) or type(name) ~= "string" or name == "" then return nil end
    if RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled() then return name:find(" ", 1, true) and name or nil end
    if isSecret(realm) or type(realm) ~= "string" or realm == "" then return nil end
    return name .. "-" .. realm
end

-- ── The client's chat filters ──────────────────────────────────────────────────────────────────

--- Put a filter on one chat event, or take it off. The client calls it with (frame, event, ...) and never
--- with a message it hides from addons. Answers whether the client has the call.
--- @return boolean
function Compat.AddChatFilter(event, fn)
    local add = ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter
    if type(add) ~= "function" then return false end
    add(event, fn)
    return true
end

--- @return boolean
function Compat.RemoveChatFilter(event, fn)
    local remove = ChatFrameUtil and ChatFrameUtil.RemoveMessageEventFilter
    if type(remove) ~= "function" then return false end
    remove(event, fn)
    return true
end
