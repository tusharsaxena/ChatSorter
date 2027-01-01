local _, NS = ...
-- modules/BoardView.lua — how the Board tab looks: the search and the filters on top, All and the tags with their counts at
-- the left, the table in the middle, and at the right the ad that is looked at, whole, with what can be done about it. What
-- is listed and when it is drawn is modules/Board.lua's.
--
-- LOAD ORDER. After modules/Board.lua, which it registers into at FILE SCOPE.

local Board = NS.Board
local L = NS.L

local RAIL_W, DETAIL_W, SPLIT = 158, 262, 8
local BAR_BOTTOM = 34                       -- where the filter bar ends, from the pane's top
local HEADER_H, ROW_H, TAG_H = 22, 25, 23
local PAD, GAP = 10, 8
-- The table's columns from the right; the message takes what is left. When it would get under MESSAGE_MIN, the tags give
-- way, and then the side.
local RIGHT = { { "age", 38 }, { "count", 34 }, { "price", 48 }, { "tags", 172 } }
local PLAYER_W, SIDE_W, MESSAGE_MIN = 100, 60, 160
local MESSAGE_ONLY, WITH_SIDE, WITH_ALL = 0, 1, 2      -- what there is room for

local HEADERS = {
    { key = "player", label = L["Player"], tip = L["Sort by who said it."] },
    { key = "side", label = L["Side"], tip = L["Sort by side: offers, then wanted, then ads that show neither."] },
    { key = "message", label = L["Message"], tip = L["Sort by what it says."] },
    { key = "tags", label = L["Tags"], tip = L["Sort by the first tag."] },
    { key = "price", label = L["Price"], tip = L["Sort by the price. Ads without one come last."], right = true },
    { key = "count", label = "#", tip = L["Sort by how often it was said."], right = true },
    { key = "age", label = L["Age"], tip = L["Sort by when it was last seen."], right = true },
}

-- ── the table ───────────────────────────────────────────────────────────────────────────────

-- Put a row's cells, or the header's buttons, in their columns.
local function place(frame, cells, room)
    local x = -PAD
    for _, col in ipairs(RIGHT) do
        local cell = cells[col[1]]
        local on = room == WITH_ALL or col[1] ~= "tags"
        cell:SetShown(on)
        if on then
            cell:ClearAllPoints()
            cell:SetPoint("RIGHT", frame, "RIGHT", x, 0)
            cell:SetWidth(col[2])
            x = x - col[2] - GAP
        end
    end
    cells.player:ClearAllPoints()
    cells.player:SetPoint("LEFT", frame, "LEFT", PAD, 0)
    cells.player:SetWidth(PLAYER_W)
    local left = PAD + PLAYER_W + GAP
    cells.side:SetShown(room >= WITH_SIDE)
    if room >= WITH_SIDE then
        cells.side:ClearAllPoints()
        cells.side:SetPoint("LEFT", frame, "LEFT", left, 0)
        cells.side:SetWidth(SIDE_W)
        left = left + SIDE_W + GAP
    end
    cells.message:ClearAllPoints()
    cells.message:SetPoint("LEFT", frame, "LEFT", left, 0)
    cells.message:SetPoint("RIGHT", frame, "RIGHT", x, 0)
end

local function paintRow(row)
    if row.ad then NS.UI.ListRow(row, row.index % 2 == 1, row.ad.id == Board.Picked().row) end
end

local function createRow(view, row)
    row.player = NS.UI.Label(row, "heading")
    row.side = NS.UI.SideChip(row, SIDE_W - 4)
    row.message = NS.UI.Label(row, "body")
    row.price = NS.UI.Label(row, "body", { justify = "RIGHT" })
    row.count = NS.UI.Label(row, "muted", { justify = "RIGHT" })
    row.age = NS.UI.Label(row, "muted", { justify = "RIGHT" })
    row.tags = NS.UI.Chips(row)
    place(row, row, view.room)
    Board.RowClicks(row)
    NS.UI.HotRow(row, paintRow)
end

local function bindRow(view, row, index)
    local ad = Board.Items()[index]
    row.ad = ad
    if not ad then return end
    local look, old, age = Board.Look(ad), Board.AgeOf(ad)
    NS.UI.SetName(row.player, look.name, NS.UI.ClassOf(ad))
    row.side:SetSide(ad.side)
    row.message:SetText(look.line)
    row.price:SetText(ad.price or "")
    row.count:SetText(look.count)
    row.age:SetText(age)
    if view.room == WITH_ALL then row.tags:SetTags(Board.ChipsOf(ad), RIGHT[4][2]) end
    row:SetAlpha(old and Board.OLD_ALPHA or 1)
    paintRow(row)
