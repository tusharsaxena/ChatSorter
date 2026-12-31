local _, NS = ...
-- modules/FloatTicker.lua — the floating ticker (modules/Float.lua): the latest ad, in plain words. Only what is on
-- the board as an ad gets there (modules/Fresh.lua), so never a whisper and never an addon's line. A click opens the board on
-- that ad.
--
-- TWO LOOKS. By itself it is one line, with a funnel and a count of its own. Joined to the ring (Float.IsJoined) it starts under
-- the ring's middle and has the ad on a first line and the name and the tag on a second; the ring has the funnel and the count.
--
-- LOAD ORDER. After modules/Float.lua, at FILE SCOPE.
local Float, Fresh = NS.Float, NS.Fresh
local L = NS.L

local HEIGHT, PICTURE = 28, 18
local PAD, GAP, SQUARE = 6, 6, 8
local NAME_W, NAME_LEAST = 90, 50      -- the most a player's name takes, and what it keeps when the ad needs the room
local LINE_H, BESIDE = 42, 64          -- joined: how high it is, and how much wider the bar is than the ticker
local MID = " \194\183 "

local seq, at = 0, 0        -- the ad on show, as modules/Fresh.lua's number, and when it came
local timer

local function build(f)
    Float.MakePanel(f)
    f.flash = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    f.flash:SetTexture("Interface\\Buttons\\WHITE8X8")
    NS.Motion.Bar(f.flash, f)
    f.picture = Float.MakePicture(f)
    f.picture:SetPoint("LEFT", f, "LEFT", PAD, 0)
    f.square = f:CreateTexture(nil, "ARTWORK")
    f.square:SetSize(SQUARE, SQUARE)
    f.square:SetPoint("LEFT", f.picture, "RIGHT", GAP, 0)
    f.name = NS.UI.Label(f, "heading")
    f.mid = NS.UI.Label(f, "muted")
    f.mid:SetPoint("LEFT", f.name, "RIGHT", 0, 0)
    f.mid:SetText(MID)
    f.tag = NS.UI.Label(f, "body")
    f.count = NS.UI.Label(f, "muted", { justify = "RIGHT" })
    f.text = NS.UI.Label(f, "body")
    f.rest = NS.UI.Label(f, "muted")
    f.rest:SetPoint("LEFT", f.picture, "RIGHT", GAP, 0)
    f.rest:SetText(L["Waiting for ads"])
    f:HookScript("OnEnter", NS.AdCard.Enter)
    f:HookScript("OnLeave", NS.AdCard.Close)
    f:HookScript("OnHide", NS.AdCard.Close)
end

-- From the ring's middle on, on whole pixels, to the side where there is room. The words begin where the ring ends.
local function layoutLine(f, c)
    local ring = Float.Frame("ring")
    local px = NS.PixelSize(f, 1)
    local function whole(v) return math.floor(v / px + 0.01) * px end
    local half, high = whole(ring.side / 2), whole(LINE_H + px / 2)
    local width, toLeft = Float.Beside(whole(c.width + BESIDE + px / 2) - half)
    width = whole(width)
    f:SetSize(width, high)
    f:ClearAllPoints()
    f:SetPoint(toLeft and "TOPRIGHT" or "TOPLEFT", ring, "TOPLEFT", half, -whole((ring.side - high) / 2))
    local left, right = half + GAP, PAD
    if toLeft then left, right = right, left end
    f.left, f.room = left, math.max(1, width - left - right)
    f.text:ClearAllPoints()
    f.text:SetPoint("TOPLEFT", f, "TOPLEFT", left, -PAD)
    f.text:SetPoint("TOPRIGHT", f, "TOPRIGHT", -right, -PAD)
    f.name:ClearAllPoints()
    f.name:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", left, PAD)
end

local function layoutAlone(f, c)
    f.wide = Float.Snap(f, c.width)
    f:SetSize(f.wide, (Float.Snap(f, HEIGHT)))
    f.side = Float.SizePicture(f, f.picture, PICTURE)
    f.name:ClearAllPoints()
    f.name:SetPoint("LEFT", f.square, "RIGHT", GAP, 0)
end

local function layout(f, c)
    local joined = Float.IsJoined()
    if joined then layoutLine(f, c) else layoutAlone(f, c) end
    f.picture:SetShown(not joined)
    f.count:SetShown(not joined)
    NS.UI.SizeEdges(f.edges, f)
