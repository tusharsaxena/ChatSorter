local _, NS = ...
-- modules/FloatTicker.lua — the floating ticker (modules/Float.lua): one line with the latest ad, in plain words. Only what is on
-- the board as an ad gets there (modules/Fresh.lua), so never a whisper and never an addon's line. A click opens the board on
-- that ad.
--
-- LOAD ORDER. After modules/Float.lua, at FILE SCOPE.
local Float, Fresh = NS.Float, NS.Fresh
local L = NS.L

local HEIGHT, PICTURE = 28, 18
local PAD, GAP, SQUARE = 6, 6, 8
local NAME_W = 90           -- the most a player's name takes
local FLASH_S = 0.8

local seq, at = 0, 0        -- the ad on show, as modules/Fresh.lua's number, and when it came
local timer

local function build(f)
    Float.MakePanel(f)
    f.flash = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    f.flash:SetAllPoints(f)
    f.flash:SetTexture("Interface\\Buttons\\WHITE8X8")
    Float.MakeWave(f.flash, FLASH_S)
    f.picture = Float.MakePicture(f)
    f.picture:SetPoint("LEFT", f, "LEFT", PAD, 0)
    f.square = f:CreateTexture(nil, "ARTWORK")
    f.square:SetSize(SQUARE, SQUARE)
    f.square:SetPoint("LEFT", f.picture, "RIGHT", GAP, 0)
    f.name = NS.UI.Label(f, "heading")
    f.name:SetPoint("LEFT", f.square, "RIGHT", GAP, 0)
    f.count = NS.UI.Label(f, "muted", { justify = "RIGHT" })
    f.text = NS.UI.Label(f, "body")
    f.rest = NS.UI.Label(f, "muted")
    f.rest:SetPoint("LEFT", f.picture, "RIGHT", GAP, 0)
    f.rest:SetText(L["Waiting for ads"])
    NS.Tip.Attach(f, function()
        local row = f.row and NS.Store.Get(f.row)
        local hint = L["Click for the board, right-click for the menu."]
        if not row then return hint end
        local name, text = Fresh.Words(row)
        return name .. ": " .. text .. "\n" .. hint
    end)
end

local function layout(f, c)
    f:SetSize((Float.Snap(f, c.width)), (Float.Snap(f, HEIGHT)))
    NS.UI.SizeEdges(f.edges, f)
    Float.SizePicture(f, f.picture, PICTURE)
end

local function colors(f)
    Float.PaintPanel(f)
    f.picture:SetVertexColor(Float.PictureColor())
end

-- Whether the latest ad is still on show, and a look again when it will not be.
local function holds(hold)
    if seq ~= Fresh.Seq() then seq, at = Fresh.Seq(), GetTime() end
    if hold == 0 then return true end
    local left = at + hold - GetTime()
    if left <= 0 then return false end
    if not timer then
        timer = NS.addon:ScheduleTimer(function()
            timer = nil
            if Float.IsShown("ticker") then Float.Paint() end
        end, left)
    end
    return true
end

local function paintAd(f, row, c)
    local name, text = Fresh.Words(row)
    f.square:SetColorTexture(NS.UI.TagColor(Fresh.TagOf(row) or row))
    f.name:SetText(c.name and name or "")
    f.name:SetWidth(c.name and math.min(NAME_W, math.ceil(f.name:GetUnboundedStringWidth() or 0) + 1) or 1)
    f.text:SetText(text)
    f.text:ClearAllPoints()
    f.text:SetPoint("LEFT", c.name and f.name or f.square, "RIGHT", GAP, 0)
    f.text:SetPoint("RIGHT", f.count, "LEFT", -GAP, 0)
end

local function paint(f, tag)
    local c = Float.Config("ticker")
    local row = Fresh.Latest(1)[1]
    if row and not holds(c.hold) then row = nil end
    f.row = row and row.id or nil
    for _, part in ipairs({ f.square, f.name, f.text }) do part:SetShown(row ~= nil) end
    f.rest:SetShown(row == nil)
    if row then paintAd(f, row, c) end
    local n = Fresh.Count()
    f.count:SetText(n > 0 and L["%d new"]:format(n) or "")
    if tag then Float.Wave(f.flash, tag) end
end

-- At the right end, and the words end before them.
local function placeDots(f, shown)
    local x = -PAD
    for i = #shown, 1, -1 do
        shown[i]:ClearAllPoints()
        shown[i]:SetPoint("RIGHT", f, "RIGHT", x, 0)
        x = x - shown[i].size - 2
    end
    f.count:ClearAllPoints()
    f.count:SetPoint("RIGHT", f, "RIGHT", x, 0)
end

-- The board on the ad, or closed when it is on the screen. With no ad, or one that went, the board as it is.
local function click(f)
    if NS.Board.OnScreen() or not (f.row and NS.Board.Reveal(f.row)) then Float.ToggleBoard() end
end

Float.Register("ticker", { build = build, layout = layout, colors = colors, paint = paint, placeDots = placeDots, click = click,
    stop = function()
        if timer then NS.addon:CancelTimer(timer) end
        timer = nil
    end })
