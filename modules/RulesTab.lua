local _, NS = ...
-- modules/RulesTab.lua — NS.RulesTab, the Rules tab: at the left every rule, or every ready-made list, and at the right the
-- one that is open (modules/RuleEditor.lua), the suggestions (modules/Suggest.lua), or the export and import page
-- (modules/ShareView.lua).
--
-- WHAT IS OPEN is a draft (modules/RuleDraft.lua), a shipped item the player removed, or one of the pages. It lasts
-- for the session. The order of the rules has no meaning, so there is nothing to move.
--
-- WHEN IT DRAWS. When the player does something, and shortly after a rule was stopped, which is told from inside the
-- judging of a message, or the suggestions changed: that is only noted, and drawn later, while the tab is on the screen.
--
-- LOAD ORDER. After modules/Tabs.lua and core/CoreSetup.lua, both reached at FILE SCOPE.
local Tab = {}
NS.RulesTab = Tab

local L = NS.L
local Draft = NS.Draft

local LEFT_W, SPLIT, ROW_H, PAD = 236, 8, 42, 9
local DRAW_S = 0.5
local TOP = 6 + 3 * (NS.UI.BUTTON_H + 6)      -- where the list begins
local BADGE_W, BADGE_H = 22, 14
local WAITING = { tokens = { border = "sem.good" } }      -- the look of the Suggestions button while there are some