end

local function headerButton(head, def)
    local b = CreateFrame("Button", nil, head)
    b:SetHeight(HEADER_H)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetText(def.label)
    b.text:SetPoint(def.right and "RIGHT" or "LEFT", b, def.right and "RIGHT" or "LEFT", 0, 0)
    b.arrow = b:CreateTexture(nil, "OVERLAY")
    b.arrow:SetSize(8, 8)
    b.arrow:SetPoint(def.right and "RIGHT" or "LEFT", b.text, def.right and "LEFT" or "RIGHT", def.right and -2 or 2, 0)
    b:SetScript("OnClick", function() Board.SortBy(def.key) end)
    NS.Tip.Attach(b, def.tip, "chrome")
    return b
end

-- The header, which ends where the rows do, short of the scroll bar.
local function buildHeader(view, host)
    local head = CreateFrame("Frame", nil, host)
    head:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
    head:SetPoint("TOPRIGHT", host, "TOPRIGHT", -20, 0)
    head:SetHeight(HEADER_H)
    view.headers = {}
    local texts, arrows = {}, {}
    for i, def in ipairs(HEADERS) do
        local b = headerButton(head, def)
        view.headers[def.key], texts[i], arrows[i] = b, b.text, b.arrow
    end
    NS.Skin.SortHeaderBar(head, { texts = texts, arrows = arrows })
    view.head = head
end

-- What the table has room for; when that changes, every row and the header are laid out anew.
local function fitColumns(view, width)
    local need, room = 20 + 2 * PAD + PLAYER_W + GAP + MESSAGE_MIN, MESSAGE_ONLY
    for _, col in ipairs(RIGHT) do if col[1] ~= "tags" then need = need + col[2] + GAP end end
    need = need + SIDE_W + GAP
    if width <= 0 or width >= need + RIGHT[4][2] + GAP then room = WITH_ALL elseif width >= need then room = WITH_SIDE end
    if view.room == room then return end
    view.room = room
    place(view.head, view.headers, room)
    if not view.list then return end
    for _, row in ipairs(view.list.rows) do place(row, row, room) end
    view.list:Refresh()
end

local function buildTable(view, pane)
    local host = CreateFrame("Frame", nil, pane)
    host:SetPoint("TOPLEFT", pane, "TOPLEFT", RAIL_W + SPLIT, -BAR_BOTTOM)
    host:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -DETAIL_W - SPLIT, 0)
    view.tableHost = host
    buildHeader(view, host)
    fitColumns(view, 0)
    local body = CreateFrame("Frame", nil, host)
    body:SetPoint("TOPLEFT", host, "TOPLEFT", 0, -HEADER_H)
    body:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", 0, 0)
    Board.MakeList(view, body, {
        rowHeight = ROW_H,
        create = function(row) createRow(view, row) end,
        bind = function(row, index) bindRow(view, row, index) end,
    })
    host:SetScript("OnSizeChanged", function(_, w) fitColumns(view, w or 0) end)
end

-- ── the tags at the left ────────────────────────────────────────────────────────────────────

-- The first of them, for every ad that is not blocked. It has no id, and no color of its own.
local ALL = { name = L["All"] }
local ABOVE = { ALL, Board.UNFILTERED }      -- the lines over the tags

local function paintTag(row)
    NS.UI.RailRow(row, row.tag ~= nil and Board.Picked().tag == row.tag.id)
end

local function createTag(row)
    row.square = row:CreateTexture(nil, "ARTWORK")
    row.square:SetSize(9, 9)
    row.square:SetPoint("LEFT", row, "LEFT", PAD, 0)
    row.count = NS.UI.Label(row, "muted", { justify = "RIGHT" })
    row.count:SetPoint("RIGHT", row, "RIGHT", -PAD, 0)
    row.name = NS.UI.Label(row, "body")
    row.name:SetPoint("LEFT", row.square, "RIGHT", 8, 0)
    row.name:SetPoint("RIGHT", row.count, "LEFT", -4, 0)
    row.line = row:CreateTexture(nil, "ARTWORK")      -- between those over the tags and the tags
    row.line:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", PAD, 0)
    row.line:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -PAD, 0)
    row.line:SetHeight(NS.PixelSize(row, 1))
    NS.Skin.Divider(row.line)
    row:SetScript("OnClick", function(self) if self.tag then Board.SetTag(self.tag.id) end end)
    NS.UI.HotRow(row, paintTag)
