local _, NS = ...
-- modules/FloatStack.lua — the floating tag stack (modules/Float.lua): how many ads are new, and under it, or over it when it grows up, a line for each
-- tag with something new. A click on a line opens the board on that tag, and the other tags' ads stay new.
--
-- LOAD ORDER. After modules/Float.lua, at FILE SCOPE.
local Float, Fresh = NS.Float, NS.Fresh
local L = NS.L

local WIDTH, HEAD, PICTURE = 140, 26, 18
local PAD, GAP, LINE_H, BAR = 5, 6, 20, 4

-- Away from the head, the first line beside it.
local function placeLine(f, line, i)
    local edge, y = f.rise and "BOTTOM" or "TOP", HEAD + (i - 1) * (LINE_H + 1)
    if not f.rise then y = -y end
    line:ClearAllPoints()
    line:SetPoint(edge .. "LEFT", f, edge .. "LEFT", PAD, y)
    line:SetPoint(edge .. "RIGHT", f, edge .. "RIGHT", -PAD, y)
end

local function buildLine(f, i)
    local line = CreateFrame("Button", nil, f)
    line:SetHeight(LINE_H)
    placeLine(f, line, i)
    line.flash = line:CreateTexture(nil, "BORDER")
    line.flash:SetTexture("Interface\\Buttons\\WHITE8X8")
    NS.Motion.Bar(line.flash, line)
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

local function layout(f, c)
    f.rise = c.grow == "up" and HEAD or nil
    for i, line in ipairs(f.lines) do placeLine(f, line, i) end
    f:SetWidth((Float.Snap(f, WIDTH)))
    local side = Float.SizePicture(f, f.picture, PICTURE)
    f.picture:ClearAllPoints()
    local edge, gap = f.rise and "BOTTOMLEFT" or "TOPLEFT", (Float.Snap(f, (HEAD - side) / 2))
    f.picture:SetPoint(edge, f, edge, PAD, f.rise and gap or -gap)
    f.head:ClearAllPoints()
    f.head:SetPoint("LEFT", f.picture, "RIGHT", GAP, 0)
end

local function colors(f)
    Float.PaintPanel(f)
    f.picture:SetVertexColor(Float.PictureColor())
end

local function light(line, tag)
    local c = Float.Config("stack")
    NS.Motion.Stop(line.flash)
    if c.anim ~= "none" then NS.Motion.Play(line.flash, c, tag) end
end

local function paintLine(line, entry, tag)
    line.tag = entry.tag.id
    line.bar:SetColorTexture(NS.UI.TagColor(entry.tag))
    line.name:SetText(entry.tag.name)
    line.count:SetText(entry.n > 99 and "99+" or tostring(entry.n))
    NS.UI.ListRow(line, true, false)
    line:Show()
    if tag and tag.id == entry.tag.id then light(line, tag) end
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
        shown[i]:SetPoint("RIGHT", f, f.rise and "BOTTOMRIGHT" or "TOPRIGHT", x, (f.rise and 1 or -1) * HEAD / 2)
        x = x - shown[i].size - 1
    end
end

-- On the line that is there, when there is one.
local function animate(f, tag)
    local line = f.lines[1]
    if line and line:IsShown() then light(line, tag) end
end

Float.Register("stack", { build = build, layout = layout, colors = colors, paint = paint, animate = animate, placeDots = placeDots,
    click = Float.ToggleBoard })
