local _, NS = ...
-- core/UIEdit.lua — the rest of NS.UI: what the Rules tab types in. One line of text, a box of many lines, a strip of
-- words with a place to add one, a row of buttons of which one is on, and a pane that scrolls.
--
-- WHAT A BOX HOLDS is kept in `value`, so a paint reads and compares it without asking the client. The client writes a
-- typed "|" twice, because one alone begins a code of its own: `value` has it once, and Fill writes it twice again.
-- A box that takes a chat message is `raw`: its codes are the message's links and are left alone.
--
-- TWO KINDS OF LINE. UI.Edit is for what acts as it is typed, belongs to a draft or has a button of its own. A name that is
-- stored by itself takes UI.SaveBox: Enter or its Save button stores it, and nothing else does.
--
-- LOAD ORDER. After core/UI.lua, which it adds to at FILE SCOPE, and before modules/Window.lua: both listen for a change of
-- skin, and the words have to know of it when the window paints them.

local UI = NS.UI
local L = NS.L

local WORD_H, WORD_PAD, WORD_GAP, CLOSE_W = 20, 6, 4, 14
local ADD_W = 110

-- ── text ────────────────────────────────────────────────────────────────────────────────────

local function read(box)
    local text = box:GetText()
    if type(text) ~= "string" then return "" end
    return box.raw and text or (text:gsub("||", "|"):gsub("[\r\n]+", " "))
end

local function take(box, text)
    box.value = text
    if box.hint then box.hint:SetShown(text == "") end
end

-- What every box does: `value`, the hint, Fill, and `onType(text)` for what the player changes.
local function setUp(box, opts)
    box.raw, box.value = opts.raw == true, ""
    box:SetAutoFocus(false)
    box:SetFontObject("GameFontHighlightSmall")
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnTextChanged", function(self, typed)
        if not typed then return end
        take(self, read(self))
        if opts.onType then opts.onType(self.value) end
    end)
    --- Put text in the box, which is not a change by the player.
    function box:Fill(text)
        text = text or ""
        if text == self.value then return end
        take(self, text)
        self:SetText(self.raw and text or (text:gsub("|", "||")))
        self:SetCursorPosition(0)
    end
end

local function makeHint(box, words, ...)
    box.hint = box:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    box.hint:SetPoint(...)
    box.hint:SetText(words)
end

--- One line of text.
--- @param parent table
--- @param opts table { hint, raw, onType = fn(text), onEnter = fn(text) (else Enter lets go of the keys), tip }
--- @return table the box, with `value` and Fill(text)
function UI.Edit(parent, opts)
    local box = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
    box:SetHeight(UI.BUTTON_H)
    setUp(box, opts)
    makeHint(box, opts.hint or "", "LEFT", box, "LEFT", 6, 0)
    box:SetScript("OnEnterPressed", function(self)
        if opts.onEnter then opts.onEnter(self.value) else self:ClearFocus() end
    end)
    NS.Skin.EditBox(box, { placeholder = box.hint, padInput = true })
    if opts.tip then NS.Tip.Attach(box, opts.tip, "chrome") end
    return box
end

--- One line of text that is stored on Enter or its Save button, and shows whether it is.
--- @param parent table
--- @param opts table { hint, maxLetters, drafts = the table that keeps unsaved text by key, onSave = fn(text) (false refuses),
---     onEscape }
--- @return table|nil the box, with Bind(key, stored) for every paint; nil without the library
function UI.SaveBox(parent, opts)
    local box = NS.MakeSaveBox(parent, nil, {
        hint = opts.hint, maxLetters = opts.maxLetters, drafts = opts.drafts, onEscape = opts.onEscape,
        word = L["Save"], savedWord = L["Saved"],
        onSave = function(text) return opts.onSave((text:gsub("||", "|"))) end,
    })
    if not box then return nil end
    box:SetHeight(UI.BUTTON_H)
    NS.Tip.Attach(box.save, L["Enter does the same. Escape puts the saved text back."], "chrome")
    function box:Bind(key, stored) NS.BindSaveBox(self, key, (stored:gsub("|", "||"))) end
    return box
end

-- Keep the line the player writes in view.
local function followCursor(scroll, y, h)
    local top, room = scroll:GetVerticalScroll(), scroll:GetHeight()
    if -y < top then
        scroll:SetVerticalScroll(-y)
    elseif -y + h > top + room then
        scroll:SetVerticalScroll(-y + h - room)
    end
end

--- A pane whose content may be higher than itself.
--- @return table, table the scroll frame (its bar is `scroll.bar`), and the frame to build in, as wide as the pane
function UI.ScrollPane(parent, content)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scroll.scrollBarHideable = true
    content = content or CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    scroll.bar = rawget(scroll, "ScrollBar")
    if scroll.bar then NS.Skin.ScrollBar(scroll.bar) end
    scroll:SetScript("OnSizeChanged", function(_, w) content:SetWidth(math.max(1, w or 1)) end)
    return scroll, content
end

--- A box of many lines.
--- @param parent table
--- @param opts table { hint, raw, onType }
--- @return table the frame to place; the box in it is `area.box`
function UI.Area(parent, opts)
    local area = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    NS.Skin.Inset(area)
    local box = CreateFrame("EditBox", nil, area)
    box:SetMultiLine(true)
    setUp(box, opts)
    -- a rule is one line, however long: Enter lets go of the keys instead of beginning another
    if not opts.raw then box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end) end
    makeHint(box, opts.hint or "", "TOPLEFT", box, "TOPLEFT", 0, 0)
    NS.Skin.EditBox(box, { placeholder = box.hint, noBorder = true })
    local scroll = UI.ScrollPane(area, box)
    scroll:SetPoint("TOPLEFT", area, "TOPLEFT", 6, -5)
    scroll:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", -24, 5)
    box:SetScript("OnCursorChanged", function(_, _, y, _, h) followCursor(scroll, y, h) end)
    -- the box is only as high as its text, so a click under it lands on the frame
    area:EnableMouse(true)
    area:SetScript("OnMouseDown", function() box:SetFocus() end)
    area.box, area.scroll = box, scroll
    return area
