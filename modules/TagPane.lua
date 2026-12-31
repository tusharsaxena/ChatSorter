local _, NS = ...
-- modules/TagPane.lua — the right side of the Tags tab: the tag that is open, with its name, its color, its place on the
-- board, the rules that give it, and the buttons that remove it or put it back.
--
-- THE NAME is taken with Enter, or when the player goes on to something else; Escape puts the old one back. THE COLOR is
-- the client's color picker: what is tried on it is saved a moment later, so that dragging does not save at every step.
--
-- LOAD ORDER. After modules/TagsTab.lua, which it registers into, and core/ChatSorter.lua (NS.STAND_DOWN), at FILE SCOPE.

local Tab, UI = NS.TagsTab, NS.UI
local L = NS.L

local COLOR_S = 0.2
local MAX_NAME = 30          -- letters
local MAX_RULES = 6          -- how many of the rules that give it are named
local X = 8

-- ── the color ───────────────────────────────────────────────────────────────────────────────

local tried, timer           -- { id, color } waiting to be saved
local made                   -- the pane, once built

local function saveColor(id, color)
    local tag = NS.Rules.Copy("tags", id)
    if not tag or tag.color == color then return end      -- it may have been removed while the picker was open
    tag.color = color
    NS.Rules.Save("tags", tag)
    Tab.Repaint()
end

local function stopTimer()
    if timer then NS.addon:CancelTimer(timer) end
    timer = nil
end

local function onTimer()
    timer = nil
    saveColor(tried.id, tried.color)
end

local function byte(v) return math.floor(math.max(0, math.min(1, v)) * 255 + 0.5) end

local function pickColor()
    local tag, gone = Tab.Current()
    if not tag or gone then return end
    local id, before = tag.id, tag.color
    local r, g, b = UI.TagColor(tag)
    local turn = NS.World.Turn()      -- the picker may outlive the world its tag is of
    local there = NS.Compat.PickColor(r, g, b, function(r2, g2, b2)
        if NS.World.Turn() ~= turn then return end
        tried = { id = id, color = ("%02x%02x%02x"):format(byte(r2), byte(g2), byte(b2)) }
        if not timer then timer = NS.addon:ScheduleTimer(onTimer, COLOR_S) end
    end, function()
        if NS.World.Turn() ~= turn then return end
        stopTimer()
        saveColor(id, before)
    end)
    if not there then Tab.Say(L["The game has no color picker to open."]) end
end

-- ── the name ────────────────────────────────────────────────────────────────────────────────

-- Take what stands in the box as the open tag's name.
local function commit(p)
    local tag = p.nameId and NS.Rules.Copy("tags", p.nameId)
    if not tag or p.name.value == tag.name then return end
    local name = p.name.value:gsub("|", " "):match("^%s*(.-)%s*$")
    local err
    if name == "" then
        err = L["Give it a name first."]
    elseif Tab.IsTaken(name, tag.id) then
        err = L["There is a tag with that name already."]
    end
    if not err then
        tag.name = name
        NS.Rules.Save("tags", tag)
    end
    p.name:Fill(NS.Rules.Get("tags", tag.id).name)
    Tab.Say(err)
end

-- What is being typed is left alone: the box is only filled for another tag, or when the name was changed elsewhere.
local function paintName(p, tag)
    if p.nameId == tag.id and p.nameWas == tag.name then return end
    p.nameId, p.nameWas = tag.id, tag.name
    p.name:Fill(tag.name)
end

-- ── the buttons ─────────────────────────────────────────────────────────────────────────────

local function move(by)
    local id = Tab.OpenId()
    if id and NS.Rules.Move(id, by) then Tab.Say(nil) end
end

local function remove()
    local tag, gone = Tab.Current()
    if not tag or gone then return end
    local text = L["Remove %s? The ads on the board lose this tag for good."]:format(tag.name)
    local off = NS.Rules.OnlyWith(tag.id)
    if off > 0 then text = text .. " " .. L["Rules that are switched off, because they give no other tag: %d."]:format(off) end
    if tag.id == NS.Judge.LANGUAGE_TAG then text = text .. " " .. L["The language filter is off until you put the tag back."] end
    if not tag.shipped then text = text .. " " .. L["The tag cannot be brought back."] end
    UI.Ask(text, function()
        NS.Rules.Remove("tags", tag.id)
        Tab.Say(nil)
    end)
end

local function reset()
    local tag, gone = Tab.Current()
    if not tag or gone then return end
    UI.Ask(L["Put %s back to how it came? Your changes to it are lost."]:format(tag.name), function()
        stopTimer()
        NS.Rules.Reset("tags", tag.id)
        Tab.Say(nil)
    end)
end

local function putBack()
    NS.Rules.Reset("tags", Tab.OpenId())
    Tab.Say(nil)
end

-- ── the pane ────────────────────────────────────────────────────────────────────────────────

