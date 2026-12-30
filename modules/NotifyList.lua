local _, NS = ...
-- modules/NotifyList.lua — NS.NotifyList, the notification list: a small popup by the minimap button with what
-- modules/Notify.lua holds, group by group. A click on a line opens what it is about. To see the list is to have seen every
-- kind, so the dots go; the numbers stay in the list until it closes.
--
-- IT CLOSES at a press outside it, at Escape, at a click on a line, and with the addon. It listens for the press only
-- while it is open, and nothing is laid over the screen (frame-layering-§4).
--
-- LOAD ORDER. After core/ChatSorter.lua (NS.STAND_DOWN), at FILE SCOPE.
local List = {}
NS.NotifyList = List

local L = NS.L

--- Its global name, which Escape goes by.
List.NAME = "ChatSorterNotifyList"

local WIDTH, PAD, GAP = 330, 10, 8
local LINE_H, HEAD_H, FOOT_H, DISC = 19, 22, 24, 16
local FEW, MANY = 4, 12       -- how many lines a group shows, and once "more" was clicked

local frame
local lines, heads = {}, {}   -- pools
local shown = {}              -- the lines on show
local said = {}               -- kind -> how many were new since the list was opened
local wide                    -- the kind that shows more
local beside                  -- what it was opened from; the minimap button without one

--- The list's frame, or nil before it was first shown.
function List.Frame() return frame end
--- The lines on show, first to last. READ ONLY.
function List.Lines() return shown end
function List.IsShown() return frame ~= nil and NS.FadeShown(frame) end

-- ── parts ───────────────────────────────────────────────────────────────────────────────────

local function paintLine(line) NS.UI.ListRow(line, false, false) end

local function onLine(line)
    local entry, more = line.entry, line.more
    if more then
        wide = more
        return List.Repaint()
    end
    List.Hide()
    NS.Notify.Open(entry)
end

-- The whole message; the line shows what fits.
local function lineTip(line) return line.entry and NS.Notify.Words(line.entry) or nil end

local function makeLine()
    local line = CreateFrame("Button", nil, frame)
    line:SetHeight(LINE_H)
    line.mark = line:CreateTexture(nil, "ARTWORK")
    line.mark:SetSize(3, LINE_H - 6)
    line.mark:SetPoint("LEFT", line, "LEFT", 6, 0)
    line.text = NS.UI.Label(line, "body")
    line.text:SetPoint("LEFT", line, "LEFT", DISC + 6, 0)
    line.text:SetPoint("RIGHT", line, "RIGHT", -6, 0)
    line:SetScript("OnClick", onLine)
    NS.UI.HotRow(line, paintLine)
    NS.Tip.Attach(line, lineTip)
    return line
end

local function makeHead()
    local head = CreateFrame("Frame", nil, frame)
    head:SetHeight(HEAD_H)
    head.disc, head.count = NS.NotifyDots.MakeDisc(head, "ARTWORK")
    head.disc:SetPoint("LEFT", head, "LEFT", 0, 0)
    head.disc:SetSize(DISC, DISC)
    head.title = NS.UI.Label(head, "heading")
    head.title:SetPoint("LEFT", head, "LEFT", DISC + 6, 0)
    return head
end

local function put(part, y, h)
    part:ClearAllPoints()
    part:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -y)
    part:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, -y)
    part:Show()
    return y + h
end

local function putHead(kind, i, y)
    local head = heads[i] or makeHead()
    heads[i] = head
    head.title:SetText(NS.Notify.NAMES[kind])
    local n = said[kind] or 0
    head.count:SetText(n > 99 and "99+" or n > 0 and tostring(n) or "")
    NS.NotifyDots.Tint(head.disc, head.count, NS.Notify.Color(kind))
    return put(head, y, HEAD_H)
end

local function putLine(entry, words, y)
    local i = #shown + 1
    local line = lines[i] or makeLine()
    lines[i], shown[i] = line, line
    line.entry, line.more = entry, nil
    line:SetEnabled(true)       -- it may have been the line putGroup switched off
    line.text:SetText(words)
    line.mark:SetShown(entry ~= nil)
    if entry then line.mark:SetColorTexture(NS.Notify.ColorOf(entry)) end
    paintLine(line)
    return put(line, y, LINE_H)
end

