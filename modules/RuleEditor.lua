local _, NS = ...
-- modules/RuleEditor.lua — the right side of the Rules tab: the rule or list that is open, in one of three views (words to
-- click together, the same as text, or a pattern), what it gives and where, and under it the tester. It draws the
-- draft that is open and hands every change to it (modules/RuleDraft.lua); what the tester says is modules/Tester.lua's.
--
-- LOAD ORDER. After modules/RulesTab.lua, which it registers into at FILE SCOPE.

local Tab, Draft, UI = NS.RulesTab, NS.Draft, NS.UI
local L = NS.L

local HEAD_H, FOOT_H, TESTER_H = 40, 34, 172
local PAD, CAPTION_W, AREA_H = 8, 84, 66
local LINES, LINE_H, CHIPS_W = 5, 20, 190

local CAPTIONS = { first = L["any of"], more = L["and any of"], none = L["but none of"] }

-- Lay parts under one another in the scrolling middle.
local function stack(p)
    local s = { y = 0, w = math.max(200, p.width - 4) }
    function s.put(frame, h, x)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", p.body, "TOPLEFT", x or 0, -s.y)
        frame:Show()
        s.y = s.y + h
    end
    function s.text(fs, words)
        fs:SetWidth(s.w)
        fs:SetText(words)
        s.put(fs, math.max(14, math.ceil(fs:GetStringHeight())))
    end
    function s.gap(h) s.y = s.y + h end
    return s
end

-- ── the condition ───────────────────────────────────────────────────────────────────────────

-- The ready-made lists as a menu that adds one to a row or takes it out.
local function listMenu(button, row)
    local out = {}
    for i, list in ipairs(NS.Rules.All("lists")) do
        local term = "{" .. list.id .. "}"
        local function at()
            local d = Tab.Current()
            for k, word in ipairs(d and Draft.Row(d, row) or {}) do if word == term then return k end end
        end
        out[i] = { value = list.id, label = list.id, keepOpen = true, tooltip = table.concat(list.words, ", "),
            selected = function() return at() ~= nil end,
            onClick = function()
                local k = at()
                Tab.Do(function(d)
                    if k then Draft.RemoveWord(d, row, k) else Draft.AddWord(d, row, term) end
                    return true
                end)
            end }
    end
    table.sort(out, function(a, b) return a.label < b.label end)
    if #out == 0 then out[1] = { title = true, label = L["There are no lists."] } end
    NS.ContextMenu(button, out)
end

-- One row of words with its caption: `row` is its number, "none", or "list" for a list's own words.
local function makeWordRow(p, row)
    local r = CreateFrame("Frame", nil, p.body)
    r.caption = UI.Label(r, row == "none" and "sem.bad" or "muted")
    r.caption:SetPoint("TOPLEFT", r, "TOPLEFT", 0, -5)
    r.words = UI.Words(r, {
        onAdd = function(text) Tab.Do(function(d) Draft.AddWord(d, row, text) return true end) end,
        onRemove = function(i) Tab.Do(function(d) Draft.RemoveWord(d, row, i) return true end) end,
        onList = row ~= "list" and function(b) listMenu(b, row) end or nil,
    })
    if type(row) == "number" then
        r.drop = UI.Button(r, 22, "", function() Tab.Do(function(d) Draft.RemoveRow(d, row) return true end) end,
            { tip = L["Take this row out."] })
        local mark = r.drop:CreateTexture(nil, "OVERLAY")
        mark:SetSize(8, 8)
        mark:SetPoint("CENTER", r.drop, "CENTER", 0, 0)
        mark:SetTexture(NS.Icon("close"))
        NS.Skin.Mark(mark)
        r.drop:SetPoint("TOPRIGHT", r, "TOPRIGHT", 0, 0)
    end
    return r
end

local function putWords(p, s, row, d, caption)
    local r = p.rows[row] or makeWordRow(p, row)
    p.rows[row] = r
    local x, dropW = caption and CAPTION_W or 0, 0
    if r.drop then
        local many = Draft.Rows(d) > 1
        r.drop:SetShown(many)
        dropW = many and 28 or 0
    end
    r.caption:SetText(caption or "")
    r.words:ClearAllPoints()
    r.words:SetPoint("TOPLEFT", r, "TOPLEFT", x, 0)
    local h = r.words:SetWords(Draft.Row(d, row), s.w - x - dropW)
    r:SetSize(s.w, h)
    s.put(r, h)
    s.gap(6)
