local _, NS = ...
-- modules/BoardCompact.lua — the Board tab in the small window: the search, the tags with their counts as buttons, and
-- two lines and the tags for each ad. There is no pane for the ad that is looked at, so the links in a row work, the whole
-- message is its tooltip, and what can be done about it is the menu of a right-click. What is listed and when it is
-- drawn is modules/Board.lua's.
--
-- LOAD ORDER. After modules/Board.lua, which it registers into at FILE SCOPE.

local Board = NS.Board
local L = NS.L

local BAR_BOTTOM, ROW_H, PAD = 34, 58, 10

local function paintRow(row)
    if row.ad then NS.UI.ListRow(row, row.index % 2 == 1, row.ad.id == Board.Picked().row) end
end

-- The whole message and where it was seen; nothing while a link under the mouse shows its own.
local function rowTip(row)
    if not row.ad then return nil end
    return NS.Compat.ChatIcons(row.ad.raw) .. "\n" .. L["Seen in: %s"]:format(Board.SeenIn(row.ad))
end

local function createRow(row)
    row.player = NS.UI.Label(row, "heading")
    row.player:SetPoint("TOPLEFT", row, "TOPLEFT", PAD, -5)
    row.seen = NS.UI.Label(row, "muted")
    row.seen:SetPoint("LEFT", row.player, "RIGHT", 8, 0)
    row.price = NS.UI.Label(row, "body", { justify = "RIGHT" })
    row.price:SetPoint("TOPRIGHT", row, "TOPRIGHT", -PAD, -5)
    row.message = NS.UI.Label(row, "body")
    row.message:SetPoint("TOPLEFT", row.player, "BOTTOMLEFT", 0, -3)
    row.message:SetPoint("RIGHT", row, "RIGHT", -PAD, 0)
    row.tags = NS.UI.Chips(row)
    row.tags:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", PAD, 4)
    row.tags:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -PAD, 4)
    Board.RowClicks(row)
    Board.TakeLinks(row)
    NS.UI.HotRow(row, paintRow)
    NS.Tip.Attach(row, rowTip)
end

local lines = {}      -- "3x · 5m", each made once: times -> age -> text

local function seenText(times, age)
    local byAge = lines[times]
    if not byAge then
        byAge = {}
        lines[times] = byAge
    end
    local text = byAge[age]
    if not text then
        text = times .. " \194\183 " .. age
        byAge[age] = text
    end
    return text
end

local function bindRow(row, index)
    local ad = Board.Items()[index]
    -- the tooltip of the ad that was under the mouse before the list was scrolled
    if row.hot and row.ad ~= ad then NS.Tip.HideLink(row) end
    row.ad = ad
    if not ad then return end
    local look, old, age = Board.Look(ad), Board.AgeOf(ad)
    row.player:SetText(look.name)
    row.seen:SetText(seenText(look.count, age))
    row.price:SetText(ad.price or "")
    row.message:SetText(look.line)
    row.tags:SetTags(ad.tags, row:GetWidth() - 2 * PAD)
    row:SetAlpha(old and Board.OLD_ALPHA or 1)
    paintRow(row)
end

local function chipWords(tag) return ("%s %d"):format(tag.name, Board.Counts()[tag.id] or 0) end

-- The tags there is something under, and those that are switched on.
local ids = {}
local function paintChips(view)
    local counts, on, n = Board.Counts(), Board.Picked().tags, 0
    for _, tag in ipairs(NS.Rules.All("tags")) do
        if counts[tag.id] or on[tag.id] then
            n = n + 1
            ids[n] = tag.id
        end
    end
    for i = n + 1, #ids do ids[i] = nil end
    view.chips:SetTags(ids, view.frame:GetWidth(), chipWords, on)
end

local function build(parent)
    local pane = CreateFrame("Frame", nil, parent)
    local view = { frame = pane }
    Board.MakeBar(view, pane)
    Board.FitSearch(view, view.clear)
    view.chips = NS.UI.Chips(pane, { wrap = true, onPick = Board.ToggleTag, tip = L["Show only ads with this tag. Pick several to see any of them."] })
    view.chips:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, -BAR_BOTTOM)
    view.chips:SetPoint("TOPRIGHT", pane, "TOPRIGHT", 0, -BAR_BOTTOM)
    local host = CreateFrame("Frame", nil, pane)
    host:SetPoint("TOPLEFT", view.chips, "BOTTOMLEFT", 0, -6)
    host:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", 0, 0)
    Board.MakeList(view, host, { rowHeight = ROW_H, create = createRow, bind = bindRow })
    -- another width breaks the lines of tags elsewhere
    pane:SetScript("OnSizeChanged", function() paintChips(view) end)
    return view
end

Board.LAYOUTS.compact = { build = build, paint = paintChips }