--- The pages at the right, by name: "edit", "suggest", "export", "import". Each is { build = fn(pane) -> page,
--- paint = fn(page), footer = fn() -> left, right (else the tab's), isHeld = fn(page) -> whether what comes in by
--- itself has to wait, as the mouse is on it }.
Tab.PAGES = {}

local kind = "rules"
local page = "edit"
local open = {}              -- kind -> { key, id } of what is open, or { removed = id }
local message = ""           -- what stands in the tester
local note                   -- why the last press did nothing, for the editor
local pages = {}
local rows = {}
local pane, timer

NS.World.HoldPage(function(to)
    local was = { kind = kind, page = page, open = open, message = message, note = note }
    to = to or { kind = "rules", page = "edit", open = {}, message = "" }
    kind, page, open, message, note = to.kind, to.page, to.open, to.message, to.note
    return was
end)

-- ── what is listed ──────────────────────────────────────────────────────────────────────────

local problems, problemsAt = {}, nil      -- id -> a sentence or false, for one revision

local function problemOf(id)
    if problemsAt ~= NS.Rules.Revision() then problems, problemsAt = {}, NS.Rules.Revision() end
    if problems[id] == nil then problems[id] = NS.Rules.Problem(id) or false end
    return problems[id] or nil
end

local function byName(a, b) return a.id < b.id end

-- { id, key, item, draft, removed }: those in use, the new ones, and the shipped ones that were removed.
local function listed()
    local out = {}
    for _, item in ipairs(NS.Rules.All(kind)) do
        local d = Draft.IsChanged(kind, item.id) and Draft.Open(kind, item.id) or nil
        out[#out + 1] = { id = item.id, item = d and d.item or item, draft = d }
    end
    if kind == "lists" then table.sort(out, byName) end
    for _, d in ipairs(Draft.News(kind)) do out[#out + 1] = { key = d.key, item = d.item, draft = d } end
    for _, item in ipairs(NS.Rules.Removed(kind)) do out[#out + 1] = { id = item.id, item = item, removed = true } end
    return out
end

local function nameOf(item)
    if kind == "lists" then return item.id ~= "" and item.id or L["New list"] end
    return item.name ~= "" and item.name or L["New rule"]
end
Tab.NameOf = nameOf

-- The word at a row's right end, and its color.
local function stateOf(entry)
    if entry.removed then return L["removed"], "muted" end
    if entry.draft then return L["not saved"], "sem.warn" end
    if kind == "lists" then return entry.item.changed and L["changed"] or "", "muted" end
    if NS.Rules.IsStopped(entry.id) then return L["stopped"], "sem.bad" end
    if problemOf(entry.id) then return L["check it"], "sem.statusWarn" end
    if entry.item.enabled == false then return L["off"], "muted" end
    return "", "muted"
end

-- ── what is open ────────────────────────────────────────────────────────────────────────────

local function draftOf(at)
    if not at then return nil end
    if at.key then return Draft.Get(at.key) end
    return at.id and Draft.Open(kind, at.id) or nil
end

--- The draft that is open, or nil.
function Tab.Current() return draftOf(open[kind]) end

--- The shipped item that is open and was removed, or nil.
function Tab.Removed()
    local id = open[kind] and open[kind].removed
    for _, item in ipairs(id and NS.Rules.Removed(kind) or {}) do if item.id == id then return item end end
end

--- "rules" or "lists".
function Tab.Kind() return kind end
--- What is listed. READ ONLY.
function Tab.Items() return rows end
--- The page at the right, once drawn.
function Tab.Page(name) return pages[name] end
--- Why the last press did nothing, in words, or nil.
function Tab.Note() return note end
function Tab.Message() return message end

local function isOpen(entry)
    local at = open[kind]
    if page ~= "edit" or not at then return false end
    if entry.removed then return at.removed == entry.id end
    return entry.id ~= nil and at.id == entry.id or entry.key ~= nil and at.key == entry.key
end

-- Something is always open as long as there is something: the first in the list to begin with.
local function settle()
    if Tab.Current() or Tab.Removed() then return end
    local first = rows[1]
    open[kind] = first and { id = not first.removed and first.id or nil, key = first.key, removed = first.removed and first.id or nil } or nil
end

-- ── drawing ─────────────────────────────────────────────────────────────────────────────────

function Tab.OnScreen()
    return pane ~= nil and NS.Tabs.OnScreen("rules")
end

local function paintRow(row)
    if row.entry then NS.UI.ListRow(row, row.index % 2 == 1, isOpen(row.entry)) end
end

local function createRow(row)
    row.name = NS.UI.Label(row, "heading")
    row.state = NS.UI.Label(row, "muted", { justify = "RIGHT" })
    row.state:SetPoint("TOPRIGHT", row, "TOPRIGHT", -PAD, -5)
    row.name:SetPoint("TOPLEFT", row, "TOPLEFT", PAD, -5)
    row.name:SetPoint("RIGHT", row.state, "LEFT", -6, 0)
    row.words = NS.UI.Label(row, "muted")
    row.words:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", PAD, 5)
    row.words:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -PAD, 5)
    row.tags = NS.UI.Chips(row)
    row.tags:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", PAD, 3)
    row.tags:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -PAD, 3)
    row:SetScript("OnClick", function(self) if self.entry then Tab.OpenEntry(self.entry) end end)
    NS.UI.HotRow(row, paintRow)
end

local function bindRow(row, index)
    local entry = rows[index]
    row.entry, row.index = entry, index
    if not entry then return end
    row.name:SetText(nameOf(entry.item))
    local state, color = stateOf(entry)
    row.state:SetText(state)
    if row.stateColor ~= color then
        row.stateColor = color
        NS.Skin.Text(row.state, color)
    end
    local isList = kind == "lists"
    row.words:SetShown(isList)
    row.tags:SetShown(not isList)
    if isList then
        row.words:SetText(table.concat(entry.item.words, ", "))
    else
        row.tags:SetTags(Draft.Tags(entry.item), LEFT_W - 2 * PAD - 20)
    end
    row:SetAlpha((entry.removed or entry.item.enabled == false) and NS.Board.OLD_ALPHA or 1)
    paintRow(row)
end

-- The button for the suggestions, with how many there are.
local function paintEntry()
    local n = #NS.Learn.Suggestions()
    NS.UI.SetOn(pane.suggest, page == "suggest", n > 0 and WAITING or nil)
    pane.suggest.badge:SetShown(n > 0)
    pane.suggest.count:SetText(n > 0 and tostring(n) or "")
end

local function paintLeft()
    paintEntry()
    pane.kinds:Set(kind)
    pane.new.text:SetText(kind == "lists" and L["+ New list"] or L["+ New rule"])
    NS.UI.SetOn(pane.import, page == "import")
    NS.UI.SetOn(pane.export, page == "export")
    pane.list:SetCount(#rows)
end

local function paint()
    rows = listed()
    settle()
    if pane.list then paintLeft() end
    for name, p in pairs(pages) do p.frame:SetShown(name == page) end
    if not pages[page] then
        pages[page] = Tab.PAGES[page].build(pane.right)
        pages[page].frame:SetAllPoints(pane.right)
    end
    Tab.PAGES[page].paint(pages[page])
end

--- Draw the tab again if it is on the screen.
function Tab.Repaint()
    if not Tab.OnScreen() then return end
    paint()
    NS.Tabs.PaintFooter()
end

local function show(what, at)
    NS.CloseMenu()
    page, note = what, nil
    if at then open[kind] = at end
    Tab.Repaint()
end

-- ── what the player does ────────────────────────────────────────────────────────────────────

--- Do something to the open draft and draw. `fn(d)` may answer nil or false and a sentence, which is shown.
function Tab.Do(fn)
    local d = Tab.Current()
    if not d then return end
    local ok, err = fn(d)
    note = not ok and err or nil
    Tab.Repaint()
end

function Tab.SetKind(to)
    kind = to
    show("edit")
end

--- Say something on the page that is open, or with nil take it back.
function Tab.Say(words)
    note = words
    Tab.Repaint()
end

--- Open "suggest", "export" or "import"; once more, and what was open before is back.
function Tab.SetPage(name) show(page == name and "edit" or name) end

function Tab.OpenEntry(entry)
    show("edit", entry.removed and { removed = entry.id } or { id = entry.id, key = entry.key })
end

--- Open a new rule or list that is not saved. `item` and `save` are Draft.New's.
function Tab.New(item, save) show("edit", { key = Draft.New(kind, item, save).key }) end

--- Save what is open.
function Tab.Save()
    Tab.Do(function(d)
        local id, err = Draft.Save(d)
        if not id then return nil, err end
        NS.Debug("UI", "rules: %s %s saved", kind, id)
        open[kind] = { id = id }
        return true
    end)
end

--- Forget the changes; a new one is gone then.
function Tab.Undo()
    Tab.Do(function(d)
        Draft.Drop(d)
        return true
    end)
end

-- What the open item is once saved, without the draft's changes.
local function savedItem()
    local d = Tab.Current()
    return d and not d.new and NS.Rules.Get(kind, d.item.id) or nil, d
end

--- Remove what is open. A shipped one that is as it came can be put back, so only the player's own work is asked about.
function Tab.Remove()
    local item, d = savedItem()
    if not item then return end
    local function go()
        Draft.Drop(d)
        NS.Rules.Remove(kind, item.id)
        show("edit", item.shipped and { removed = item.id } or nil)
    end
    if not item.changed then return go() end
    NS.UI.Ask((item.shipped and L["Remove %s? Your changes to it are lost."] or L["Remove %s? It cannot be brought back."]):format(nameOf(item)), go)
end

--- Put a changed or removed shipped item back to how it came.
function Tab.Reset()
    local gone = Tab.Removed()
    if gone then
        NS.Rules.Reset(kind, gone.id)
        return show("edit", { id = gone.id })
    end
    local item, d = savedItem()
    if not (item and item.shipped and item.changed) then return end
    NS.UI.Ask(L["Put %s back to how it came? Your changes to it are lost."]:format(nameOf(item)), function()
        Draft.Drop(d)
        NS.Rules.Reset(kind, item.id)
        Tab.Repaint()
    end)
end

--- Try this message in the tester.
function Tab.SetMessage(raw)
    message = raw
    Tab.Repaint()
end

-- Bring the tab on the screen, in the full window.
local function bring() NS.Tabs.Open("rules") end

--- Open the tab with a message in the tester. What is open stays open; else it is the first rule that matches.
function Tab.TryMessage(raw)
    kind, page, note, message = "rules", "edit", nil, raw
    if not (Tab.Current() or Tab.Removed()) then
        local match = NS.Tester.Explain(raw).matches[1]
        if match then open.rules = { id = match.rule.id } end
    end
    bring()
    Tab.Repaint()
end

--- Open the tab on a page, by name. Unlike SetPage it opens the window too, and a page that is open stays.
function Tab.OpenPage(name)
    page, note = name, nil
    bring()
    Tab.Repaint()
end

--- Open the tab on a rule, by its id.
function Tab.OpenRule(id)
    kind, open.rules = "rules", { id = id }
    Tab.OpenPage("edit")
end

--- Open the tab with a new rule or list to finish, such as a suggestion: `save(item)` takes the place of saving it as a new
--- one and answers an id, or nil and a sentence. Answers the draft's key, for OpenDraft.
function Tab.EditNew(what, item, save)
    kind = what
    Tab.New(item, save)
    bring()
    Tab.Repaint()
    return open[kind].key
end

--- Go back to a new one that is not saved yet, by its key. False when it was saved or thrown away.
function Tab.OpenDraft(key)
    local d = Draft.Get(key)
    if not d then return false end
    kind = d.kind
    show("edit", { key = key })
    return true
end

-- ── the tab ─────────────────────────────────────────────────────────────────────────────────

local function buildEntry(left)
    local b = NS.UI.Button(left, LEFT_W, L["Suggestions"], function() Tab.SetPage("suggest") end,
        { tip = L["Messages that keep coming and that no rule matches, each with a rule that would."] })
    b:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -6)
    b.text:SetJustifyH("LEFT")
    b.text:SetPoint("LEFT", b, "LEFT", PAD, 0)
    b.badge = b:CreateTexture(nil, "ARTWORK")
    b.badge:SetSize(BADGE_W, BADGE_H)
    b.badge:SetPoint("RIGHT", b, "RIGHT", -PAD, 0)
    b.count = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.count:SetPoint("CENTER", b.badge, "CENTER", 0, 0)
    NS.Skin.Font(b.count)
    NS.SkinPaint(b.badge, function(ground)
        local r, g, bl = NS.SkinColor("sem.good")
        if r then ground:SetColorTexture(r, g, bl, 1) end
        r, g, bl = NS.SkinColor("cs.chipOn")
        if r then b.count:SetTextColor(r, g, bl) end
    end)
    return b
end

local function build(p)
    pane = p
    local left = CreateFrame("Frame", nil, p)
    left:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 0, 0)
    left:SetWidth(LEFT_W)
    p.kinds = NS.UI.Choice(left, {
        { "rules", L["Rules"], L["What gives a message its tags."] },
        { "lists", L["Word lists"], L["The ready-made lists: words that mean the same, with short names and misspellings. A rule uses one by its name."] },
    }, LEFT_W / 2, Tab.SetKind)
    p.suggest = buildEntry(left)
    p.kinds:SetPoint("TOPLEFT", p.suggest, "BOTTOMLEFT", 0, -6)
    p.new = NS.UI.Button(left, 104, "", function() Tab.New() end, { tip = L["Begin a new one. It does nothing until you save it."] })
    p.new:SetPoint("TOPLEFT", p.kinds, "BOTTOMLEFT", 0, -6)
    p.import = NS.UI.Button(left, 62, L["Import"], function() Tab.SetPage("import") end,
        { tip = L["Take over rules, tags and lists from a string. You see what will change first."] })
    p.import:SetPoint("LEFT", p.new, "RIGHT", 4, 0)
    p.export = NS.UI.Button(left, 62, L["Export"], function() Tab.SetPage("export") end,
        { tip = L["Your rules, tags and lists as one string, to keep or to give away."] })
    p.export:SetPoint("LEFT", p.import, "RIGHT", 4, 0)
    local host = CreateFrame("Frame", nil, left)
    host:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -TOP)
    host:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", 0, 0)
    p.list = NS.MakeList(host, { rowHeight = ROW_H, create = createRow, bind = bindRow })
    if not p.list then
        local none = NS.UI.Label(host, "muted", { justify = "CENTER", wrap = true })
        none:SetAllPoints(host)
        none:SetText(L["%s, so the rules cannot be listed."]:format(NS.LIBKA0S_MISSING))
    end
    local line = p:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPLEFT", p, "TOPLEFT", LEFT_W + SPLIT / 2, -6)
    line:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", LEFT_W + SPLIT / 2, 0)
    line:SetWidth(NS.PixelSize(p, 1))
    NS.Skin.Divider(line)
    p.right = CreateFrame("Frame", nil, p)
    p.right:SetPoint("TOPLEFT", p, "TOPLEFT", LEFT_W + SPLIT, 0)
    p.right:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 0)
