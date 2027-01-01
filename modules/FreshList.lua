local _, NS = ...
-- modules/FreshList.lua — NS.FreshList, the list that opens while the mouse is on the floating ring (modules/FloatRing.lua) or on
-- the broker (modules/Broker.lua): a title with how many ads are new, a chip with its number for each tag with new ads, the busiest
-- first, and under them the latest ads, two lines each: who said it, its tag and how long ago, and the message under that.
-- A click on a chip opens the board on that tag, one on an ad at that ad. There is one frame, for whatever it is opened on.
-- docs/data-flow.md, "The floating buttons".
--
-- IT STAYS while the mouse crosses the gap to it: it closes GRACE_S after the mouse left both. It also closes at a click, when what
-- it is open on is dragged or hidden, when test mode or a simulation comes or goes, and with the addon.
--
-- IT HOLDS STILL under the mouse, as the board does: its lines and chips keep their places, and what came waits (hold).
--
-- LOAD ORDER. After modules/Fresh.lua, core/World.lua and core/ChatSorter.lua (NS.STAND_DOWN), at FILE SCOPE; the floating buttons call it at CALL time.
local List = {}
NS.FreshList = List

local L, Compat = NS.L, NS.Compat

List.GRACE_S = 0.3
List.WIDTH = 380

local PAD, GAP, HINT_H = 10, 6, 14
local HEAD_H = 28           -- the title's band
local LINE_H, BAR = 36, 3   -- an ad, and the edge in its tag's color
local AGE_W = 34

local frame
local anchor, opts          -- what it is open on, and how; nil while it is closed
local timer

--- The list's frame, or nil before it was first shown.
function List.Frame() return frame end

--- Whether it is open on this frame.
function List.IsOpen(on) return on ~= nil and anchor == on end

-- ── staying and going ───────────────────────────────────────────────────────────────────────

local function stay()
    if timer then NS.addon:CancelTimer(timer) end
    timer = nil
end

-- A part that goes from under the mouse may tell of its leaving and the list of no coming, so the list is looked at again.
local function goSoon()
    stay()
    timer = NS.addon:ScheduleTimer(function()
        timer = nil
        if frame:IsMouseOver() == true then goSoon() else List.Close() end
    end, List.GRACE_S)
end

-- The client takes the mouse from the list when it comes on a part of it, so each part tells.
local function holdOn(part)
    part:HookScript("OnEnter", stay)
    part:HookScript("OnLeave", function() if anchor then goSoon() end end)
end

-- ── its parts ───────────────────────────────────────────────────────────────────────────────

local function onChip(id)
    List.Close()
    NS.Board.OpenTag(id)
end

-- The board at the ad, or as it is for one that went.
local function onLine(line)
    List.Close()
    if not NS.Board.Reveal(line.id) then NS.Tabs.Open("board") end
end

local function paintLine(line) NS.UI.ListRow(line, line.odd, false) end

local function makeLine(i)
    local line = CreateFrame("Button", nil, frame)
    line:SetHeight(LINE_H)
    line.odd = i % 2 == 0
    line.bar = line:CreateTexture(nil, "ARTWORK")
    line.bar:SetPoint("TOPLEFT", line, "TOPLEFT", 0, 0)
    line.bar:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", 0, 0)
    line.bar:SetWidth(BAR)
    line.name = NS.UI.Label(line, "heading")
    line.name:SetPoint("TOPLEFT", line, "TOPLEFT", PAD, -4)
    line.age = NS.UI.Label(line, "muted", { justify = "RIGHT" })
    line.age:SetPoint("TOPRIGHT", line, "TOPRIGHT", -PAD, -4)
    line.age:SetWidth(AGE_W)
    line.tag = NS.UI.Label(line, "body")
    line.tag:SetPoint("LEFT", line.name, "RIGHT", GAP, 0)
    line.text = NS.UI.Label(line, "body")
    line.text:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", PAD, 5)
    line.text:SetPoint("BOTTOMRIGHT", line, "BOTTOMRIGHT", -PAD, 5)
    line:SetScript("OnClick", onLine)
    NS.UI.HotRow(line, paintLine)
    holdOn(line)
    frame.lines[i] = line
    return line
end

-- The title, the tags and the hint stand on bands in the colors a window of the skin has for its title, a section's header and its foot.
-- A skin may have none for one of them: then a line parts it from the ads.
local function paintBand(band, line, token)
    local r, g, b, a = NS.SkinColor(token)
    band:SetAlpha(r and 1 or 0)
    line:SetAlpha(r and 0 or 1)
    if r then band:SetColorTexture(r, g, b, a or 1) end
end

local function paintGround(f)
    NS.Float.PaintPanel(f)
    paintBand(f.head, f.under, "title.bg")
    paintBand(f.sub, f.rule, "list.header.bg")
    paintBand(f.base, f.foot, "foot.bg")
end

local function makeBand(f, side, y)
    local band = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    band:SetPoint(side .. "LEFT", f, side .. "LEFT", 1, y)
    band:SetPoint(side .. "RIGHT", f, side .. "RIGHT", -1, y)
    return band
