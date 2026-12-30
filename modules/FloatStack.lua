local _, NS = ...
-- modules/FloatStack.lua — the floating tag stack (modules/Float.lua): how many ads are new, and under it a line for each tag with
-- something new. A click on a line opens the board on that tag, and the other tags' ads stay new.
--
-- LOAD ORDER. After modules/Float.lua, at FILE SCOPE.
local Float, Fresh = NS.Float, NS.Fresh
local L = NS.L

local WIDTH, HEAD, PICTURE = 140, 26, 18
local PAD, GAP, LINE_H, BAR = 5, 6, 20, 4
local FLASH_S = 1

local function buildLine(f, i)
    local line = CreateFrame("Button", nil, f)
    line:SetHeight(LINE_H)
    line:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -HEAD - (i - 1) * (LINE_H + 1))
    line:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -HEAD - (i - 1) * (LINE_H + 1))
    line.flash = line:CreateTexture(nil, "BORDER")
    line.flash:SetAllPoints(line)
    line.flash:SetTexture("Interface\\Buttons\\WHITE8X8")
    Float.MakeWave(line.flash, FLASH_S)
    line.bar = line:CreateTexture(nil, "ARTWORK")
    line.bar:SetPoint("TOPLEFT", line, "TOPLEFT", 0, 0)
    line.bar:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", 0, 0)
    line.bar:SetWidth(BAR)
    line.count = NS.UI.Label(line, "heading", { justify = "RIGHT" })
    line.count:SetPoint("RIGHT", line, "RIGHT", -GAP, 0)
    line.name = NS.UI.Label(line, "body")
    line.name:SetPoint("LEFT", line, "LEFT", BAR + GAP, 0)
    line.name:SetPoint("RIGHT", line.count, "LEFT", -GAP, 0)
    line:SetScript("OnClick", function(self) NS.Board.OpenTag(self.tag) end)
    line:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then f:Click(button) end end)
    line:RegisterForDrag("LeftButton")
    line:SetScript("OnDragStart", function() f:GetScript("OnDragStart")(f) end)
    line:SetScript("OnDragStop", function() f:GetScript("OnDragStop")(f) end)
    NS.UI.HotRow(line, function(self) NS.UI.ListRow(self, true, false) end)
    -- the mouse on a line is on the stack, which must not fade under it
    line:HookScript("OnEnter", function() f:GetScript("OnEnter")(f) end)
    line:HookScript("OnLeave", function() f:GetScript("OnLeave")(f) end)
    f.lines[i] = line
    return line
end

local function build(f)
    f.lines = {}
    Float.MakePanel(f)
    f.picture = Float.MakePicture(f)
    f.head = NS.UI.Label(f, "heading")
end

local function layout(f)
    f:SetWidth((Float.Snap(f, WIDTH)))
    local side = Float.SizePicture(f, f.picture, PICTURE)
    f.picture:ClearAllPoints()
    f.picture:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, (Float.Snap(f, (HEAD - side) / 2)) * -1)
    f.head:ClearAllPoints()
    f.head:SetPoint("LEFT", f.picture, "RIGHT", GAP, 0)
end

local function colors(f)
    Float.PaintPanel(f)
    f.picture:SetVertexColor(Float.PictureColor())
end

local function paintLine(line, entry, tag)
    line.tag = entry.tag.id
    line.bar:SetColorTexture(NS.UI.TagColor(entry.tag))
    line.name:SetText(entry.tag.name)
    line.count:SetText(entry.n > 99 and "99+" or tostring(entry.n))
    NS.UI.ListRow(line, true, false)
    line:Show()
    if tag and tag.id == entry.tag.id then Float.Wave(line.flash, tag) end
end

local function paint(f, tag)
    local c = Float.Config("stack")
    local n, entries = Fresh.Count(), Fresh.Tags(c.order)
    local lines = math.min(#entries, c.rows)
    f.head:SetText(L["%d new"]:format(n))
    for i = 1, lines do paintLine(f.lines[i] or buildLine(f, i), entries[i], tag) end
    for i = lines + 1, #f.lines do f.lines[i]:Hide() end
    f:SetHeight((Float.Snap(f, HEAD + lines * (LINE_H + 1) + (lines > 0 and PAD or 0))))
    NS.UI.SizeEdges(f.edges, f)
end

local function placeDots(f, shown)
    local x = -PAD
    for i = #shown, 1, -1 do
        shown[i]:ClearAllPoints()
        shown[i]:SetPoint("RIGHT", f, "TOPRIGHT", x, -HEAD / 2)
        x = x - shown[i].size - 1
    end
end

Float.Register("stack", { build = build, layout = layout, colors = colors, paint = paint, placeDots = placeDots,
    click = Float.ToggleBoard })