local function build(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetAllPoints(parent)
    local p = { frame = f, on = CreateFrame("Frame", nil, f) }
    local on = p.on
    on:SetAllPoints(f)
    local y = 4
    local function put(part, h, across)
        part:SetPoint("TOPLEFT", on, "TOPLEFT", X, -y)
        if across then part:SetPoint("TOPRIGHT", on, "TOPRIGHT", 0, -y) end
        y = y + h
        return part
    end
    local function caption(words) put(UI.Label(on, "muted"), 17):SetText(words) end

    caption(L["Name"])
    p.name = UI.Edit(on, { hint = L["Name"] })
    p.name:SetMaxLetters(MAX_NAME)
    p.name:SetScript("OnEscapePressed", function(box)
        box:Fill(p.nameWas)
        box:ClearFocus()
    end)
    -- the same name is not saved twice: once taken, the box holds what is saved
    p.name:SetScript("OnEnterPressed", function(box)
        commit(p)
        box:ClearFocus()
    end)
    p.name:HookScript("OnEditFocusLost", function() commit(p) end)
    put(p.name, UI.BUTTON_H + 10, true)

    caption(L["Color"])
    p.color = put(UI.Button(on, 120, L["Change color"], pickColor, { tip = L["Pick the color this tag is drawn in."] }), UI.BUTTON_H + 10)
    p.swatch = on:CreateTexture(nil, "ARTWORK")
    p.swatch:SetSize(UI.BUTTON_H, UI.BUTTON_H)
    p.swatch:SetPoint("LEFT", p.color, "RIGHT", 6, 0)

    caption(L["Place on the board"])
    p.up = put(UI.Button(on, 90, L["Move up"], function() move(-1) end, { tip = L["Before the tag above it."] }), UI.BUTTON_H + 10)
    p.down = UI.Button(on, 90, L["Move down"], function() move(1) end, { tip = L["After the tag below it."] })
    p.down:SetPoint("LEFT", p.up, "RIGHT", 6, 0)

    p.used = put(UI.Label(on, "muted", { wrap = true }), 0, true)
    p.note = UI.Label(on, "sem.bad", { wrap = true })
    p.note:SetPoint("TOPLEFT", p.used, "BOTTOMLEFT", 0, -10)
    p.note:SetPoint("TOPRIGHT", p.used, "BOTTOMRIGHT", 0, -10)

    p.remove = UI.Button(on, 74, L["Remove"], remove, { tip = L["Take the tag away from every rule and ad."] })
    p.remove:SetPoint("BOTTOMRIGHT", on, "BOTTOMRIGHT", 0, 6)
    p.reset = UI.Button(on, 120, L["Reset to default"], reset, { tip = L["Its name, color and place as they came with the addon."] })
    p.reset:SetPoint("RIGHT", p.remove, "LEFT", -6, 0)

    p.gone = UI.Label(f, "muted", { wrap = true })
    p.gone:SetPoint("TOPLEFT", f, "TOPLEFT", X, -4)
    p.gone:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -4)
    p.back = UI.Button(f, 100, L["Put it back"], putBack, { primary = true })
    p.back:SetPoint("TOPLEFT", p.gone, "BOTTOMLEFT", 0, -10)
    made = p
    return p
end

-- The rules that give the tag, by name.
local function usedBy(id)
    if id == NS.Judge.LANGUAGE_TAG then return L["A message in another script gets this tag by itself. Languages, above the table, says which scripts count."] end
    local names, more = {}, 0
    for _, rule in ipairs(NS.Rules.All("rules")) do
        for _, tag in ipairs(rule.tags) do
            if tag == id and #names < MAX_RULES then names[#names + 1] = rule.name elseif tag == id then more = more + 1 end
        end
    end
    if #names == 0 then return L["No rule gives this tag yet. Pick it for a rule on the Rules tab."] end
    if more > 0 then names[#names + 1] = L["and %d more"]:format(more) end
    return L["Given by: %s"]:format(table.concat(names, ", "))
end

-- What the pane says of a tag that was removed.
local function goneText(id)
    if id == NS.Judge.LANGUAGE_TAG then
        return L["You removed this tag, and the language filter is off without it. It came with the addon, so it can be put back."]
    end
    return L["You removed this tag. It came with the addon, so it can be put back. The rules that gave it will give it again."]
end

local usedId, usedAt, usedText      -- the last answer, good until a rule or a tag changes

local function paint(p)
    local tag, gone = Tab.Current()
    p.on:SetShown(tag ~= nil and not gone)
    p.gone:SetShown(tag ~= nil and gone)
    p.back:SetShown(tag ~= nil and gone)
    if not tag or gone then
        p.nameId = nil
        if gone then p.gone:SetText(goneText(tag.id)) end
        return
    end
    paintName(p, tag)
    local r, g, b = UI.TagColor(tag)
    p.swatch:SetColorTexture(r, g, b, 1)
    local all = NS.Rules.All("tags")
    UI.Able(p.up, all[1].id ~= tag.id)
    UI.Able(p.down, all[#all].id ~= tag.id)
    if usedId ~= tag.id or usedAt ~= NS.Rules.Revision() then
        usedId, usedAt, usedText = tag.id, NS.Rules.Revision(), usedBy(tag.id)
    end
    p.used:SetText(usedText)
    p.note:SetText(Tab.Note() or "")
    p.reset:SetShown(tag.shipped and tag.changed)
end

Tab.PANE = { build = build, paint = paint, commit = commit }

-- What was typed or tried a moment ago belongs to the world that goes; the name of the tag there is not carried over.
NS.World.BEFORE_TURN[#NS.World.BEFORE_TURN + 1] = function()
    if timer then
        stopTimer()
        saveColor(tried.id, tried.color)
    end
    if not made then return end
    commit(made)
    made.nameId = nil
end

NS.STAND_DOWN[#NS.STAND_DOWN + 1] = stopTimer
