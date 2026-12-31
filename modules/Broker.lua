local addonName, NS = ...
-- modules/Broker.lua — NS.Broker, a second LibDataBroker object for bars such as Titan Panel and ElvUI: its title says what is new
-- on the board (modules/Fresh.lua) in one of three views, and the floating ring's list (modules/FreshList.lua) opens on it.
-- docs/data-flow.md, "The broker".
--
-- BESIDE THE LAUNCHER (core/LauncherSetup.lua), never given to LibDBIcon: a documented deviation (docs/ARCHITECTURE.md).
--
-- THE TITLE is written only when it changes, and no more often than every EVERY_S: each write makes every bar draw. It is always
-- kept, since the addon cannot know whether a bar shows it. A color code in it is this addon's own.
--
-- NO OnTooltipShow. With one, some bars would show a tooltip over the list.
--
-- LOAD ORDER. After modules/Notify.lua, Fresh.lua and Float.lua, whose steps of the same lists come before this file's, and
-- core/PerfSetup.lua (NS.Perf), at FILE SCOPE.
local Broker = {}
NS.Broker = Broker

local L, Perf = NS.L, NS.Perf

Broker.NAME = addonName .. "Ads"
Broker.EVERY_S = 0.2

--- The title's views, in the order a Shift-click goes through them, and what the list may show.
Broker.VIEWS = { "count", "latest", "tags" }
Broker.VIEW_NAMES = { count = L["Number of new ads"], latest = L["Latest ad"], tags = L["New ads by tag"] }
Broker.LISTS = { "both", "tags", "ads" }
Broker.LIST_NAMES = { both = L["Tags and ads"], tags = L["Only tags"], ads = L["Only ads"] }

--- The orders of the tags, in the title and in the list (NS.Fresh.Tags).
Broker.ORDERS = { "busy", "newest", "tags" }
Broker.ORDER_NAMES = { busy = L["busiest first"], newest = L["newest first"], tags = L["as on the Tags tab"] }

-- What the menu offers of the numbers; the settings page has the steps between.
local LETTERS, MOST_TAGS, ADS, WIDTHS = { 20, 40, 60, 80 }, { 1, 2, 3, 4, 5, 6 }, { 3, 5, 10, 15 }, { 300, 380, 460, 540, 620 }

local GAP = "  "
local FRONT = " "      -- a bar puts the title right against the picture

local object            -- the data object, or nil without the library
local shown             -- the id of the ad the title says, in the view of the latest
local last              -- when the title was written
local timer

local function config() return NS.db.profile.broker end

--- The data object, or nil without LibDataBroker.
function Broker.Object() return object end

-- ---------------------------------------------------------------------------------------------
-- THE TITLE
-- ---------------------------------------------------------------------------------------------

-- `words` in a color. A bar in them is shown as one, so that they bring no code of their own.
local function colored(words, r, g, b)
    words = words:gsub("|", "||")
    if not r then return words end
    local function byte(v) return math.floor(v * 255 + 0.5) end
    return ("|cff%02x%02x%02x%s|r"):format(byte(r), byte(g), byte(b), words)
end

-- The first `most` characters. A character may be more than one byte, and each after its first is from 0x80 to 0xBF.
local function cut(text, most)
    local n = 0
    for at in text:gmatch("()[^\128-\191]") do
        n = n + 1
        if n > most then return (text:sub(1, at - 1):gsub(" +$", "")) .. "..." end
    end
    return text
end

local function newWords(n) return L["%d new"]:format(n) end

local SAYS = {
    count = function() return newWords(NS.Fresh.Count()) end,
    latest = function(c)
        local n, row = NS.Fresh.Count(), NS.Fresh.Latest(1)[1]
        shown = row and row.id or nil
        if not row then return newWords(n) end
        local name, text = NS.Fresh.Words(row)
        text = cut(text, c.letters)
        if c.name and name ~= "" then text = colored(name, NS.SkinColor("text.heading")) .. ": " .. text end
        return n > 0 and n .. " " .. text or text
    end,
    tags = function(c)
        local out = {}
        for i, new in ipairs(NS.Fresh.Tags(c.order)) do
            if i > c.tags then break end
            out[i] = colored(new.tag.name, NS.UI.TagColor(new.tag)) .. " " .. new.n
        end
        return #out > 0 and table.concat(out, GAP) or L["no new tags"]
    end,
}