end

local function putArea(area, s, d)
    area:SetSize(s.w, AREA_H)
    area.box:Fill(Draft.Text(d))
    s.put(area, AREA_H)
    s.gap(4)
end

-- What stands for a rule that asks for neither side.
local EITHER = "either"

local function putSide(p, s, d)
    s.put(p.sideLabel, 0)
    p.sideLabel:SetPoint("TOPLEFT", p.body, "TOPLEFT", 0, -s.y - 5)
    p.side:Set(d.item.cond.side or EITHER)
    s.put(p.side, UI.BUTTON_H, CAPTION_W)
    s.gap(6)
end

local VIEWS = {}

function VIEWS.builder(p, s, d)
    s.text(p.label, L["A message matches when it has"])
    s.gap(5)
    for i = 1, Draft.Rows(d) do putWords(p, s, i, d, i == 1 and CAPTIONS.first or CAPTIONS.more) end
    putWords(p, s, "none", d, CAPTIONS.none)
    putSide(p, s, d)
    s.put(p.addRow, UI.BUTTON_H)
end

function VIEWS.text(p, s, d)
    s.text(p.label, L["The same rule as text"])
    s.gap(5)
    putArea(p.textArea, s, d)
    s.text(p.hint, L["/ means or, + means and, - means not, {name} is a ready-made list, \"two words\" stay together. =offer or =wanted at the end asks for one side."])
end

function VIEWS.regex(p, s, d)
    s.text(p.label, L["Regex, for full control"])
    s.gap(5)
    putArea(p.regexArea, s, d)
    putWords(p, s, "none", d, CAPTIONS.none)
    putSide(p, s, d)
    s.text(p.hint, L["It looks at the message in small letters, without punctuation. Works with ( | ) [ ] ? * + \\b \\d and more. A pattern that takes too long is stopped and marked."])
end

function VIEWS.list(p, s, d)
    s.text(p.label, L["The words and phrases in this list"])
    s.gap(5)
    putWords(p, s, "list", d)
end

-- ── what it gives, and where ────────────────────────────────────────────────────────────────