local function putGroup(kind, entries, i, y)
    y = putHead(kind, i, y)
    local room = wide == kind and MANY or FEW
    -- one more than fits is shown instead of saying "1 more"
    local n = #entries <= room + 1 and #entries or room
    for k = 1, n do y = putLine(entries[k], NS.Notify.Words(entries[k]), y) end
    if n < #entries then
        y = putLine(nil, L["and %d more"]:format(#entries - n), y)
        if wide ~= kind then shown[#shown].more = kind end
        shown[#shown]:SetEnabled(wide ~= kind)
    end
    return y + GAP
end

-- ── the frame ───────────────────────────────────────────────────────────────────────────────

local function onEvent(self, event)
    if event ~= "GLOBAL_MOUSE_DOWN" or self:IsMouseOver() then return end
    List.Hide()
end

local function build()
    local f = CreateFrame("Frame", List.NAME, UIParent, "BackdropTemplate")
    f:Hide()
    f:SetFrameStrata(NS.Constants.LAYERS.STRATA.POPUP)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetWidth(WIDTH)
    NS.Skin.MenuFrame(f, { alt = true })
    f.empty = NS.UI.Label(f, "muted", { justify = "CENTER", wrap = true })
    f.empty:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -PAD)
    f.empty:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -PAD)
    f.empty:SetText(L["Nothing to tell you. What you ask for on the Tags and Rules tabs shows up here."])
    f.hint = NS.UI.Label(f, "muted")
    f.hint:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, PAD + 4)
    f.hint:SetText(L["Click a line to open it."])
    f.clear = NS.UI.Button(f, 70, L["Clear all"], function() NS.Notify.Clear() end)
    f.clear:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, PAD)
    f:SetScript("OnEvent", onEvent)
    f:SetScript("OnHide", function(self)
        self:UnregisterEvent("GLOBAL_MOUSE_DOWN")
        said, wide = {}, nil
    end)
    if type(UISpecialFrames) == "table" then tinsert(UISpecialFrames, List.NAME) end
    return f
end

-- By what it was opened from or the minimap button, on the side with more room; in the middle of the screen when that is hidden.
local function place()
    frame:ClearAllPoints()
    local button = beside or NS.NotifyDots.Button()
    local x, y
    if button and button:IsVisible() then x, y = button:GetCenter() end
    if not (x and y) then return frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
    local scale = button:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local side = x * scale > UIParent:GetWidth() / 2 and "RIGHT" or "LEFT"
    local upper = y * scale > UIParent:GetHeight() / 2
    frame:SetPoint((upper and "TOP" or "BOTTOM") .. side, button, (upper and "BOTTOM" or "TOP") .. side, 0, upper and -GAP or GAP)
end

--- Draw the list again, if it is open, with what there is now.
function List.Repaint()
    if not List.IsShown() then return end
    for i = #shown, 1, -1 do shown[i] = nil end
    local y, groups = PAD, 0
    for _, kind in ipairs(NS.Notify.KINDS) do
        said[kind] = (said[kind] or 0) + NS.Notify.Count(kind)
        local entries = NS.Notify.Entries(kind)
        if #entries > 0 then
            groups = groups + 1
            y = putGroup(kind, entries, groups, y)
        end
        NS.Notify.Seen(kind)
    end
    for i = #shown + 1, #lines do lines[i]:Hide() end
    for i = groups + 1, #heads do heads[i]:Hide() end
    local none = groups == 0
    frame.empty:SetShown(none)
    frame.hint:SetShown(not none)
    frame.clear:SetShown(not none)
    if none then
        said = {}
        frame:SetHeight(2 * PAD + math.max(28, math.ceil(frame.empty:GetStringHeight())))
    else
        frame:SetHeight(y + FOOT_H + PAD)
    end
end

-- ── opening and closing ─────────────────────────────────────────────────────────────────────

--- Open the list, beside `anchor` or by default the minimap button: a dot's click, `/cs alerts` and the minimap menu's
--- Notifications entry. Refused while the addon is off.
function List.Show(anchor)
    local refusal = NS.StoodDownRefusal()
    if refusal then NS.Print(refusal) return false end
    if List.IsShown() then return true end
    frame = frame or build()
    NS.CloseMenu()
    beside, said, wide = anchor, {}, nil
    place()
    NS.FadeShow(frame)
    NS.SafeRegisterEvent(frame, "GLOBAL_MOUSE_DOWN", nil, NS.rejectedEvents)
    List.Repaint()
    return true
end

function List.Hide()
    if not List.IsShown() then return end
    frame:UnregisterEvent("GLOBAL_MOUSE_DOWN")      -- a press during the fade is no second one
    NS.FadeHide(frame)
end

-- A skin switch paints the frame by itself; the discs and marks are drawn again.
if NS.Skin and NS.Skin.OnLooksChanged then NS.Skin.OnLooksChanged(function() List.Repaint() end) end

NS.STAND_DOWN[#NS.STAND_DOWN + 1] = List.Hide