end

local function buildHead(f)
    f.head = makeBand(f, "TOP", -1)
    f.head:SetHeight(HEAD_H - 1)
    f.sub = makeBand(f, "TOP", -HEAD_H)
    f.base = makeBand(f, "BOTTOM", 1)
    f.base:SetHeight(HINT_H + 2 * GAP - 1)
    f.title = NS.UI.Label(f, "title.text", { font = "GameFontHighlight", justify = "CENTER" })
    f.title:SetPoint("CENTER", f.head, "CENTER", 0, 0)
    f.new = NS.UI.Label(f, "muted", { justify = "RIGHT" })
    f.new:SetPoint("RIGHT", f.head, "RIGHT", 1 - PAD, 0)
    f.under = f:CreateTexture(nil, "ARTWORK")
    NS.Skin.Divider(f.under)
end

local function build()
    local f = CreateFrame("Frame", nil, UIParent)
    f:Hide()
    f:SetFrameStrata(NS.Constants.LAYERS.STRATA.HUD_POPUP)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f.lines = {}
    NS.Float.MakePanel(f)
    f.chips = NS.UI.Chips(f, { wrap = true, onPick = onChip })
    f.chips:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -HEAD_H - GAP)
    f.chips:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -HEAD_H - GAP)
    buildHead(f)
    f.rule = f:CreateTexture(nil, "ARTWORK")
    NS.Skin.Divider(f.rule)
    f.foot = f:CreateTexture(nil, "ARTWORK")      -- between what is listed and what a click does
    NS.Skin.Divider(f.foot)
    f.hint = NS.UI.Label(f, "muted")
    f.hint:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, GAP)
    holdOn(f)
    NS.SkinPaint(f, paintGround)
    return f
end

-- ── drawing ─────────────────────────────────────────────────────────────────────────────────

-- The tags with new ads, the busiest first or as `opts.order` says, when it is to show them.
local function newTags() return opts.tags and NS.Fresh.Tags(opts.order or "busy") or {} end

local function listWidth() return opts.width or List.WIDTH end

local function chipWords(new) return new.tag.name .. " " .. (new.n > 99 and "99+" or new.n) end

-- Whether there are tags on it, and ads.
local function hintOf(tags, ads)
    if tags and ads then return L["Click a tag or an ad to open the board on it."] end
    if tags then return L["Click a tag to open the board on it."] end
    if ads then return L["Click an ad to open the board on it."] end
    return opts.ads > 0 and L["Waiting for ads"] or L["Nothing new"]
end

local function paintHint(tags, ads) frame.hint:SetText(hintOf(tags, ads)) end

local function paintHead()
    local n = NS.Fresh.Count()
    frame.title:SetText(opts.ads > 0 and L["Latest ads"] or L["New ads"])
    frame.new:SetText(n > 0 and L["%d new"]:format(n) or "")
end

-- Each of these puts its part `y` under the top and answers where the next one goes.

local function paintChips(y)
    local tags = {}
    for i, new in ipairs(newTags()) do tags[i] = { id = new.tag.id, color = new.tag.color, name = chipWords(new) } end
    local chips = frame.chips
    chips:SetTags(tags, listWidth() - 2 * PAD)
    chips:SetShown(#tags > 0)
    for _, chip in ipairs(chips.shown) do
        if not chip.held then
            chip.held = true
            holdOn(chip)
        end
    end
    return #tags > 0 and y + chips:GetHeight() + GAP or y
end

local function paintRule(rule, y, shown)
    rule:SetShown(shown)
    return shown and NS.UI.RuleUnder(frame, rule, 1, y) + 1 or y
end

local function sayAd(line, row)
    local name, text = NS.Fresh.Words(row)
    line.id = row.id
    local tag = NS.Fresh.TagOf(row) or row
    local r, g, b = NS.UI.TagColor(tag)
    line.bar:SetColorTexture(r, g, b)
    line.tag:SetText(tag.name or "")
    line.tag:SetTextColor(r, g, b)
    NS.UI.SetName(line.name, name, NS.UI.ClassOf(row))
    -- the two share what the age leaves, and a long name gives way only when both do not fit
    local room = listWidth() - 2 - 2 * PAD - AGE_W - 2 * GAP
    local tagW = math.min(math.ceil(line.tag:GetUnboundedStringWidth()) + 1, math.floor(room / 2))
    line.tag:SetWidth(tagW)
    line.name:SetWidth(math.min(room - tagW, math.ceil(line.name:GetUnboundedStringWidth()) + 1))
    line.text:SetText(text)
    line.age:SetText(NS.Board.Age(Compat.ServerTime() - row.last))
end

local function paintAd(line, row, y)
    sayAd(line, row)
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -y)
    line:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -y)
    paintLine(line)
    line:Show()
    return y + LINE_H
end

-- A number that is not hidden by the client, or nil.
local function known(v)
    if Compat.IsSecret(v) or type(v) ~= "number" then return nil end
    return v
