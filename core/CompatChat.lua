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

-- ── The chat windows ───────────────────────────────────────────────────────────────────────────

--- The main chat window, where print and most addons write. Nil when there is none.
function Compat.DefaultChatFrame() return DEFAULT_CHAT_FRAME end

local MAX_CHAT_WINDOWS = 10   -- the client's Constants.ChatFrameConstants.MaxChatWindows, on both clients

--- The chat windows the player has open. Three kinds are left out:
---  - one that is not open: the client copies lines into it when it pops a conversation out, and a hook
---    there makes that copy fail half way;
---  - a temporary one, which is a whisper's or a pet battle's;
---  - the combat log, which gets a line for every blow.
--- @return table
function Compat.OpenChatFrames()
    local out, active = {}, FCF_IsChatWindowIndexActive
    for i = 1, MAX_CHAT_WINDOWS do
        local frame = _G["ChatFrame" .. i]
        if type(frame) == "table" and frame ~= COMBATLOG and not frame.isTemporary
            and (frame == DEFAULT_CHAT_FRAME or active == nil or active(i)) then
            out[#out + 1] = frame
        end
    end
    if #out == 0 and DEFAULT_CHAT_FRAME then out[1] = DEFAULT_CHAT_FRAME end
    return out
end

--- Hear every line a chat window is given, after the window has it: a post-hook, so AddMessage itself is
--- never replaced. There is no way to take a hook out again, so `armed` is asked first and a line costs
--- one call while nothing listens. `fn` gets the window, the text (which may be secret), the chat event
--- the game's own handler passes with a player's line (nil for anything else) and the call stack.
--- @return boolean hooked
function Compat.HookChatLines(frame, armed, fn)
    if hooksecurefunc == nil or type(frame) ~= "table" or type(frame.AddMessage) ~= "function" then return false end
    hooksecurefunc(frame, "AddMessage", function(self, text, _, _, _, _, _, _, event)
        -- level 2 leaves this function out of the stack
        if armed() then fn(self, text, event, debugstack and debugstack(2, 30, 10)) end
    end)
    return true
end

--- Call fn(text, r, g, b) for every line a window holds, oldest first. A secret line is skipped.
--- @return boolean whether the window can be read
function Compat.EachChatLine(frame, fn)
    if type(frame.GetNumMessages) ~= "function" or type(frame.GetMessageInfo) ~= "function" then return false end
    for i = 1, frame:GetNumMessages() do
        local text, r, g, b = frame:GetMessageInfo(i)
        if not isSecret(text) and type(text) == "string" then fn(text, r, g, b) end
    end
    return true
end

--- Take lines out of a chat window through its own RemoveMessagesByPredicate, in one pass. `wants` says how
--- many of each exact text to take; the newest go, so an older line with the same text stays. The client
--- walks the lines oldest first on both clients (Blizzard_SharedXML's CircularBufferMixin:RemoveIf). A
--- secret line is never compared and never goes.
--- @param wants table { [text] = count }
--- @return number|nil removed nil where the window cannot do it
function Compat.RemoveNewestLines(frame, wants)
    if type(frame.RemoveMessagesByPredicate) ~= "function" then return nil end
    local left, removed = {}, 0
    if not Compat.EachChatLine(frame, function(text)
        if wants[text] then left[text] = (left[text] or 0) + 1 end
    end) then return nil end
    frame:RemoveMessagesByPredicate(function(text)
        if isSecret(text) or text == nil or not wants[text] then return false end
        local n = left[text] or 0
        left[text] = n - 1
        if n > wants[text] then return false end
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

--- Read a call stack: the first addon on it that is neither Blizzard's nor a library, and whether it goes
--- through the game's chat event handler.
--- @return string|nil addon, boolean handler
function Compat.StackOwner(stack)
    if isSecret(stack) or type(stack) ~= "string" then return nil, false end
    local addon, handler = nil, false
    for line in stack:gmatch("[^\r\n]+") do
        handler = handler or isChatHandler(line)
        local folder = not addon and line:match("AddOns[/\\]([^/\\%]:]+)[/\\]")
        if folder and not folder:find("^Blizzard_") and not isLibrary(folder, line) then addon = folder end
    end
    return addon, handler
end

-- ── Who said it, and when ──────────────────────────────────────────────────────────────────────

-- An answer that is hidden from addons counts as yes: it is asked to keep a friend's line in chat.
local function yes(answer) return isSecret(answer) or answer == true end

local function isFriend(guid)
    if C_FriendList and C_FriendList.IsFriend and yes(C_FriendList.IsFriend(guid)) then return true end
    local info = C_BattleNet and C_BattleNet.GetAccountInfoByGUID and C_BattleNet.GetAccountInfoByGUID(guid)
    return isSecret(info) or type(info) == "table" and yes(info.isFriend)
end

--- Whether the sender of a line is someone the player knows: "self", "friend" (Battle.net friends too), "guild" or
--- "group", nil for a stranger, and "unsure" when the client says nothing about who it was.
--- @return string|nil
function Compat.KnownSender(guid)
    if type(guid) ~= "string" or guid == "" then return "unsure" end
    local me = UnitGUID and UnitGUID("player")
    if not isSecret(me) and guid == me then return "self" end
    if isFriend(guid) then return "friend" end
    if IsGuildMember and yes(IsGuildMember(guid)) then return "guild" end
    if IsGUIDInGroup and yes(IsGUIDInGroup(guid)) then return "group" end
    return nil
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