-- One of a kind, and more than one.
local ALERTS = {
    warning = { L["%d warning"], L["%d warnings"] },
    wanted = { L["%d wanted"], L["%d wanted"] },
    addon = { L["%d addon message"], L["%d addon messages"] },
    suggestion = { L["%d suggestion"], L["%d suggestions"] },
}

local function alerts(c)
    local out = ""
    for _, kind in ipairs(NS.Notify.KINDS) do
        local n = c.alerts[kind] and NS.Notify.IsOn(kind) and NS.Notify.Count(kind) or 0
        if n > 0 then out = out .. GAP .. colored(ALERTS[kind][n == 1 and 1 or 2]:format(n), NS.Notify.Color(kind)) end
    end
    return out
end

-- What says that the ads are made up (preview-mode). A title has no strip, so it is a word in front.
local MADE_UP = { test = L["TEST"], sim = L["SIM"] }

local function title()
    if NS.IsStoodDown() then return FRONT .. L["off"] end
    local c, demo = config(), NS.World.Demo()
    local text = (SAYS[c.view] or SAYS.count)(c) .. alerts(c)
    return FRONT .. (demo and MADE_UP[demo] .. GAP .. text or text)
end

local function write()
    if timer then NS.addon:CancelTimer(timer) end
    timer = nil
    if not object then return end
    local t0 = Perf.on and debugprofilestop()
    local text = title()
    if object.text ~= text then object.text, last = text, GetTime() end
    if t0 then Perf.Note("brokerDraw", debugprofilestop() - t0) end
end

local function onTimer()
    timer = nil
    write()
end

--- Bring the title up to date, now or once EVERY_S has gone by since it last changed.
function Broker.Paint()
    if timer or not object then return end
    local wait = last and last + Broker.EVERY_S - GetTime() or 0
    if wait > 0 then timer = NS.addon:ScheduleTimer(onTimer, wait) else write() end
end

-- ---------------------------------------------------------------------------------------------
-- CLICKS
-- ---------------------------------------------------------------------------------------------

local function choose(key, value)
    NS.SetByPath("broker." .. key, value)
    NS.Helpers.RefreshScalars()
end