local function tagMenu(button)
    local d = Tab.Current()
    if not d then return end
    local out, tags = {}, {}
    if d.offered then tags[1] = Draft.NewTag(d.offered) end
    for _, tag in ipairs(NS.Rules.All("tags")) do tags[#tags + 1] = tag end
    for i, tag in ipairs(tags) do
        local r, g, b = UI.TagColor(tag)
        out[i] = { value = tag.id, label = tag.name, keepOpen = true, color = { r, g, b },
            selected = function()
                local now = Tab.Current()
                return now ~= nil and Draft.HasTag(now, tag.id)
            end,
            onClick = function() Tab.Do(function(now) Draft.FlipTag(now, tag.id) return true end) end }
    end
    NS.ContextMenu(button, out)
end

local function channelMenu(button)
    local d = Tab.Current()
    if not d then return end
    local out = { { value = "all", label = L["All watched channels"], radio = true,
        selected = function()
            local now = Tab.Current()
            return now ~= nil and now.item.channels == nil
        end,
        onClick = function() Tab.Do(function(now) Draft.FlipChannel(now, nil) return true end) end } }
    for _, key in ipairs(NS.Board.ChannelKeys(d.item.channels)) do
        out[#out + 1] = { value = key, label = NS.Board.ChannelNames({ key }), keepOpen = true,
            selected = function()
                local now = Tab.Current()
                for _, k in ipairs(now and now.item.channels or {}) do if k == key then return true end end
                return false
            end,
            onClick = function() Tab.Do(function(now) Draft.FlipChannel(now, key) return true end) end }
    end
    NS.ContextMenu(button, out)
end

-- The rules that use a list, by name.
local function usedBy(id)
    local out = {}
    for _, rule in ipairs(NS.Rules.All("rules")) do
        local cond, uses = rule.cond, false
        for _, row in ipairs(cond.any or {}) do
            for _, term in ipairs(row) do uses = uses or NS.RuleText.ListName(term) == id end
        end
        for _, term in ipairs(cond.none or {}) do uses = uses or NS.RuleText.ListName(term) == id end
        if uses then out[#out + 1] = rule.name end
    end
    return out
end

-- What a list is for besides the rules, when it holds the opening words of a side.
local OPENS = {
    [NS.Side.ALL.offer.list] = L["An ad with one of these words offers something, unless it has one of the wanted words too."],
    [NS.Side.ALL.want.list] = L["An ad with one of these words wants something, unless it has one of the offers words too."],
}

local function putGives(p, s, d)
    s.gap(12)
    if d.kind == "lists" then
        local rules = d.new and {} or usedBy(d.item.id)
        if not d.new and OPENS[d.item.id] then
            s.text(p.label2, OPENS[d.item.id])
            if #rules == 0 then return end
            s.gap(5)
        end
        return s.text(p.hint, #rules == 0 and L["No rule uses this list yet."] or L["Used by: %s"]:format(table.concat(rules, ", ")))
    end
    s.text(p.tagsLabel, L["Give it these tags"])
    s.gap(5)
    local w = s.w - 100
    p.tags:SetWidth(w)
    p.tags:SetTags(Draft.Tags(d.item), w)
    p.tagButton:ClearAllPoints()
    p.tagButton:SetPoint("TOPLEFT", p.body, "TOPLEFT", 0, -s.y)
    p.tagButton:Show()
    s.put(p.tags, math.max(UI.BUTTON_H, p.tags:GetHeight()), 96)
    s.gap(10)
    s.text(p.whereLabel, L["Where"])
    s.gap(5)
    p.where:SetWidth(math.min(s.w, 300))
    p.where.text:SetText(d.item.channels and NS.Board.ChannelNames(d.item.channels) or L["All watched channels"])
    s.put(p.where, UI.BUTTON_H)
end

-- ── the middle ──────────────────────────────────────────────────────────────────────────────

local function paintBody(p, d)
    for _, part in ipairs(p.parts) do part:Hide() end
    for _, r in pairs(p.rows) do r:Hide() end
    local s = stack(p)
    VIEWS[d.kind == "lists" and "list" or d.view](p, s, d)
    local note = Tab.Note()
    local problem = note or Draft.Problem(d)
    if problem then
        s.gap(8)
        local token = (note or d.err) and "sem.bad" or "sem.statusWarn"
        if p.problem.token ~= token then
            p.problem.token = token
            NS.Skin.Text(p.problem, token)
        end
        s.text(p.problem, d.err and L["%s Until then the rule works as before."]:format(problem) or problem)
    end
    putGives(p, s, d)
    p.body:SetHeight(s.y + PAD)
end

local function buildBody(p, f)
    p.scroll, p.body = UI.ScrollPane(f)
    p.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -HEAD_H)
    p.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -22, TESTER_H + FOOT_H)
    p.width, p.rows = 600, {}
    p.scroll:HookScript("OnSizeChanged", function(_, w)
        w = math.floor(w or 0)
        if w <= 0 or w == p.width then return end
        p.width = w
        Tab.Repaint()
    end)
    local body = p.body
    p.label, p.hint = UI.Label(body, "muted"), UI.Label(body, "muted", { wrap = true })
    p.problem = UI.Label(body, "sem.statusWarn", { wrap = true })
    p.tagsLabel, p.whereLabel = UI.Label(body, "muted"), UI.Label(body, "muted")
    local function typed(text) Tab.Do(function(d) Draft.Type(d, text) return true end) end
    p.textArea = UI.Area(body, { onType = typed, hint = L["{selling} / cheap + {summon} -lf"] })
    p.regexArea = UI.Area(body, { onType = typed, hint = L["\\b(wts|selling)\\b.*summon"] })
    NS.Skin.Font(p.regexArea.box, "mono")
    p.sideLabel, p.label2 = UI.Label(body, "muted"), UI.Label(body, "muted", { wrap = true })
    p.sideLabel:SetText(L["and it is"])
    p.side = UI.Choice(body, {
        { EITHER, L["Offer or wanted"], L["Both sides, and messages that show neither."] },
        { "offer", L["Only offers"], L["Only who has something to give: selling, a crafter looking for work, a group with room, a guild that recruits."] },
        { "want", L["Only wanted"], L["Only who is looking for it: buying, looking for a crafter, a group or a guild."] },
    }, 112, function(side) Tab.Do(function(d) Draft.SetSide(d, side ~= EITHER and side or nil) return true end) end)
    p.addRow = UI.Button(body, 110, L["+ and any of"], function() Tab.Do(function(d) Draft.AddRow(d) return true end) end,
        { tip = L["Another row of words. The message has to have one of each row."] })
    p.tagButton = UI.Button(body, 88, L["Tags"], tagMenu, { tip = L["Pick the tags this rule gives."] })
    p.tags = UI.Chips(body, { wrap = true, tip = L["Click to take it off."],
        onPick = function(id) Tab.Do(function(d) Draft.FlipTag(d, id) return true end) end })
    p.where = UI.Button(body, 200, "", channelMenu, { tip = L["The channels this rule looks at."] })
    p.parts = { p.label, p.label2, p.sideLabel, p.side, p.hint, p.problem, p.tagsLabel, p.whereLabel, p.textArea, p.regexArea, p.addRow, p.tagButton, p.tags, p.where }
end

-- ── the head ────────────────────────────────────────────────────────────────────────────────

-- The three views of a rule. Asking for the pattern of a rule of words makes one; it is not saved yet, and until then the
-- way back is open.
local function setView(view)
    Tab.Do(function(d)
        local isRegex = d.item.cond.regex ~= nil
        if view == "regex" and not isRegex then return Draft.ToRegex(d) end
        if view ~= "regex" and isRegex then
            local ok, err = Draft.ToWords(d)
            if not ok then return nil, err end
        end
        Draft.SetView(d, view)
        return true
    end)
end

local function buildHead(p, f)
    p.views = UI.Choice(f, {
        { "builder", L["Builder"], L["Click the rule together."] },
        { "text", L["Text"], L["The same rule as one line of text."] },
        { "regex", L["Regex"], L["A pattern, for what words cannot say. A rule of words is turned into one; after you save it there is no way back."] },
    }, 68, setView)
    p.views:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -6)
    p.on = UI.Button(f, 48, "", function()
        Tab.Do(function(d) return Draft.SetEnabled(d, d.item.enabled == false) end)
    end, { tip = L["Switch this rule on or off. That works at once."] })
    p.on:SetPoint("RIGHT", p.views, "LEFT", -8, 0)
    p.alert = UI.Button(f, 52, L["Alert"], function()
        local d = Tab.Current()
        NS.Judge.SetRuleAlert(d.item.id, not NS.Judge.RuleAlert(d.item.id))
        Tab.Repaint()
    end, { tip = L["Tell me about ads this rule matches. It works at once, for a rule that is saved."] })
    p.alert:SetPoint("RIGHT", p.on, "LEFT", -4, 0)
    p.name = UI.Edit(f, { hint = L["Name"], onType = function(text)
        Tab.Do(function(d)
            d.item[d.kind == "lists" and "id" or "name"] = text
            Draft.Touch(d)
            return true
        end)
    end })
    p.name:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -6)
    p.title = UI.Label(f, "heading", { font = "GameFontNormalLarge" })
    p.title:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -9)
    p.title:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -9)