end

-- What turns the anchor's units into the screen's.
local function anchorScale()
    local own, all = known(anchor:GetEffectiveScale()), known(UIParent:GetEffectiveScale())
    return own and all and own / all or 1
end

-- Whether the list goes over the anchor.
local function goesOver(scale, center)
    local bottom, top, height = known(anchor:GetBottom()), known(anchor:GetTop()), known(UIParent:GetHeight())
    if not (bottom and top and height) then return false end
    local below, above = bottom * scale, height - top * scale
    return above > below and (center or below < frame:GetHeight() + GAP)
end

-- The side of the anchor that the list lines up with, for the middle of the screen: "LEFT", "RIGHT", or "" when it is not known.
local function sideOf(scale)
    local left, right, width = known(anchor:GetLeft()), known(anchor:GetRight()), known(UIParent:GetWidth())
    if not (left and right and width) then return "" end
    return (left + right) * scale > width and "RIGHT" or "LEFT"
end

-- Under what it is open on, or over it where that has more room; with "center" on the side toward the middle of the screen, up or
-- down and left or right.
local function place()
    local center, scale = opts.place == "center", anchorScale()
    local over, side = goesOver(scale, center), center and sideOf(scale) or ""
    frame:ClearAllPoints()
    frame:SetPoint((over and "BOTTOM" or "TOP") .. side, anchor, (over and "TOP" or "BOTTOM") .. side, 0, over and GAP or -GAP)
end

local function draw()
    local rows = NS.Fresh.Latest(opts.ads)
    frame:SetWidth(listWidth())
    paintHead()
    NS.UI.RuleUnder(frame, frame.under, 1, HEAD_H)
    local top = HEAD_H + GAP
    local y = paintChips(top)
    local tags = y > top
    frame.sub:SetShown(tags)
    frame.sub:SetHeight(math.max(1, y - HEAD_H))
    if not tags then y = HEAD_H + 1 end
    y = paintRule(frame.rule, y, tags and #rows > 0)
    for i, row in ipairs(rows) do y = paintAd(frame.lines[i] or makeLine(i), row, y) end
    for i = #rows + 1, #frame.lines do frame.lines[i]:Hide() end
    paintHint(tags, #rows > 0)
    y = paintRule(frame.foot, y, tags or #rows > 0)
    frame:SetHeight(y + HINT_H + 2 * GAP)
    NS.UI.SizeEdges(frame.edges, frame)
    place()
end

-- The mouse is on the list, and a click must not land on something that just came in under it. So each chip and each ad stays
-- where it is, with its number and its age as they are now. One that is gone leaves its place empty.
local function hold()
    local tags, ads, now = false, false, {}
    for _, new in ipairs(newTags()) do now[new.tag.id] = new end
    for _, chip in ipairs(frame.chips.shown) do
        local new = now[chip.tag.id]
        chip:SetShown(new ~= nil)
        if new then
            chip.text:SetText(chipWords(new))
            tags = true
        end
    end
    for _, line in ipairs(frame.lines) do
        local row = line:IsShown() and NS.Store.Get(line.id)
        if row and NS.Fresh.TagOf(row) then
            sayAd(line, row)
            ads = true
        else
            line:Hide()
        end
    end
    paintHint(tags, ads)
    paintHead()
end

--- Bring it up to date, if it is open. Fresh.Draw calls it with every draw.
function List.Repaint()
    if not anchor then return end
    if frame:IsMouseOver() == true then hold() else draw() end
end

-- ── opening and closing ─────────────────────────────────────────────────────────────────────

local watched = setmetatable({}, { __mode = "k" })      -- what it was opened on, whose hiding closes it

local function watch(on)
    if watched[on] then return end
    watched[on] = true
    on:HookScript("OnHide", function(self) if anchor == self then List.Close() end end)
end

--- The mouse came on `on`: open the list there. `with`: { tags (whether it has the chips), ads (how many, 0 for none),
--- place ("under", in the middle, or "center", toward the middle of the screen), width (else List.WIDTH), order (of the tags,
--- NS.Fresh.Tags', else the busiest first) }. Not while the addon is off.
function List.Enter(on, with)
    if NS.IsStoodDown() then return end
    if anchor and anchor ~= on then List.Close() end
    stay()
    frame = frame or build()
    watch(on)
    anchor, opts = on, with
    frame:Show()
    draw()
end

--- The mouse left `on`: the list goes GRACE_S later, unless the mouse is on it by then.
function List.Leave(on)
    if List.IsOpen(on) then goSoon() end
end

function List.Close()
    stay()
    if not anchor then return end
    anchor, opts = nil, nil
    frame:Hide()
    NS.Float.ApplyOpacity()      -- what it was open on may fade again
end

-- What it lists is on the board that goes.
NS.World.BEFORE_TURN[#NS.World.BEFORE_TURN + 1] = List.Close

NS.STAND_DOWN[#NS.STAND_DOWN + 1] = List.Close
