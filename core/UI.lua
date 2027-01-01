local _, NS = ...
-- core/UI.lua — NS.UI, the small controls the window's tabs are built from: a push button, a line of text, a list
-- row's look and a strip of tags. One builder each, so a control looks the same wherever it is drawn.
--
-- A TAG is a word in the tag's own color with an edge of one screen pixel in it. The colors are the player's data
-- (modules/Rules.lua), not the skin's.
--
-- LOAD ORDER. Conventional: the window's files call it at CALL time.

NS.UI = NS.UI or {}
local UI = NS.UI

UI.BUTTON_H, UI.CHIP_H = 22, 18
local CHIP_PAD, CHIP_GAP, SIDE_H = 6, 4, 16

--- A line of text that does not wrap, in one of the skin's text roles or tokens.
--- @param parent table
--- @param role string
--- @param opts table|nil { font (a font object's name), justify, wrap }
--- @return table
function UI.Label(parent, role, opts)
    opts = opts or {}
    local fs = parent:CreateFontString(nil, "OVERLAY", opts.font or "GameFontHighlightSmall")
    fs:SetWordWrap(opts.wrap == true)
    fs:SetJustifyH(opts.justify or "LEFT")
    NS.Skin.Text(fs, role)
    return fs
end

--- Lay a line of one pixel across `f`, `pad` from its sides and `y` under its top. Answers `y`, for what goes under it.
function UI.RuleUnder(f, line, pad, y)
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", f, "TOPLEFT", pad, -y)
    line:SetPoint("TOPRIGHT", f, "TOPRIGHT", -pad, -y)
    line:SetHeight(NS.PixelSize(f, 1))
    return y
end

--- A push button, its words in `b.text`.
--- @param parent table
--- @param width number
--- @param words string
--- @param onClick function onClick(b, mouseButton)
--- @param opts table|nil { primary, tip (NS.Tip.Attach's text) }
--- @return table
function UI.Button(parent, width, words, onClick, opts)
    opts = opts or {}
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(width, UI.BUTTON_H)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetWordWrap(false)
    b.text:SetJustifyH("CENTER")
    b.text:SetPoint("LEFT", b, "LEFT", 4, 0)
    b.text:SetPoint("RIGHT", b, "RIGHT", -4, 0)
    b.text:SetText(words)
    b:SetScript("OnClick", onClick)
    b.primary = opts.primary == true
    NS.Skin.Button(b, b.primary and { primary = true } or nil)
    if opts.tip then NS.Tip.Attach(b, opts.tip, "chrome") end
    return b
end

-- The look of a filter that is on: the plain button with its edge and words in the accent.
local ON_LOOK = { tokens = { border = "text.accent", text = "text.accent" } }

--- Show on a button whether what it sets is on. `rest` is NS.Skin.Button's look for when it is not, else the plain one.
function UI.SetOn(b, on, rest)
    on = on == true
    local look = on and ON_LOOK or rest
    if b.on == on and b.look == look then return end
    b.on, b.look = on, look
    NS.Skin.Button(b, look)
end

--- Let a button be pressed, or gray it out.
function UI.Able(b, on)
    on = on == true
    b:SetEnabled(on)
    b:SetAlpha(on and 1 or NS.Board.OLD_ALPHA)
end

StaticPopupDialogs.CHATSORTER_ASK = {
    text = "%s", button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
    OnAccept = function(_, fn) fn() end,
}

--- Ask yes or no, and call `fn` on yes.
function UI.Ask(text, fn) StaticPopup_Show("CHATSORTER_ASK", text, nil, fn) end

--- The most letters of a tag's name.
UI.NAME_LETTERS = 30

-- Hand over what was typed. True while there is nothing in it, which keeps the question open.
local function takeName(dialog, fn)
    local box = NS.Compat.PopupEditBox(dialog)
    local name = (box and box:GetText() or ""):gsub("|", " "):match("^%s*(.-)%s*$")
    if name == "" then return true end
    fn(name)
end

StaticPopupDialogs.CHATSORTER_NAME = {
    text = "%s", button1 = ACCEPT, button2 = CANCEL, hasEditBox = true, maxLetters = UI.NAME_LETTERS,
    timeout = 0, whileDead = true, hideOnEscape = true,
    OnShow = function(self)
        local box = NS.Compat.PopupEditBox(self)
        if not box then return end
        box:SetText("")
        box:SetFocus()
    end,
    OnAccept = takeName,
    EditBoxOnEnterPressed = function(box, fn)
        local dialog = box:GetParent()
        if not takeName(dialog, fn) then dialog:Hide() end
    end,
    EditBoxOnEscapePressed = function(box) box:GetParent():Hide() end,
}

--- Ask for a name, and call `fn(name)` with it.
function UI.AskName(text, fn) StaticPopup_Show("CHATSORTER_NAME", text, nil, fn) end

-- ── edges of one screen pixel ───────────────────────────────────────────────────────────────

-- Four textures along the inside of `frame`: left, right, top, bottom.
local function makeEdges(frame, layer)
    local function edge(a, b)
        local t = frame:CreateTexture(nil, layer)
        t:SetPoint(a, frame, a, 0, 0)
        t:SetPoint(b, frame, b, 0, 0)
        t:SetSnapToPixelGrid(true)
        return t
    end
    return { edge("TOPLEFT", "BOTTOMLEFT"), edge("TOPRIGHT", "BOTTOMRIGHT"),
        edge("TOPLEFT", "TOPRIGHT"), edge("BOTTOMLEFT", "BOTTOMRIGHT") }
end
UI.MakeEdges = makeEdges

-- Sized at every paint, so they follow a new scale.
local function sizeEdges(edges, frame)
    local px = NS.PixelSize(frame, 1)
    if edges.px == px then return end
    edges.px = px
    edges[1]:SetWidth(px)
    edges[2]:SetWidth(px)
    edges[3]:SetHeight(px)
    edges[4]:SetHeight(px)
end
UI.SizeEdges = sizeEdges

-- ── a list row ──────────────────────────────────────────────────────────────────────────────

local function buildMark(row)
    row.pickGround = row:CreateTexture(nil, "BACKGROUND", nil, 7)
    row.pickGround:SetAllPoints(row)
    row.pickEdges = makeEdges(row, "OVERLAY")
    NS.SkinPaint(row, function()
        local r, g, b, a = NS.SkinColor("cs.rowSel")
        if r then row.pickGround:SetColorTexture(r, g, b, a or 1) end
        r, g, b = NS.SkinColor("text.accent")
        for _, t in ipairs(row.pickEdges) do if r then t:SetColorTexture(r, g, b, 1) end end
    end)
end

--- Paint a list row: every other one striped, the one under the mouse lit, and the picked one on a black ground with an
--- accent edge, on which every tag's color still reads.
--- @param row table
--- @param stripe boolean
--- @param selected boolean
function UI.ListRow(row, stripe, selected)
    local state = row.look
    local hover = row.hot == true and not selected
    stripe = stripe and not selected
    -- a skin switch paints the row by itself, so the same look is not painted twice
    if not state or state.stripe ~= stripe or state.hover ~= hover then
        state = state or {}
        row.look, state.stripe, state.hover = state, stripe, hover
        NS.Skin.ListRow(row, state)
    end
    if selected and not row.pickGround then buildMark(row) end
    if not row.pickGround then return end
    if selected then sizeEdges(row.pickEdges, row) end
    row.pickGround:SetShown(selected)
    for _, t in ipairs(row.pickEdges) do t:SetShown(selected) end
end

--- Light a list row while the mouse is on it. `paint(row)` paints it again.
function UI.HotRow(row, paint)
    row:HookScript("OnEnter", function(self) self.hot = true paint(self) end)
    row:HookScript("OnLeave", function(self) self.hot = false paint(self) end)
    row:HookScript("OnHide", function(self) self.hot = false end)
end

-- ── a line of the narrow list at the left ───────────────────────────────────────────────────

--- Paint such a line: the one that is open lit with a bar in the accent at its left, the one under the mouse lit.
function UI.RailRow(row, on)
    if not row.mark then
        row.mark = row:CreateTexture(nil, "OVERLAY")
        row.mark:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
        row.mark:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
        row.mark:SetWidth(2)
        NS.Skin.Divider(row.mark, { token = "text.accent" })
    end
    local look, hover = row.look, row.hot == true and not on
    if look and look.selected == on and look.hover == hover then return end
    look = look or {}
    row.look, look.selected, look.hover = look, on, hover
    NS.Skin.ListRow(row, look)
    row.mark:SetShown(on)
end

--- A switch as a small square in a color: filled when it is on, an empty one when it is off.
--- @return table the button, `w` wide and as high as `parent`, with Set(on, r, g, b)
function UI.Square(parent, w, onClick, tip)
    local b = CreateFrame("Button", nil, parent)
    b:SetWidth(w)
    local at = CreateFrame("Frame", nil, b)
    at:SetSize(9, 9)
    at:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.fill = at:CreateTexture(nil, "ARTWORK")
    b.fill:SetAllPoints(at)
    b.edges = makeEdges(at, "OVERLAY")
    NS.SkinPaint(b, function()
        local r, g, bl = NS.SkinColor("text.muted")
        for _, t in ipairs(b.edges) do if r then t:SetColorTexture(r, g, bl, 1) end end
    end)
    function b:Set(on, r, g, bl)
        sizeEdges(self.edges, self)
        self.isOn = on
        self.fill:SetShown(on)
        for _, t in ipairs(self.edges) do t:SetShown(not on) end
        if on then self.fill:SetColorTexture(r, g, bl, 1) end
    end
    b:SetScript("OnClick", onClick)
    NS.Tip.Attach(b, tip, "chrome")
    return b
end

-- ── a player's name, in the color of their class ────────────────────────────────────────────

--- `words` in a color. A bar in them is shown as one, so that they bring no code of their own.
--- @return string
function UI.Colored(words, r, g, b)
    words = words:gsub("|", "||")
    if not r then return words end
    local function byte(v) return math.floor(v * 255 + 0.5) end
    return ("|cff%02x%02x%02x%s|r"):format(byte(r), byte(g), byte(b), words)
end

--- The class behind a row of the board: the one that was filed with it, else what the client still knows. nil for an addon's.
--- @return string|nil
function UI.ClassOf(row)
    if not row or row.addon then return nil end
    return row.class or NS.Compat.ClassOf(row.guid)
end

--- The color of a name: the class's, or the skin's for a heading when there is none.
function UI.NameColor(class)
    local r, g, b = NS.Compat.ClassColor(class)
    if r then return r, g, b end
    return NS.SkinColor("text.heading")
end

-- How often the skin has changed. A switch puts its own color back on every label.
local looks = 0
if NS.Skin and NS.Skin.OnLooksChanged then NS.Skin.OnLooksChanged(function() looks = looks + 1 end) end

--- Write a name on a label of the role "heading", in the color of its class. A label is used for one name after another, and is only colored
--- when the one before was in another color.
function UI.SetName(label, name, class)
    label:SetText(name)
    if label.nameClass == class and (class == nil or label.nameLooks == looks) then return end
    label.nameClass, label.nameLooks = class, looks
    local r, g, b = UI.NameColor(class)
    if r then label:SetTextColor(r, g, b) end
end

--- A name to stand among other words, in the color of its class; as it is when that is not known.
--- @return string
function UI.NameWords(name, class) return UI.Colored(name, NS.Compat.ClassColor(class)) end

-- ── tags ────────────────────────────────────────────────────────────────────────────────────

local colors = {}      -- a tag's color as written -> { r, g, b }

--- A tag's color, or the skin's body text for a tag without a proper one.
--- @return number, number, number
function UI.TagColor(tag)
    local hex = tag.color
    local c = type(hex) == "string" and colors[hex]
    if type(hex) == "string" and c == nil then
        local r, g, b = hex:match("^#?(%x%x)(%x%x)(%x%x)$")
        c = r and { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 } or false
        colors[hex] = c
    end
    if c then return c[1], c[2], c[3] end
    local r, g, b = NS.SkinColor("text.body")
    return r or 1, g or 1, b or 1
end

local SIDES = {
    offer = { word = NS.L["Offer"], text = "cs.offer", ground = "cs.offerBg" },
    want  = { word = NS.L["Wanted"], text = "cs.want", ground = "cs.wantBg" },
}

--- The side of an ad as a chip: light words on a dark ground, each side in colors of its own. `cell:SetSide(side)` fills
--- it, and leaves it empty for an ad with none. The chip stands at the left of the cell, which may have any width.
--- @param parent table
--- @return table
function UI.SideChip(parent, room)
    local cell = CreateFrame("Frame", nil, parent)
    cell:SetSize(1, SIDE_H)
    local chip = CreateFrame("Frame", nil, cell)
    chip:SetHeight(SIDE_H)
    chip:SetPoint("LEFT", cell, "LEFT", 0, 0)
    chip.ground = chip:CreateTexture(nil, "BACKGROUND")
    chip.ground:SetAllPoints(chip)
    chip.text = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    chip.text:SetPoint("CENTER", chip, "CENTER", 0, 0)
    chip.text:SetWordWrap(false)
    NS.Skin.Font(chip.text)
    chip:Hide()
    cell.chip = chip
    local function paint()
        local look = SIDES[cell.of]
        if not look then return end
        local r, g, b = NS.SkinColor(look.ground)
        if r then chip.ground:SetColorTexture(r, g, b, 1) end
        r, g, b = NS.SkinColor(look.text)
        if r then chip.text:SetTextColor(r, g, b) end
        local wide = math.ceil(chip.text:GetUnboundedStringWidth()) + 2 * CHIP_PAD
        local fits = not room or wide <= room
        chip.text:SetWidth(fits and 0 or room - 4)
        chip:SetWidth(fits and wide or room)
    end
    NS.SkinPaint(cell, paint)
    function cell:SetSide(side)
        if self.of == side then return end
        self.of = side
        local look = SIDES[side]
        chip:SetShown(look ~= nil)
        chip.text:SetText(look and look.word or "")
        paint()
    end
    return cell
end

local function makeChip(strip)
    local chip = CreateFrame(strip.onPick and "Button" or "Frame", nil, strip)
    chip:SetHeight(UI.CHIP_H)
    chip.edges = makeEdges(chip, "BORDER")
    chip.text = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    chip.text:SetPoint("CENTER", chip, "CENTER", 0, 0)
    chip.text:SetWordWrap(false)
    NS.Skin.Font(chip.text)
    if strip.onPick then
        chip:SetScript("OnClick", function(self) strip.onPick(self.tag.id) end)
        NS.Tip.Attach(chip, strip.tip, "chrome")
    end
    return chip
end

-- `room` is the most it may take; a longer name ends in dots.
local function paintChip(chip, tag, room)
    local r, g, b = UI.TagColor(tag)
    chip.tag = tag
    chip.text:SetText(tag.name)
    sizeEdges(chip.edges, chip)
    for _, t in ipairs(chip.edges) do t:SetColorTexture(r, g, b, 1) end
    chip.text:SetTextColor(r, g, b)
    local wide = math.ceil(chip.text:GetUnboundedStringWidth()) + 2 * CHIP_PAD
    local fits = wide <= room
    chip.text:SetWidth(fits and 0 or math.max(1, room - 2 * CHIP_PAD))
    chip:SetWidth(fits and wide or room)
end

--- A strip that shows tags side by side: one line that leaves out what has no room, or with `opts.wrap` as many
--- lines as it takes, growing in height. `strip:SetTags` fills it; `strip.shown` lists the tags' frames on show.
--- @param parent table
--- @param opts table|nil { wrap, onPick = fn(tagId), tip }
--- @return table
function UI.Chips(parent, opts)
    opts = opts or {}
    local strip = CreateFrame("Frame", nil, parent)
    strip:SetHeight(UI.CHIP_H)
    strip.onPick, strip.tip, strip.pool, strip.shown = opts.onPick, opts.tip, {}, {}

    --- @param ids table the tags' ids, or a tag itself (NS.Draft.NewTag); an id that is no tag any more is passed over
    --- @param width number the room there is
    function strip:SetTags(ids, width)
        local n, x, line = 0, 0, 0
        for _, id in ipairs(ids) do
            local tag = type(id) == "table" and id or NS.Rules.Get("tags", id)
            if tag then
                local chip = self.pool[n + 1] or makeChip(self)
                self.pool[n + 1] = chip
                paintChip(chip, tag, width)
                local w = chip:GetWidth()
                if x > 0 and x + w > width then
                    if not opts.wrap then break end
                    x, line = 0, line + 1
                end
                chip:ClearAllPoints()
                chip:SetPoint("TOPLEFT", self, "TOPLEFT", x, -line * (UI.CHIP_H + CHIP_GAP))
                chip:Show()
                n, x = n + 1, x + w + CHIP_GAP
                self.shown[n] = chip
            end
        end
        for i = n + 1, #self.pool do self.pool[i]:Hide() end
        for i = n + 1, #self.shown do self.shown[i] = nil end
        if opts.wrap then self:SetHeight((line + 1) * (UI.CHIP_H + CHIP_GAP) - CHIP_GAP) end
        return n
    end
    return strip
end