end

local function paintHead(p, d)
    local isRule = d ~= nil and d.kind == "rules"
    p.views:SetShown(isRule)
    p.on:SetShown(isRule)
    p.alert:SetShown(isRule)
    -- a list goes by its name, so only a new one can be given one
    local named = d ~= nil and (isRule or d.new ~= nil)
    p.name:SetShown(named)
    p.title:SetShown(not named)
    if not isRule then
        if named then p.name:Fill(d.item.id) end
        p.name:SetPoint("RIGHT", p.views, "RIGHT", 0, 0)
        return
    end
    p.name:Fill(d.item.name)
    p.name:SetPoint("RIGHT", p.alert, "LEFT", -8, 0)
    p.views:Set(d.view)
    local on = d.item.enabled ~= false
    p.on.text:SetText(on and L["On"] or L["Off"])
    UI.SetOn(p.on, on)
    UI.Able(p.alert, not d.new)
    UI.SetOn(p.alert, not d.new and NS.Judge.RuleAlert(d.item.id))
end

-- ── the tester ──────────────────────────────────────────────────────────────────────────────

local function buildTester(p, f)
    local t = CreateFrame("Frame", nil, f)
    t:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, FOOT_H)
    t:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, FOOT_H)
    t:SetHeight(TESTER_H)
    p.tester = t
    local line = t:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPLEFT", t, "TOPLEFT", 0, 0)
    line:SetPoint("TOPRIGHT", t, "TOPRIGHT", 0, 0)
    line:SetHeight(NS.PixelSize(t, 1))
    NS.Skin.Divider(line)
    t.label = UI.Label(t, "muted")
    t.label:SetPoint("TOPLEFT", t, "TOPLEFT", 0, -8)
    t.label:SetText(L["Try a message"])
    t.box = UI.Edit(t, { raw = true, hint = L["Paste a message here, or press Test beside an ad on the board."], onType = Tab.SetMessage })
    t.box:SetPoint("TOPLEFT", t, "TOPLEFT", 0, -26)
    t.box:SetPoint("TOPRIGHT", t, "TOPRIGHT", 0, -26)
    t.lines = {}
    for i = 1, LINES do
        local text, chips = UI.Label(t, "body"), UI.Chips(t)
        chips:SetPoint("TOPRIGHT", t, "TOPRIGHT", 0, -54 - (i - 1) * (LINE_H + 2))
        chips:SetWidth(CHIPS_W)
        text:SetPoint("TOPLEFT", t, "TOPLEFT", 0, -56 - (i - 1) * (LINE_H + 2))
        text:SetPoint("RIGHT", chips, "LEFT", -8, 0)
        text.chips = chips
        t.lines[i] = text
    end
