local _, NS = ...
-- modules/AdCard.lua — NS.AdCard, what opens beside the floating ticker (modules/FloatTicker.lua) while the mouse is on it: the
-- whole ad with who said it, how long ago and its tags, in the look of the ring's list (modules/FreshList.lua), and under a line
-- what a click does. It only shows: it takes no mouse. There is one frame.
-- docs/data-flow.md, "The floating buttons".
--
-- LOAD ORDER. After core/World.lua and core/ChatSorter.lua (NS.STAND_DOWN), at FILE SCOPE; the ticker calls it at CALL time.
local Card = {}
NS.AdCard = Card

local L = NS.L

Card.WIDTH = 320

local PAD, GAP, LINE_H, SQUARE = 8, 6, 19, 8

local frame
local anchor        -- the ticker it is open on, whose `row` is the ad; nil while it is closed

--- Its frame, or nil before it was first shown.
function Card.Frame() return frame end

function Card.IsOpen() return anchor ~= nil end

local function build()
    local f = CreateFrame("Frame", nil, UIParent)
    f:Hide()
    f:SetFrameStrata(NS.Constants.LAYERS.STRATA.HUD_POPUP)
    f:SetClampedToScreen(true)
    f:SetWidth(Card.WIDTH)
    NS.Float.MakePanel(f)
    f.square = f:CreateTexture(nil, "ARTWORK")
    f.square:SetSize(SQUARE, SQUARE)
    f.square:SetPoint("LEFT", f, "TOPLEFT", PAD, -PAD - LINE_H / 2)
    f.age = NS.UI.Label(f, "muted", { justify = "RIGHT" })
    f.age:SetPoint("RIGHT", f, "TOPRIGHT", -PAD, -PAD - LINE_H / 2)
    f.name = NS.UI.Label(f, "heading", { font = "GameFontNormal" })
    f.name:SetPoint("LEFT", f.square, "RIGHT", GAP, 0)
    f.name:SetPoint("RIGHT", f.age, "LEFT", -GAP, 0)
    f.message = NS.UI.Label(f, "body", { font = "GameFontHighlight", wrap = true })
    f.message:SetNonSpaceWrap(true)
    f.message:SetWidth(Card.WIDTH - 2 * PAD)
    f.chips = NS.UI.Chips(f, { wrap = true })
    f.chips:SetWidth(Card.WIDTH - 2 * PAD)
    f.rule = f:CreateTexture(nil, "ARTWORK")
    NS.Skin.Divider(f.rule)
    f.hint = NS.UI.Label(f, "muted")
    f.hint:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, PAD)
    f.hint:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, PAD)
    f.hint:SetText(L["Click for the board, right-click for the menu."])
    NS.SkinPaint(f, NS.Float.PaintPanel)
    return f
end

-- Who, how long ago and the tags; without an ad none of them.
local function paintAd(row)
    local name, text = L["Waiting for ads"], nil
    if row then
        name, text = NS.Fresh.Words(row)
        frame.square:SetColorTexture(NS.UI.TagColor(NS.Fresh.TagOf(row) or row))
        frame.age:SetText(NS.Board.Age(NS.Compat.ServerTime() - row.last))
    end
    frame.square:SetShown(row ~= nil)
    frame.age:SetShown(row ~= nil)
    NS.UI.SetName(frame.name, name, NS.UI.ClassOf(row))
    frame.message:SetText(text or "")
    frame.message:SetShown(row ~= nil)
    frame.chips:SetTags(row and row.tags or {}, Card.WIDTH - 2 * PAD)
    frame.chips:SetShown(row ~= nil and #frame.chips.shown > 0)
end

local function under(part, y)
    part:ClearAllPoints()
    part:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -y)
end

local function draw()
    paintAd(anchor.row and NS.Store.Get(anchor.row))
    local y = PAD + LINE_H + GAP
    if frame.message:IsShown() then
        under(frame.message, y)
        y = y + math.ceil(frame.message:GetStringHeight()) + GAP + 2
    end
    if frame.chips:IsShown() then
        under(frame.chips, y)
        y = y + frame.chips:GetHeight() + GAP + 2
    end
    y = NS.UI.RuleUnder(frame, frame.rule, PAD, y) + GAP
    frame:SetHeight(y + math.max(LINE_H - GAP, math.ceil(frame.hint:GetStringHeight())) + PAD)
    NS.UI.SizeEdges(frame.edges, frame)
    NS.Tip.Place(frame, anchor)
end

--- The mouse came on `on`: open it there. Not while the addon is off.
function Card.Enter(on)
    if NS.IsStoodDown() then return end
    frame = frame or build()
    anchor = on
    frame:Show()
    draw()
end

--- Bring it up to date, if it is open: another ad came on the ticker, or this one's went.
function Card.Repaint()
    if anchor then draw() end
end

function Card.Close()
    if not anchor then return end
    anchor = nil
    frame:Hide()
end

-- What it says is on the board that goes.
NS.World.BEFORE_TURN[#NS.World.BEFORE_TURN + 1] = Card.Close

NS.STAND_DOWN[#NS.STAND_DOWN + 1] = Card.Close