--- Go to the next view of the title, after the last to the first.
function Broker.NextView()
    local at = 0
    for i, view in ipairs(Broker.VIEWS) do if view == config().view then at = i end end
    choose("view", Broker.VIEWS[at % #Broker.VIEWS + 1])
end

-- The board, or the window closed when the board is on the screen; on the ad that the title says.
local function toggleBoard()
    local id = config().view == "latest" and shown
    if NS.Board.OnScreen() or not (id and NS.Board.Reveal(id)) then NS.Float.ToggleBoard() end
end

-- THE MENU. It stays open at a pick, so that what it changes can be seen on the bar. What the picked view does not use is gray.

-- One entry for each value of a setting, the one it has ticked, put after `rows`' last. `names`: value -> words, else the value.
local function addValues(rows, key, values, names)
    for _, value in ipairs(values) do
        rows[#rows + 1] = { value = key .. value, label = names and names[value] or tostring(value), keepOpen = true, radio = true,
            selected = function() return config()[key] == value end, onClick = function() choose(key, value) end }
    end
    return rows
end

local function without(key, value) return function() return config()[key] ~= value end end

local function alertRows()
    local rows = {}
    for i, kind in ipairs(NS.Notify.KINDS) do
        rows[i] = { value = "alerts" .. kind, label = NS.Notify.NAMES[kind], keepOpen = true, disabled = function() return not NS.Notify.IsOn(kind) end,
            selected = function() return config().alerts[kind] end, onClick = function() choose("alerts." .. kind, not config().alerts[kind]) end }
    end
    return rows
end

local function sub(label, rows, disabled) return { value = label, label = label, submenu = rows, keepOpen = true, disabled = disabled } end

local function addTitle(rows)
    rows[#rows + 1] = { title = true, label = L["The title shows"] }
    addValues(rows, "view", Broker.VIEWS, Broker.VIEW_NAMES)
    rows[#rows + 1] = { divider = true }
    rows[#rows + 1] = { value = "name", label = L["Player's name"], keepOpen = true, disabled = without("view", "latest"),
        selected = function() return config().name end, onClick = function() choose("name", not config().name) end }
    rows[#rows + 1] = sub(L["Letters of the ad"], addValues({}, "letters", LETTERS), without("view", "latest"))
    rows[#rows + 1] = sub(L["Tags in the title"], addValues({}, "tags", MOST_TAGS), without("view", "tags"))
    rows[#rows + 1] = sub(L["Alerts in the title"], alertRows())
end

local function addList(rows)
    rows[#rows + 1] = { title = true, label = L["The list shows"] }
    addValues(rows, "list", Broker.LISTS, Broker.LIST_NAMES)
    rows[#rows + 1] = { divider = true }
    rows[#rows + 1] = sub(L["Ads in the list"], addValues({}, "ads", ADS), function() return config().list == "tags" end)
    rows[#rows + 1] = sub(L["Width of the list"], addValues({}, "width", WIDTHS))
end

local function openMenu()
    local rows = {}
    addTitle(rows)
    addList(rows)
    rows[#rows + 1] = { divider = true }
    rows[#rows + 1] = sub(L["Order of the tags"], addValues({}, "order", Broker.ORDERS, Broker.ORDER_NAMES))
    rows[#rows + 1] = { value = "settings", label = L["Settings"], onClick = function() NS.OpenOptionsPanel("floating") end }
    if not NS.ContextMenu(UIParent, rows, { cursor = true }) then NS.OpenOptionsPanel("floating") end
end

-- While the addon is off a click does what one on the minimap button does then (slash-commands-§7).
local function passOn(frame, button)
    local launcher = NS.Launcher:Object()
    if launcher then launcher.OnClick(frame, button) else NS.OpenOptionsPanel() end
end

local function onClick(frame, button)
    NS.FreshList.Close()
    if NS.IsStoodDown() then return passOn(frame, button) end
    if button == "RightButton" then return openMenu() end
    if NS.Compat.IsShiftKeyDown() then return Broker.NextView() end
    toggleBoard()
end

local function onEnter(frame)
    if not frame then return end
    local c = config()
    NS.FreshList.Enter(frame, { tags = c.list ~= "ads", ads = c.list ~= "tags" and c.ads or 0, place = "center",
        width = c.width, order = c.order })
end

-- ---------------------------------------------------------------------------------------------
-- THE OBJECT
-- ---------------------------------------------------------------------------------------------

local funnel = NS.Icon("gi:funnel")
local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
object = LDB and LDB:NewDataObject(Broker.NAME, {
    type = "data source",
    label = L["%s: Ads"]:format(NS.Constants.BRAND),
    text = FRONT .. newWords(0),
    icon = funnel or NS.Constants.LOGO_ICON_PATH,
    OnClick = onClick,
    OnEnter = onEnter,
    OnLeave = function(frame) NS.FreshList.Leave(frame) end,
}) or nil

-- The funnel is white; a bar that reads these three fields tints it.
local function tint()
    if object and funnel then object.iconR, object.iconG, object.iconB = NS.Float.PictureColor() end
end
tint()

if NS.Skin and NS.Skin.OnLooksChanged then
    NS.Skin.OnLooksChanged(function()
        tint()
        if NS.db then Broker.Paint() end
    end)
end

-- At once, so that a made-up ad does not stay, nor lead to one of the player's own.
NS.World.AFTER_TURN[#NS.World.AFTER_TURN + 1] = write

NS.STAND_UP[#NS.STAND_UP + 1] = write
NS.STAND_DOWN[#NS.STAND_DOWN + 1] = write
