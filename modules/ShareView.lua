local _, NS = ...
-- modules/ShareView.lua — the Rules tab's export and import pages. What is in a string and what it would change is
-- modules/Share.lua's; nothing is taken over before the player has seen that and pressed the button.
--
-- LOAD ORDER. After modules/RulesTab.lua, which it registers into at FILE SCOPE.

local Tab, UI = NS.RulesTab, NS.UI
local L = NS.L

local READ_S = 0.3      -- a long string comes in over several frames; it is read once it is all there
local STEP_H, BAR = 20, 34

local function makePage(parent, title, words)
    local f = CreateFrame("Frame", nil, parent)
    local p = { frame = f }
    p.title = UI.Label(f, "heading", { font = "GameFontNormalLarge" })
    p.title:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -9)
    p.title:SetText(title)
    p.back = UI.Button(f, 130, L["Back to the rules"], function() Tab.SetPage("edit") end)
    p.back:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -6)
    p.words = UI.Label(f, "muted", { wrap = true })
    p.words:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -34)
    p.words:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -34)
    p.words:SetText(words)
    return p
end

-- ── export ──────────────────────────────────────────────────────────────────────────────────

local withChat = false

local function paintExport(p)
    UI.SetOn(p.chat, withChat)
    local s, why = NS.Share.Export(withChat)
    p.none:SetText(why or L["You have not made or changed anything yet, so there is nothing to export."])
    p.area.box:Fill(s or "")
    p.area:SetShown(s ~= nil)
    p.none:SetShown(s == nil)
end

local function buildExport(parent)
    local p = makePage(parent, L["Export"], L["Your own rules, tags and lists, and your changes to the shipped ones. Click the text, press Ctrl+A and Ctrl+C, and paste it where you want to keep it."])
    local f = p.frame
    p.chat = UI.Button(f, 190, L["With the chat settings"], function()
        withChat = not withChat
        Tab.Repaint()
    end, { tip = L["Also what chat does with each tag: show, show once, hide or block."] })
    p.chat:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -70)
    p.area = UI.Area(f, { raw = true, onType = function() p.area.box:Fill(NS.Share.Export(withChat)) end })
    p.area:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -100)
    p.area:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 6)
    p.area.box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    p.none = UI.Label(f, "muted", { wrap = true })
    p.none:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -104)
    p.none:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -104)
    return p
end

-- ── import ──────────────────────────────────────────────────────────────────────────────────

local pasted, data, problem, done = "", nil, nil, nil
local takeChat = false
local steps, timer = {}, nil
local pasteBox

local function readNow()
    timer = nil
    data, problem = nil, nil
    if pasted:find("%S") then data, problem = NS.Share.Read(pasted) end
    Tab.Repaint()
end

NS.World.HoldPage(function(to)
    local was = { pasted = pasted, data = data, problem = problem, done = done }
    to = to or { pasted = "" }
    pasted, data, problem, done = to.pasted, to.data, to.problem, to.done
    return was
end)
NS.World.BEFORE_TURN[#NS.World.BEFORE_TURN + 1] = function()
    if not timer then return end
    NS.addon:CancelTimer(timer)
    readNow()
end
NS.World.AFTER_TURN[#NS.World.AFTER_TURN + 1] = function()
    if pasteBox then pasteBox:Fill(pasted) end
end

local function onPaste(text)
    pasted, done = text, nil
    if timer then NS.addon:CancelTimer(timer) end
    timer = NS.addon:ScheduleTimer(readNow, READ_S)
end

local function takeOver(p)
    if not data then return end
    local n = NS.Share.Apply(data, takeChat)
    pasted, data = "", nil
    done = L["Done. Changes made: %d."]:format(n)
    p.area.box:Fill("")
    Tab.Repaint()
end

local function unsavedIn(list)
    local n = 0
    for _, step in ipairs(list) do if step.unsaved then n = n + 1 end end
    return n
end

-- What the plan comes to, with what it leaves out.
local function planWords(plan)
    local text = #steps > 0 and L["This will change:"] or plan.price and L["You have the rest of this already."] or L["You have all of this already."]
    if plan.price then text = text .. " " .. L["The list price is left out: {price} always means any price."] end
    if plan.others > 0 then text = text .. " " .. L["Left out, because this client does not have them: %d rules."]:format(plan.others) end
    return text
end

-- What stands over the list of changes, and its color.
local function headline(plan)
    if done then return done, "sem.good" end
    if problem then return problem, "sem.bad" end
    if not plan then return "", "muted" end
    local text = planWords(plan)
    local unsaved = unsavedIn(steps)
    if unsaved == 0 then return text, "body" end
    return text .. " " .. L["You have unsaved changes to %d of these, and they are lost."]:format(unsaved), "sem.warn"
end

local function paintImport(p)
    local plan = data and NS.Share.Plan(data, takeChat) or nil
    steps = plan and plan.steps or {}
    local text, color = headline(plan)
    p.head:SetText(text)
    NS.Skin.Text(p.head, color)
    p.chat:SetShown(data ~= nil and data.chat ~= nil)
    UI.SetOn(p.chat, takeChat)
    p.take:SetEnabled(#steps > 0)
    p.take:SetAlpha(#steps > 0 and 1 or NS.Board.OLD_ALPHA)
    if p.list then p.list:SetCount(#steps) end
end

local function buildImport(parent)
    local p = makePage(parent, L["Import"], L["Paste a string from Chat Sorter here. Nothing changes until you have seen what it does and pressed the button."])
    local f = p.frame
    p.area = UI.Area(f, { raw = true, onType = onPaste, hint = L["Paste it here with Ctrl+V."] })
    pasteBox = p.area.box
    p.area:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -66)
    p.area:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -66)
    p.area:SetHeight(80)
    p.head = UI.Label(f, "body", { wrap = true })
    p.head:SetPoint("TOPLEFT", p.area, "BOTTOMLEFT", 0, -8)
    p.head:SetPoint("TOPRIGHT", p.area, "BOTTOMRIGHT", 0, -8)
    local host = CreateFrame("Frame", nil, f)
    host:SetPoint("TOPLEFT", p.area, "BOTTOMLEFT", 0, -38)
    host:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, BAR)
    p.list = NS.MakeList(host, {
        rowHeight = STEP_H,
        create = function(row)
            row.text = UI.Label(row, "body")
            row.text:SetPoint("LEFT", row, "LEFT", 6, 0)
            row.text:SetPoint("RIGHT", row, "RIGHT", -6, 0)
            NS.Tip.Attach(row, function(r) return r.text:IsTruncated() and r.text:GetText() or nil end)
        end,
        bind = function(row, index)
            local step = steps[index]
            row.text:SetText(step and NS.Share.StepText(step) or "")
            UI.ListRow(row, index % 2 == 1, false)
        end,
    })
    p.take = UI.Button(f, 120, L["Take it over"], function() takeOver(p) end, { primary = true, tip = L["Make the changes listed above."] })
    p.take:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 6)
    p.chat = UI.Button(f, 190, L["With the chat settings"], function()
        takeChat = not takeChat
        Tab.Repaint()
    end, { tip = L["Also what chat does with each tag: show, show once, hide or block."] })
    p.chat:SetPoint("LEFT", p.take, "RIGHT", 6, 0)
    return p
end

Tab.PAGES.export = { build = buildExport, paint = paintExport }
Tab.PAGES.import = { build = buildImport, paint = paintImport }

NS.STAND_DOWN[#NS.STAND_DOWN + 1] = function()
    if timer then NS.addon:CancelTimer(timer) end
    timer = nil
end