end

local function colors(f)
    Float.PaintPanel(f)
    f.picture:SetVertexColor(Float.PictureColor())
end

-- Whether the latest ad is still on show, and a look again when it will not be. Test mode's stays: no other comes after it.
local function holds(hold)
    if NS.World.Demo() == "test" then return true end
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

-- The ad on show as a row of the board, or nil.
local function current()
    local row = Fresh.Latest(1)[1]
    return row and holds(Float.Config("ticker").hold) and row or nil
end

-- What a text takes when it is not cut.
local function natural(label) return math.ceil(label:GetUnboundedStringWidth() or 0) + 1 end

-- By itself, a long name gives way to an ad that does not fit, down to NAME_LEAST.
local function fitName(f)
    local name = math.min(NAME_W, natural(f.name))
    local room = f.wide - (PAD + f.side + GAP + SQUARE + GAP + name + GAP) - (GAP + natural(f.count) - (f.countAt or -PAD))
    local short = natural(f.text) - room
    if short > 0 then name = math.max(math.min(name, NAME_LEAST), name - short) end
    f.name:SetWidth(name)
end

local function paintAlone(f, tag, named)
    f.square:SetColorTexture(NS.UI.TagColor(tag))
    f.text:ClearAllPoints()
    f.text:SetPoint("LEFT", named and f.name or f.square, "RIGHT", GAP, 0)
    f.text:SetPoint("RIGHT", f.count, "LEFT", -GAP, 0)
    if named then fitName(f) end
end

local function paintLine(f, tag, named)
    f.tag:SetText(tag.name or "")
    f.tag:SetTextColor(NS.UI.TagColor(tag))
    f.tag:ClearAllPoints()
    local room = f.room
    if named then
        local name = math.min(room, natural(f.name))
        f.name:SetWidth(name)
        f.tag:SetPoint("LEFT", f.mid, "RIGHT", 0, 0)
        room = room - name - natural(f.mid)
    else
        f.tag:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", f.left, PAD)
    end
    f.tag:SetWidth(math.max(1, math.min(room, natural(f.tag))))
end

local function paintWords(f, row, joined, named)
    local name, text = Fresh.Words(row)
    NS.UI.SetName(f.name, named and name or "", NS.UI.ClassOf(row))
    f.text:SetText(text)
    local tag = Fresh.TagOf(row) or row
    if joined then paintLine(f, tag, named) else paintAlone(f, tag, named) end
end

local function animate(f, tag)
    local c = Float.Config("ticker")
    NS.Motion.Stop(f.flash)
    if c.anim ~= "none" then NS.Motion.Play(f.flash, c, tag) end
end

local function paint(f, tag)
    local joined, named = Float.IsJoined(), Float.Config("ticker").name
    local row = current()
    if joined and not row then return end      -- it is held by the player, and folds when let go
    local n = Fresh.Count()
    f.count:SetText(n > 0 and L["%d new"]:format(n) or "")
    f.row = row and row.id or nil
    f.square:SetShown(row ~= nil and not joined)
    f.name:SetShown(row ~= nil and named)
    f.mid:SetShown(joined and named)
    f.tag:SetShown(joined)
    f.text:SetShown(row ~= nil)
    f.rest:SetShown(row == nil)
    if row then paintWords(f, row, joined, named) end
    if tag then animate(f, tag) end
    NS.AdCard.Repaint()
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
    f.countAt = x
    if f.row and not Float.IsJoined() and Float.Config("ticker").name then fitName(f) end
end

-- The board on the ad. By itself it also closes the board when that is on the screen, which in the bar the ring does. With no ad,
-- or one that went, the board as it is.
local function click(f)
    if Float.IsJoined() then
        if not (f.row and NS.Board.Reveal(f.row)) then NS.Tabs.Open("board") end
    elseif NS.Board.OnScreen() or not (f.row and NS.Board.Reveal(f.row)) then Float.ToggleBoard() end
end

Float.Register("ticker", { build = build, layout = layout, colors = colors, paint = paint, animate = animate, placeDots = placeDots, click = click,
    hasAd = function() return current() ~= nil end,
    stop = function()
        if timer then NS.addon:CancelTimer(timer) end
        timer = nil
    end })