end

local function bindTag(row, index)
    local tag = ABOVE[index] or NS.Rules.All("tags")[index - #ABOVE]
    row.tag = tag
    row.line:SetShown(index == #ABOVE)
    if not tag then return end
    local r, g, b = NS.UI.TagColor(tag)
    row.square:SetColorTexture(r, g, b, 1)
    row.name:SetText(tag.name)
    local counts = Board.Counts()
    row.count:SetText(tostring(tag == ALL and counts.all or counts.tags[tag.id] or 0))
    paintTag(row)
end

local function buildRail(view, pane)
    local host = CreateFrame("Frame", nil, pane)
    host:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, -BAR_BOTTOM)
    host:SetPoint("BOTTOMLEFT", pane, "BOTTOMLEFT", 0, 0)
    host:SetWidth(RAIL_W)
    view.rail = NS.MakeList(host, { rowHeight = TAG_H, bar = false, create = createTag, bind = bindTag })
end

-- ── the ad at the right ─────────────────────────────────────────────────────────────────────

local FACTS = { { "side", L["Side"] }, { "price", L["Price"] }, { "seen", L["Seen in"] }, { "times", L["Repeats"] }, { "last", L["Last seen"] } }
local BOX_PAD, FACT_H = 8, 17
local BELOW_BOX = 208      -- what the pane needs under the message, at least

local function chosen() return NS.Store.Get(Board.Picked().row) end

local function buildButtons(view, detail)
    local function on(fn) return function(b) local row = chosen() if row then fn(row, b) end end end
    local defs = {
        { "whisper", 78, L["Whisper"], on(Board.Whisper), { primary = true, tip = L["Opens the chat box with the name. Nothing is sent."] } },
        { "invite", 62, L["Invite"], on(Board.Invite), { tip = L["Invite the player to your group."] } },
        { "betterwho", 88, L["Better Who"], on(Board.OpenCard), { tip = L["See who this is, in Better Who."] } },
        { "tags", 96, L["Change tags"], on(function(row, b) NS.ContextMenu(b, Board.TagRows(row.id)) end),
            { tip = L["For this ad and when it is said again. The rules stay as they are."] } },
        { "test", 58, L["Test"], on(Board.Test), { tip = L["See which rules match this ad, and why."] } },
        { "mute", 68, L["Mute"], on(function(row, b) NS.ContextMenu(b, Board.MuteRows(row)) end),
            { tip = L["Hide everything this player says, in chat and here."] } },
    }
    view.buttons = {}
    for _, def in ipairs(defs) do view.buttons[def[1]] = NS.UI.Button(detail, unpack(def, 2)) end
    local mute = view.buttons.mute
    mute.arrow = mute:CreateTexture(nil, "OVERLAY")
    mute.arrow:SetSize(8, 8)
    mute.arrow:SetPoint("RIGHT", mute, "RIGHT", -6, 0)
    mute.arrow:SetTexture(NS.Icon("chevron-down"))
    NS.Skin.Mark(mute.arrow)
end

-- Two rows of buttons at the pane's foot, those that do not fit the ad left out.
local BUTTON_ROWS = { { "whisper", "invite", "betterwho" }, { "tags", "mute", "test" } }
local function placeButtons(view, detail, isPlayer)
    for r, keys in ipairs(BUTTON_ROWS) do
        local x = PAD
        for _, key in ipairs(keys) do
            local b = view.buttons[key]
            local shown = key == "tags" or key == "test" or isPlayer and (key ~= "betterwho" or NS.Compat.HasPlayerCard())
            b:SetShown(shown)
            if shown then
                b:ClearAllPoints()
                b:SetPoint("BOTTOMLEFT", detail, "BOTTOMLEFT", x, PAD + (#BUTTON_ROWS - r) * (NS.UI.BUTTON_H + 5))
                x = x + b:GetWidth() + 5
            end
        end
    end
end

-- The message box as high as its text, as far as there is room for the rest; a longer text ends in dots. While the pane's height is
-- not known yet, all of the text.
local function fitMessage(d)
    local high = d:GetHeight() or 0
    local room = high > 0 and math.max(60, high - BELOW_BOX) or math.huge
    d.message:SetHeight(0)
    local h = math.min(math.max(d.message:GetStringHeight(), 14), room - 2 * BOX_PAD)
    d.message:SetHeight(h)
    d.box:SetHeight(h + 2 * BOX_PAD)
end

-- Once more in the first frame it is seen in: a font the client had not loaded yet has another height by then.
local function fitAgain(d)
    d.box:SetScript("OnUpdate", function(box)
        box:SetScript("OnUpdate", nil)
        fitMessage(d)
    end)
end

local function buildDetail(view, pane)
    local d = CreateFrame("Frame", nil, pane)
    d:SetPoint("TOPRIGHT", pane, "TOPRIGHT", 0, -BAR_BOTTOM)
    d:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", 0, 0)
    d:SetWidth(DETAIL_W)
    view.detail = d
    d.pick = NS.UI.Label(d, "muted", { justify = "CENTER", wrap = true })
    d.pick:SetPoint("LEFT", d, "LEFT", 20, 0)
    d.pick:SetPoint("RIGHT", d, "RIGHT", -20, 0)
    d.pick:SetText(L["Click an ad to read all of it."])

    local on = CreateFrame("Frame", nil, d)
    on:SetAllPoints(d)
    d.on = on
    d.name = NS.UI.Label(on, "heading", { font = "GameFontNormalLarge" })
    d.name:SetPoint("TOPLEFT", on, "TOPLEFT", PAD, -6)
    d.name:SetPoint("TOPRIGHT", on, "TOPRIGHT", -PAD, -6)
    d.box = CreateFrame("Frame", nil, on, "BackdropTemplate")
    d.box:SetPoint("TOPLEFT", d.name, "BOTTOMLEFT", 0, -8)
    d.box:SetPoint("TOPRIGHT", d.name, "BOTTOMRIGHT", 0, -8)
    NS.Skin.Inset(d.box)
    d.message = NS.UI.Label(d.box, "body", { font = "GameFontHighlight", wrap = true })
    d.message:SetNonSpaceWrap(true)
    d.message:SetJustifyV("TOP")
    d.message:SetPoint("TOPLEFT", d.box, "TOPLEFT", BOX_PAD, -BOX_PAD)
    -- a width of its own: one that goes by its anchors is not known yet when the board first opens, and the text counts as one line
    d.message:SetWidth(DETAIL_W - 2 * PAD - 2 * BOX_PAD)
    Board.TakeLinks(d.box)
    d.chips = NS.UI.Chips(on, { wrap = true })
    d.chips:SetPoint("TOPLEFT", d.box, "BOTTOMLEFT", 0, -8)
    d.chips:SetWidth(DETAIL_W - 2 * PAD)
    d.facts = {}
    for i, def in ipairs(FACTS) do
        local label = NS.UI.Label(on, "muted")
        label:SetPoint("TOPLEFT", d.chips, "BOTTOMLEFT", 0, -8 - (i - 1) * FACT_H)
        label:SetWidth(70)
        label:SetText(def[2])
        local value = NS.UI.Label(on, "body")
        value:SetPoint("LEFT", label, "RIGHT", 10, 0)
        value:SetPoint("RIGHT", d.box, "RIGHT", 0, 0)
        d.facts[def[1]] = value
    end
    d.side = NS.UI.SideChip(on)
    d.side:SetPoint("LEFT", d.facts.side, "LEFT", 0, 0)
    buildButtons(view, on)
    d:HookScript("OnSizeChanged", function() if d.on:IsShown() then fitMessage(d) end end)
end

local function paintDetail(view)
    local d, row = view.detail, chosen()
    d.pick:SetShown(row == nil)
    d.on:SetShown(row ~= nil)
    if not row then return end
    local look, _, age = Board.Look(row), Board.AgeOf(row)
    NS.UI.SetName(d.name, look.full, NS.UI.ClassOf(row))
    d.message:SetText(NS.Compat.ChatIcons(NS.Clean.Shown(row.raw)))
    fitMessage(d)
    if d.fitted ~= row.raw then
        d.fitted = row.raw
        fitAgain(d)
    end
    d.chips:SetTags(Board.ChipsOf(row), DETAIL_W - 2 * PAD)
    d.side:SetSide(row.side)
    d.facts.side:SetText(row.side and "" or L["not clear"])
    d.facts.price:SetText(row.price or L["not given"])
    d.facts.seen:SetText(Board.SeenIn(row))
    d.facts.times:SetText(row.count == 1 and L["1 time"] or L["%d times"]:format(row.count))
    d.facts.last:SetText(age == L["now"] and L["just now"] or L["%s ago"]:format(age))
    placeButtons(view, d.on, not row.addon)
end

-- ── the filters, and all of it ────────────────────────────────────────────────────────────────

local function buildFilters(view, pane)
    local bar = CreateFrame("Frame", nil, pane)
    bar:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, -6)
    bar:SetPoint("TOPRIGHT", pane, "TOPRIGHT", 0, -6)
    bar:SetHeight(NS.UI.BUTTON_H)
    view.clear = NS.UI.Button(bar, 60, L["Clear"], function() Board.ClearFilters() end, { tip = L["Take every filter off."] })
    view.clear:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
    view.channel = NS.UI.Button(bar, 150, "", function(b) NS.ContextMenu(b, Board.ChannelRows()) end,
        { tip = L["Only ads seen in one channel."] })
    view.channel:SetPoint("RIGHT", view.clear, "LEFT", -6, 0)
    view.since = NS.UI.Button(bar, 130, "", function(b) NS.ContextMenu(b, Board.SinceRows()) end,
        { tip = L["Only ads seen in the last minutes or hours."] })
    view.since:SetPoint("RIGHT", view.channel, "LEFT", -6, 0)
    for _, b in ipairs({ view.channel, view.since }) do
        b.arrow = b:CreateTexture(nil, "OVERLAY")
        b.arrow:SetSize(8, 8)
        b.arrow:SetPoint("RIGHT", b, "RIGHT", -6, 0)
        b.arrow:SetTexture(NS.Icon("chevron-down"))
        b.text:SetPoint("RIGHT", b, "RIGHT", -16, 0)
        NS.Skin.Mark(b.arrow)
    end
    view.side = NS.UI.Choice(bar, {
        { "both", L["Both"], L["Every ad, also one whose words show neither side."] },
        { "offer", L["Offers"], L["Only ads of players who have something to give."] },
        { "want", L["Wanted"], L["Only ads of players who are looking for something."] },
    }, 66, function(key) Board.SetSide(NS.Side.Tidy(key)) end)
    view.side:SetPoint("RIGHT", view.since, "LEFT", -6, 0)
    view.search = NS.MakeSearchBox(bar, nil, { hint = L["Search players and messages"], onChange = Board.SetSearch })
    if not view.search then return end
    view.search:SetPoint("LEFT", bar, "LEFT", 0, 0)
    view.search:SetPoint("RIGHT", view.side, "LEFT", -6, 0)
end

local function rule(pane, point, x)
    local t = pane:CreateTexture(nil, "ARTWORK")
    t:SetPoint("TOP" .. point, pane, "TOP" .. point, x, -BAR_BOTTOM)
    t:SetPoint("BOTTOM" .. point, pane, "BOTTOM" .. point, x, 0)
    t:SetWidth(NS.PixelSize(pane, 1))
    NS.Skin.Divider(t)
end

local function build(parent)
    local view = { frame = CreateFrame("Frame", nil, parent) }
    buildFilters(view, view.frame)
    buildRail(view, view.frame)
    buildTable(view, view.frame)
    buildDetail(view, view.frame)
    rule(view.frame, "LEFT", RAIL_W + SPLIT / 2)
    rule(view.frame, "RIGHT", -DETAIL_W - SPLIT / 2)
    return view
end

local function paint(view)
    local picked = Board.Picked()
    view.since.text:SetText(L["Seen: %s"]:format(Board.SinceText()))
    view.channel.text:SetText(L["Channel: %s"]:format(Board.ChannelText()))
    view.side:Set(picked.side or "both")
    NS.UI.SetOn(view.since, picked.since ~= nil)
    NS.UI.SetOn(view.channel, picked.channel ~= nil)
    for key, b in pairs(view.headers) do
        b.arrow:SetShown(key == picked.sort)
        if key == picked.sort then b.arrow:SetTexture(NS.Icon(picked.desc and "chevron-down" or "chevron-up")) end
    end
    if view.rail then view.rail:SetCount(#NS.Rules.All("tags") + #ABOVE) end
    paintDetail(view)
end

Board.VIEW = { build = build, paint = paint }