end

-- ── one of several ──────────────────────────────────────────────────────────────────────────

--- Buttons side by side of which one is on.
--- @param parent table
--- @param defs table { { key, words, tip } }
--- @param width number of each
--- @param onPick function onPick(key)
--- @return table the frame, with Set(key) and its buttons by key in `buttons`
function UI.Choice(parent, defs, width, onPick)
    local strip = CreateFrame("Frame", nil, parent)
    strip:SetSize(#defs * width, UI.BUTTON_H)
    strip.buttons = {}
    for i, def in ipairs(defs) do
        local b = UI.Button(strip, width, def[2], function() onPick(def[1]) end, { tip = def[3] })
        b:SetPoint("LEFT", strip, "LEFT", (i - 1) * width, 0)
        strip.buttons[def[1]] = b
    end
    function strip:Set(key)
        for k, b in pairs(self.buttons) do UI.SetOn(b, k == key) end
    end
    return strip
end

-- ── words ───────────────────────────────────────────────────────────────────────────────────

--- What {price} finds, for its tooltip.
UI.PRICE_TIP = L["Any price: 5g, 50 silver, 2.5k."]

-- What a ready-made list holds, for its tooltip.
local function wordTip(chip)
    local name = NS.RuleText.ListName(chip.term)
    if not name then return nil end
    if NS.Rules.MeansPrice(name) then return UI.PRICE_TIP end
    local list = NS.Rules.Get("lists", name)
    return list and table.concat(list.words, ", ") or L["There is no list called %s."]:format(name)
end

--- A small mark that takes something out.
function UI.CloseMark(parent, w, h, onClick, tip)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    local mark = b:CreateTexture(nil, "OVERLAY")
    mark:SetSize(8, 8)
    mark:SetPoint("CENTER", b, "CENTER", 0, 0)
    mark:SetTexture(NS.Icon("close"))
    NS.Skin.Mark(mark)
    b:SetScript("OnClick", onClick)
    NS.Tip.Attach(b, tip, "chrome")
    return b
end

local function makeWord(strip)
    local chip = CreateFrame("Frame", nil, strip, "BackdropTemplate")
    chip:SetHeight(WORD_H)
    NS.Skin.Card(chip)
    chip.text = UI.Label(chip, "body")
    chip.text:SetPoint("LEFT", chip, "LEFT", WORD_PAD, 0)
    chip.text:SetPoint("RIGHT", chip, "RIGHT", -CLOSE_W - 3, 0)
    chip.close = UI.CloseMark(chip, CLOSE_W, WORD_H, function() strip.opts.onRemove(chip.index) end, L["Take it out."])
    chip.close:SetPoint("RIGHT", chip, "RIGHT", -2, 0)
    NS.Tip.Attach(chip, wordTip, "chrome")
    return chip
end

local looks = 0      -- how often the skin or its font changed: a word is measured again after that
if NS.Skin and NS.Skin.OnLooksChanged then NS.Skin.OnLooksChanged(function() looks = looks + 1 end) end

local function paintWord(chip, term, i, width)
    chip.index = i
    if chip.term ~= term or chip.looks ~= looks then
        chip.term, chip.looks = term, looks
        NS.Skin.Text(chip.text, NS.RuleText.ListName(term) and "sem.info" or "body")
        chip.text:SetText(term)
        chip.wide = math.ceil(chip.text:GetUnboundedStringWidth()) + WORD_PAD + CLOSE_W + 4
    end
    chip:SetWidth(math.min(chip.wide, width))
    chip:Show()
end

--- Words side by side over as many lines as they take, each with a mark that takes it out, then a box that adds one. The
--- names of lists stand in a color of their own.
--- @param parent table
--- @param opts table { onAdd = fn(text), onRemove = fn(index), menu = fn(button) (a button that opens a menu takes the box's
---   place), tip = that button's }
--- @return table the frame, with SetWords(words, width), which answers its height
function UI.Words(parent, opts)
    local strip = CreateFrame("Frame", nil, parent)
    strip.opts, strip.pool, strip.shown = opts, {}, 0
    strip.add = opts.menu and UI.Button(strip, ADD_W, "", opts.menu, { tip = opts.tip }) or UI.Edit(strip, { hint = L["+ word"], tip = L["Type a word or a phrase and press Enter."],
        onEnter = function(text)
            if not text:find("%S") then return strip.add:ClearFocus() end
            strip.add:Fill("")
            opts.onAdd(text)
        end })
    strip.add:SetWidth(ADD_W)

    function strip:SetWords(words, width)
        local x, y = 0, 0
        local function place(frame, w)
            if x > 0 and x + w > width then x, y = 0, y + UI.BUTTON_H + WORD_GAP end
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", self, "TOPLEFT", x, -y)
            x = x + w + WORD_GAP
        end
        for i, term in ipairs(words) do
            local chip = self.pool[i] or makeWord(self)
            self.pool[i] = chip
            paintWord(chip, term, i, width)
            place(chip, chip:GetWidth())
        end
        for i = #words + 1, #self.pool do self.pool[i]:Hide() end
        self.shown = #words
        place(self.add, ADD_W)
        local h = y + UI.BUTTON_H
        self:SetSize(width, h)
        return h
    end
    return strip
end