end

local NO_TAGS = {}

local function paintTester(p, d)
    local t = p.tester
    t.box:Fill(Tab.Message())
    local said = NS.Tester.Lines(NS.Tester.Explain(Tab.Message(), d and d.kind == "rules" and d.item or nil))
    if #said > LINES then
        said[LINES] = { text = L["and %d more"]:format(#said - LINES + 1), color = "muted" }
    end
    for i, text in ipairs(t.lines) do
        local line = said[i]
        text:SetText(line and line.text or "")
        if line and text.role ~= line.color then
            text.role = line.color
            NS.Skin.Text(text, line.color)
        end
        text.chips:SetTags(line and line.tags or NO_TAGS, CHIPS_W)
    end
end

-- ── the foot ────────────────────────────────────────────────────────────────────────────────

local function buildFoot(p, f)
    local x = 0
    local function button(width, words, fn, opts)
        local b = UI.Button(f, width, words, fn, opts)
        b:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", x, 6)
        x = x + width + 6
        return b
    end
    p.save = button(80, L["Save"], Tab.Save, { primary = true, tip = L["From then on chat is sorted by it."] })
    p.undo = button(110, L["Undo changes"], Tab.Undo, { tip = L["Back to how it was last saved."] })
    p.reset = UI.Button(f, 120, L["Reset to default"], Tab.Reset, { tip = L["Put it back to how it came with the addon."] })
    p.remove = UI.Button(f, 74, L["Remove"], Tab.Remove, { tip = L["Take it out of the list."] })
    p.remove:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 6)
    p.reset:SetPoint("RIGHT", p.remove, "LEFT", -6, 0)
end

local function paintFoot(p, d, gone)
    p.save:SetShown(d ~= nil)
    p.undo:SetShown(d ~= nil)
    if d then
        UI.Able(p.save, d.dirty and not d.err)
        UI.Able(p.undo, d.dirty)
        p.undo.text:SetText(d.new and L["Throw away"] or L["Undo changes"])
    end
    local item = d and not d.new and NS.Rules.Get(d.kind, d.item.id)
    p.remove:SetShown(item ~= nil and item ~= false)
    p.reset:SetShown(gone ~= nil or item and item.shipped and item.changed or false)
    p.reset.text:SetText(gone and L["Put it back"] or L["Reset to default"])
end

-- ── the page ────────────────────────────────────────────────────────────────────────────────

local function build(parent)
    local f = CreateFrame("Frame", nil, parent)
    local p = { frame = f }
    buildHead(p, f)
    buildBody(p, f)
    buildTester(p, f)
    buildFoot(p, f)
    p.none = UI.Label(f, "muted", { wrap = true, justify = "CENTER" })
    p.none:SetPoint("LEFT", p.scroll, "LEFT", 20, 0)
    p.none:SetPoint("RIGHT", p.scroll, "RIGHT", -20, 0)
    return p
end

local function paint(p)
    local d, gone = Tab.Current(), Tab.Removed()
    paintHead(p, d)
    p.title:SetText(d and Tab.NameOf(d.item) or gone and Tab.NameOf(gone) or "")
    p.scroll:SetShown(d ~= nil)
    p.none:SetShown(d == nil)
    if d then
        if p.shown ~= d.key then
            p.shown = d.key
            p.scroll:SetVerticalScroll(0)
        end
        paintBody(p, d)
    else
        p.none:SetText(gone and L["You removed this one. It came with the addon, so it can be put back."] or L["There is nothing here yet."])
    end
    paintTester(p, d)
    paintFoot(p, d, gone)
end

Tab.PAGES.edit = { build = build, paint = paint }
