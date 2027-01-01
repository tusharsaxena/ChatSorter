local _, NS = ...
-- modules/RulesTab.lua — NS.RulesTab, the Rules tab: at the left a line for every rule, or every ready-made list, and at the
-- right the one that is open (modules/RuleEditor.lua), the suggestions (modules/Suggest.lua), or the export and import page
-- (modules/ShareView.lua).
--
-- WHAT A LINE SHOWS is the rule's color, which is its switch too, and its name. A word stands at its end when something
-- is wrong with the rule or not saved, else "addons" for a rule that looks at what other addons print. All that is rarely needed is under More (modules/RuleMenu.lua).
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

local LEFT_W, SPLIT, ROW_H, PAD = 230, 16, 26, 9
local SQUARE_W = 2 * PAD + 9
local DRAW_S = 0.5
-- The look of the line while suggestions wait: filled, and in another color than the buttons that make and save.
local WAITING = { primary = true, tokens = { bg = "sem.good", hoverBg = "sem.goodAlt", border = "sem.good", text = "cs.chipOn" } }

--- The pages at the right, by name: "edit", "suggest", "export", "import". Each is { build = fn(pane) -> page,
--- paint = fn(page), footer = fn() -> left, right (else the tab's), isHeld = fn(page) -> whether what comes in by
--- itself has to wait, as the mouse is on it }.
Tab.PAGES = {}

local kind = "rules"
local page = "edit"
local open = {}              -- kind -> { key, id } of what is open, or { removed = id }
local message = ""           -- what stands in the tester
local printer                -- the addon that printed it, when it came from an addon's row on the board
local showAll = false        -- whether it says what the other rules make of it too
local note                   -- why the last press did nothing, for the editor
local pages = {}
local rows = {}
local pane, timer

NS.World.HoldPage(function(to)
    local was = { kind = kind, page = page, open = open, message = message, printer = printer, showAll = showAll, note = note }
    to = to or { kind = "rules", page = "edit", open = {}, message = "", showAll = false }
    kind, page, open, message, printer, showAll, note = to.kind, to.page, to.open, to.message, to.printer, to.showAll, to.note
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

-- { id, key, item, draft }: those in use, and the new ones.
local function listed()
    local out = {}
    for _, item in ipairs(NS.Rules.All(kind)) do
        local d = Draft.IsChanged(kind, item.id) and Draft.Open(kind, item.id) or nil
        out[#out + 1] = { id = item.id, item = d and d.item or item, draft = d }
    end
    if kind == "lists" then table.sort(out, byName) end
    for _, d in ipairs(Draft.News(kind)) do out[#out + 1] = { key = d.key, item = d.item, draft = d } end
    return out
end

local function nameOf(item)
    if kind == "lists" then return item.id ~= "" and item.id or L["New list"] end
    return item.name ~= "" and item.name or L["New rule"]
end
Tab.NameOf = nameOf

-- The word at a line's right end, and its color: what there is to see to, else whose lines the rule looks at.
local function stateOf(entry)
    if entry.draft then return L["not saved"], "sem.warn" end
    if kind == "lists" then
        if NS.Rules.NameProblem(entry.id) then return L["check it"], "sem.statusWarn" end
        return "", "muted"
    end
    if NS.Rules.IsStopped(entry.id) then return L["stopped"], "sem.bad" end
    if problemOf(entry.id) then return L["check it"], "sem.statusWarn" end
    return entry.item.source and L["addons"] or "", "muted"
end

-- The color of the first tag it gives.
local function colorOf(rule)
    for _, id in ipairs(Draft.Tags(rule)) do
        local tag = type(id) == "table" and id or NS.Rules.Get("tags", id)
        if tag then return NS.UI.TagColor(tag) end
    end
    return NS.UI.TagColor({})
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
--- What stands in the tester, and the addon that printed it when that is known.
function Tab.Message() return message, printer end

local function isOpen(entry)
    local at = open[kind]
    if page ~= "edit" or not at then return false end
    return entry.id ~= nil and at.id == entry.id or entry.key ~= nil and at.key == entry.key
end

-- Something is always open as long as there is something: the first in the list to begin with.
local function settle()
    if Tab.Current() or Tab.Removed() then return end
    local first = rows[1]
    open[kind] = first and { id = first.id, key = first.key } or nil
end

-- ── drawing ─────────────────────────────────────────────────────────────────────────────────

function Tab.OnScreen()
    return pane ~= nil and NS.Tabs.OnScreen("rules")
end

local function paintRow(row)
    if row.entry then NS.UI.RailRow(row, isOpen(row.entry)) end
end

local function createRow(row)
    row.square = NS.UI.Square(row, SQUARE_W, function() if row.entry then Tab.Switch(row.entry) end end,
        L["Switch this rule on or off. That works at once."])
    row.square:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    row.square:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    row.state = NS.UI.Label(row, "muted", { justify = "RIGHT" })
    row.state:SetPoint("RIGHT", row, "RIGHT", -PAD, 0)
    row.name = NS.UI.Label(row, "body")
    row:SetScript("OnClick", function(self) if self.entry then Tab.OpenEntry(self.entry) end end)
    NS.UI.HotRow(row, paintRow)
    -- the mouse on the square is still on the line
    row.square:HookScript("OnEnter", function() row.hot = true paintRow(row) end)
    row.square:HookScript("OnLeave", function() row.hot = false paintRow(row) end)
end

-- A list has no switch, so its name begins where the square would.
local function placeName(row, isList)
    if row.isList == isList then return end
    row.isList = isList
    row.square:SetShown(not isList)
    row.name:ClearAllPoints()
    row.name:SetPoint("LEFT", row, "LEFT", isList and PAD or SQUARE_W, 0)
    row.name:SetPoint("RIGHT", row.state, "LEFT", -6, 0)
end

local function bindRow(row, index)
    local entry = rows[index]
    row.entry = entry
    if not entry then return end
    placeName(row, kind == "lists")
    row.name:SetText(nameOf(entry.item))
    local state, color = stateOf(entry)
    row.state:SetText(state)
    if row.stateColor ~= color then
        row.stateColor = color
        NS.Skin.Text(row.state, color)
    end
    local on = true
    if kind == "rules" then
        if entry.draft then on = Draft.IsOn(entry.draft) else on = entry.item.enabled ~= false end
        row.square:Set(on, colorOf(entry.item))
    end
    row.name:SetAlpha(on and 1 or NS.Board.OLD_ALPHA)
    paintRow(row)
end

-- The line for the suggestions is there while there are some, or while their page is open.
local function hasLine() return page == "suggest" or kind == "rules" and #NS.Learn.Suggestions() > 0 end

local function paintLine()
    local n = #NS.Learn.Suggestions()
    NS.UI.SetOn(pane.suggest, page == "suggest", WAITING)
    pane.suggest.text:SetText(n == 0 and L["Suggestions"] or n == 1 and L["1 suggestion to look at"]
        or L["%d suggestions to look at"]:format(n))
end

-- What stands over the list, and the list under it.
local function placeLeft()
    local y = 6
    for _, b in ipairs({ pane.back, pane.suggest }) do
        local on
        if b == pane.back then on = kind == "lists" else on = hasLine() end
        b:SetShown(on)
        if on then
            b:SetPoint("TOPLEFT", pane.left, "TOPLEFT", 0, -y)
            y = y + NS.UI.BUTTON_H + 6
        end
    end
    if pane.top == y then return end
    pane.top = y
    pane.host:SetPoint("TOPLEFT", pane.left, "TOPLEFT", 0, -y)
end

local function paintLeft()
    paintLine()
    placeLeft()
    pane.new.text:SetText(kind == "lists" and L["+ New list"] or L["+ New rule"])
    if pane.list then pane.list:SetCount(#rows) end
end

local function paint()
    rows = listed()
    settle()
    paintLeft()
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
    if what ~= "edit" then kind = "rules" end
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

function Tab.OpenEntry(entry) show("edit", { id = entry.id, key = entry.key }) end

--- Switch a listed rule on or off, whatever is open. One that cannot be is opened, where it says why.
function Tab.Switch(entry)
    local d = draftOf(entry)
    if not d then return end
    local ok, err = Draft.SetEnabled(d, not Draft.IsOn(d))
    if ok then
        NS.Debug("UI", "rules: %s switched %s", entry.id or "a new one", d.item.enabled and "on" or "off")
        return Tab.Repaint()
    end
    Tab.OpenEntry(entry)
    Tab.Say(err)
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
        -- a new one goes on under its own key, and what stands in its boxes stays
        if pages.edit and pages.edit.shown == d.key then pages.edit.shown = (Tab.Current() or d).key end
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
    local of = kind      -- the player goes on using the tab while the question is open
    local function go()
        Draft.Drop(d)
        NS.Rules.Remove(of, item.id)
        if open[of] and open[of].id == item.id then open[of] = item.shipped and { removed = item.id } or nil end
        NS.CloseMenu()
        note = nil
        Tab.Repaint()
    end
    if not item.changed then return go() end
    NS.UI.Ask((item.shipped and L["Remove %s? Your changes to it are lost."] or L["Remove %s? It cannot be brought back."]):format(nameOf(item)), go)
end

--- Put a shipped item that was removed back, and open it.
function Tab.PutBack(id)
    NS.Rules.Reset(kind, id)
    show("edit", { id = id })
end

--- Put a changed shipped item back to how it came.
function Tab.Reset()
    local item, d = savedItem()
    if not (item and item.shipped and item.changed) then return end
    local of = kind      -- as in Tab.Remove
    NS.UI.Ask(L["Put %s back to how it came? Your changes to it are lost."]:format(nameOf(item)), function()
        Draft.Drop(d)
        NS.Rules.Reset(of, item.id)
        Tab.Repaint()
    end)
end

--- Try this message in the tester.
function Tab.SetMessage(raw)
    message, printer = raw, nil
    Tab.Repaint()
end

--- What the tab begins with in test mode, without drawing it: a rule's id, or nil, and a message to try.
function Tab.Preset(id, raw)
    open.rules, message, printer = id and { id = id } or nil, raw, nil
end

--- Whether the tester says what every rule makes of the message, not the open one alone.
function Tab.ShowsAll() return showAll end
function Tab.SetShowAll(on)
    showAll = on
    Tab.Repaint()
end

-- Bring the tab on the screen.
local function bring() NS.Tabs.Open("rules") end

-- Whether a rule looks at such a line: what this addon printed, or with nil what a player said.
local function looksAt(rule, addon)
    if not addon then return rule.source == nil end
    return rule.source == "addon" and NS.Tester.PrinterOf(rule, addon) == addon
end

-- A saved rule as it opens, with the changes that are not saved.
local function asOpened(rule)
    return Draft.IsChanged("rules", rule.id) and Draft.Open("rules", rule.id).item or rule
end

-- The first rule that matches the line, else the first that looks at such lines. One that was changed to look at others is passed over.
local function ruleFor(raw, addon)
    local ask = addon and NS.Rules.MatchAddon or NS.Rules.Match
    for _, hit in ipairs((ask(NS.Clean.Text(raw), addon, true))) do if looksAt(asOpened(hit.rule), addon) then return hit.rule end end
    for _, rule in ipairs(NS.Rules.All("rules")) do if looksAt(asOpened(rule), addon) then return rule end end
end

--- Open the tab with a message in the tester and what every rule makes of it, or with `addon` a line that addon printed. A rule that
--- is open stays open when it looks at such lines; else it is the first one that matches, or the first that looks at them. The page
--- of a removed rule has no tester, so it does not stay.
function Tab.TryMessage(raw, addon)
    kind, page, note, message, printer, showAll = "rules", "edit", nil, raw, addon, true
    local d = Tab.Current()
    if not (d and looksAt(d.item, addon)) then
        local rule = ruleFor(raw, addon)
        if rule or Tab.Removed() then open.rules = rule and { id = rule.id } or nil end
    end
    bring()
    Tab.Repaint()
end

--- Open the tab on a page, by name. Unlike SetPage it opens the window too, and a page that is open stays.
function Tab.OpenPage(name)
    page, note = name, nil
    if name ~= "edit" then kind = "rules" end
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

--- Open the tab with a new rule made from a chat message (modules/RuleFrom.lua) and that message in the tester. The same
--- message once more brings back the rule it made, as long as that is not saved. Other drafts stay as they are.
--- @param raw string
--- @param channel string|nil the key of where it was said, when that is known
--- @param item table
--- @param addon string|nil the addon that printed it, when it is no player's
function Tab.NewFromMessage(raw, channel, item, addon)
    local d = Draft.MadeFrom(raw, addon)
    if not d then
        d = Draft.New("rules", item)
        d.from = { raw = raw, channel = channel, addon = addon }
    end
    message, printer, showAll = raw, addon, false
    Tab.OpenDraft(d.key)
    bring()
    Tab.Repaint()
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

-- A line over the list, its words at the left.
local function topLine(left, words, fn, tip)
    local b = NS.UI.Button(left, LEFT_W, words, fn, { tip = tip })
    b.text:SetJustifyH("LEFT")
    b.text:SetPoint("LEFT", b, "LEFT", PAD, 0)
    return b
end

local function buildLeft(p)
    local left = CreateFrame("Frame", nil, p)
    left:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 0, 0)
    left:SetWidth(LEFT_W)
    p.left = left
    p.back = topLine(left, L["Back to the rules"], function() Tab.SetKind("rules") end)
    p.suggest = topLine(left, "", function() Tab.SetPage("suggest") end,
        L["Messages that keep coming and that no rule matches, each with a rule that would."])
    p.new = NS.UI.Button(left, LEFT_W, "", function() Tab.New() end, { primary = true, tip = L["Begin a new one. It does nothing until you save it."] })
    p.new:SetPoint("BOTTOMLEFT", left, "BOTTOMLEFT", 0, 6)
    p.host = CreateFrame("Frame", nil, left)
    p.host:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -6)
    p.host:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", 0, NS.UI.BUTTON_H + 12)
    p.list = NS.MakeList(p.host, { rowHeight = ROW_H, create = createRow, bind = bindRow })
    if not p.list then
        local none = NS.UI.Label(p.host, "muted", { justify = "CENTER", wrap = true })
        none:SetAllPoints(p.host)
        none:SetText(L["%s, so the rules cannot be listed."]:format(NS.LIBKA0S_MISSING))
    end
end

local function build(p)
    pane = p
    buildLeft(p)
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
    if kind == "lists" then return L["%d word lists"]:format(#NS.Rules.All("lists")), "" end
    local on, stopped, all = 0, 0, NS.Rules.All("rules")
    for _, rule in ipairs(all) do
        if NS.Rules.IsStopped(rule.id) then stopped = stopped + 1 elseif rule.enabled then on = on + 1 end
    end
    local left = #all == 1 and L["1 rule, %d on"]:format(on) or L["%d rules, %d on"]:format(#all, on)
    if stopped > 0 then left = left .. " \194\183 " .. L["%d stopped for being too slow"]:format(stopped) end
    local crowded = NS.Rules.Crowded()
    return left, crowded > 0 and L["Too many slow patterns: some were skipped for %d messages"]:format(crowded)
        or L["Click a square to switch a rule on or off"]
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
    if Tab.OnScreen() then
        -- the line for the suggestions would come or go over a list the mouse is on, and move a switch under it
        if pane.suggest:IsShown() ~= hasLine() and pane.host:IsMouseOver() == true then return drawSoon() end
        local isHeld = Tab.PAGES[page].isHeld
        if isHeld and pages[page] and isHeld(pages[page]) then
            paintLine()
            return drawSoon()
        end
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