end

local function footer()
    if Tab.PAGES[page].footer then return Tab.PAGES[page].footer() end
    local on, stopped, all = 0, 0, NS.Rules.All("rules")
    for _, rule in ipairs(all) do
        if NS.Rules.IsStopped(rule.id) then stopped = stopped + 1 elseif rule.enabled then on = on + 1 end
    end
    local left = L["%d of %d rules on"]:format(on, #all)
    if stopped > 0 then left = left .. " \194\183 " .. L["%d stopped for being too slow"]:format(stopped) end
    local crowded = NS.Rules.Crowded()
    return left, crowded > 0 and L["Too many slow patterns: some were skipped for %d messages"]:format(crowded) or ""
end

NS.Tabs.Register("rules", {
    label = L["Rules"], tip = L["What gives a message its tags, and a place to try one."],
    build = build, paint = paint, footer = footer,
})

local onTimer

local function drawSoon()
    if not timer and Tab.OnScreen() then timer = NS.addon:ScheduleTimer(onTimer, DRAW_S) end
end

onTimer = function()
    timer = nil
    problemsAt = nil
    local isHeld = Tab.PAGES[page].isHeld
    if isHeld and pages[page] and Tab.OnScreen() and isHeld(pages[page]) then
        paintEntry()
        return drawSoon()
    end
    Tab.Repaint()
end

Tab.__ev = NS.NewBusTarget()
if Tab.__ev then
    Tab.__ev:RegisterMessage(NS.MSG.RULE_STOPPED, function()
        problemsAt = nil
        drawSoon()
    end)
    Tab.__ev:RegisterMessage(NS.MSG.SUGGESTIONS_CHANGED, drawSoon)
end

NS.STAND_DOWN[#NS.STAND_DOWN + 1] = function()
    if timer then NS.addon:CancelTimer(timer) end
    timer = nil
end
