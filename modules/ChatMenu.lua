local _, NS = ...
-- modules/ChatMenu.lua — NS.ChatMenu: Filter and Mute in the menu the game opens on a right-click on a player's name in
-- chat. docs/data-flow.md, "The chat menu". Neither does anything by itself: Filter opens a new rule that is not saved, and
-- Mute the Muted tab with the name in its box.
--
-- WHISPERS ARE NEVER READ. READ below is every kind of chat whose text may be asked for; for any other, and for a line
-- that does not say what it is, there is Mute alone.
--
-- NOTHING OF THE GAME'S IS CHANGED: the entries are added through the client's own Menu.ModifyMenu (NS.Compat.AddToMenus),
-- and nothing is written on the menu's context. An addition cannot be taken back, so each menu asks first whether it is wanted.
--
-- LOAD ORDER. After core/ChatSorter.lua, whose NS.STAND_UP it adds its step to at FILE SCOPE.
local ChatMenu = {}
NS.ChatMenu = ChatMenu

local L = NS.L

-- A name in chat opens the first, a Battle.net friend's the second (Blizzard's FriendsFrame.lua, on both clients).
local MENUS = { "MENU_UNIT_FRIEND", "MENU_UNIT_BN_FRIEND" }
-- The kinds of chat as a name's link gives them: a leader's line and a raid warning go by PARTY and RAID.
local READ = { CHANNEL = true, SAY = true, YELL = true, GUILD = true, PARTY = true, RAID = true }

local menus = 0

local function plain(value)
    if NS.Compat.IsSecret(value) or type(value) ~= "string" or value == "" then return nil end
    return value
end

local function isWanted() return not NS.IsStoodDown() and NS.GetSetting("chatMenu") == true end

-- ── what the menu is about ──────────────────────────────────────────────────────────────────

local function isBattleNet(context)
    local id = context.bnetIDAccount
    return NS.Compat.IsSecret(id) or id ~= nil
end

-- `chatTarget` is the name as chat has it; of `name` the client cuts the realm off.
local function whoOf(context)
    if isBattleNet(context) then return NS.Compat.BattleNetCharacter(context.accountInfo) end
    return plain(context.chatTarget) or plain(context.name)
end

-- The client gives the line's id as text, cut out of the link.
local function lineOf(context)
    local id = context.lineID
    if NS.Compat.IsSecret(id) then return nil end
    id = tonumber(id)
    return id and id > 0 and id or nil
end

-- The same menus open on the friends list, the who list and a guild's own chat, which are none of ours.
local function isInChat(context)
    return plain(context.chatType) ~= nil or lineOf(context) ~= nil or NS.Compat.IsChatFrame(context.chatFrame)
end

-- What was said, and the key of where when we heard it. Nil when it may not be read, or cannot be.
local function saidIn(context)
    if isBattleNet(context) or not READ[plain(context.chatType) or ""] then return nil end
    local lineID = lineOf(context)
    if not lineID then return nil end
    local text, closed = NS.Compat.ChatLineText(lineID)
    if closed then return nil end
    local heard, channel = NS.Listen.Said(lineID)
    return text or heard, channel
end

-- ── the entries ─────────────────────────────────────────────────────────────────────────────

-- What a name in chat leads to is the player's own, not test mode's or a simulation's.
local function endDemo()
    if NS.IsTestMode() then NS.ToggleTestMode() end
    if NS.Sim and NS.Sim:IsActive() then NS.Sim:Stop() end
end

local function filter(raw, channel, who)
    if NS.IsStoodDown() then return end
    endDemo()
    local item = NS.RuleFrom.Message(raw, who)
    if not item then return end
    NS.Debug("UI", "chat menu: a new rule from a message")
    NS.RulesTab.NewFromMessage(raw, channel, item)
end

local function mute(who)
    if NS.IsStoodDown() then return end
    endDemo()
    NS.Debug("UI", "chat menu: a name for the Muted tab")
    NS.MutedTab.Prefill(who)
end

local function unmute(who)
    if NS.IsStoodDown() then return end
    endDemo()
    local class = NS.Store.MutedClass(who)
    if NS.Store.Unmute(who) then NS.Print(L["%s is not muted any more."]:format(NS.UI.NameWords(who, class))) end
    NS.MutedTab.Repaint()
end

local function add(root, context)
    if not isInChat(context) then return end
    local who = whoOf(context)
    if not who or NS.Store.IsOwn(who) then return end
    local raw, channel = saidIn(context)
    root:CreateDivider()
    root:CreateTitle(NS.Constants.BRAND_SHORT)
    if raw and NS.RuleFrom.IsPossible(raw, who) then
        root:CreateButton(L["Filter"], function() filter(raw, channel, who) end)
    end
    if NS.Store.IsMuted(who) then
        root:CreateButton(L["Unmute"], function() unmute(who) end)
    else
        root:CreateButton(L["Mute"], function() mute(who) end)
    end
end

--- The client calls this for every menu of the two kinds, once its own entries are in.
function ChatMenu.OnMenu(_, root, context)
    if not isWanted() or type(root) ~= "table" or type(context) ~= "table" then return end
    NS.World.Live(add, root, context)
end

--- For the diagnostics report: how many of the two menus take our entries.
function ChatMenu.Status() return menus end

-- The client goes through the additions by their number, which grows, so a late one tends to come last. A frame after the
-- login the other addons have made theirs.
local function install()
    if menus == 0 then menus = NS.Compat.AddToMenus(MENUS, function(...) ChatMenu.OnMenu(...) end) end
end

NS.STAND_UP[#NS.STAND_UP + 1] = function()
    if menus == 0 then NS.addon:ScheduleTimer(install, 0) end
end
