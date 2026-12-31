local _, NS = ...
-- modules/RuleEditor.lua — the right side of the Rules tab: the rule that is open as a sentence, from the words it looks for
-- to the tag it gives, or as text or a pattern, or the word list that is open; and under a rule one box to try a message. It
-- draws the draft that is open and hands every change to it (modules/RuleDraft.lua). What is rarely needed is under More
-- (modules/RuleMenu.lua); what the tester says is modules/Tester.lua's.
--
-- THE HEIGHT. The sentence takes what it needs and scrolls when that is more than there is, so Save, Undo and the tester
-- stand right under a short one and at the foot of a long one.
--
-- LOAD ORDER. After modules/RulesTab.lua and modules/RuleMenu.lua, which it reads at FILE SCOPE.

local Tab, Draft, Menu, UI = NS.RulesTab, NS.Draft, NS.RuleMenu, NS.UI
local L = NS.L

local HEAD_H, FOOT_H = 40, 40
local TRY_H, LINES, LINE_H, CHIPS_W = 64, 5, 22, 190
local CAPTION_W, ROW_GAP, AREA_H = 120, 10, 66
local DROP_W, CHANGE_W = 20, 84

-- Lay parts under one another in the scrolling middle.
local function stack(p)
    local s = { y = 0, w = math.max(200, p.width - 4) }
    function s.put(frame, h, x)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", p.body, "TOPLEFT", x or 0, -s.y)
        frame:Show()
        s.y = s.y + h
    end
    function s.text(fs, words, x)
        fs:SetWidth(s.w - (x or 0))
        fs:SetText(words)
        s.put(fs, math.max(14, math.ceil(fs:GetStringHeight())), x)
    end
    -- the words a part of the sentence begins with, beside what comes next
    function s.caption(fs, words)
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", p.body, "TOPLEFT", 0, -s.y - 5)
        fs:SetText(words)
        fs:Show()
    end
    function s.gap(h) s.y = s.y + h end
    return s
end

-- ── the condition ───────────────────────────────────────────────────────────────────────────

-- One row of words: `row` is its number, "none", or "list" for a list's own words.
local function makeWordRow(p, row)
    local r = CreateFrame("Frame", nil, p.body)
    r.caption = UI.Label(r, "heading")
    r.caption:SetPoint("TOPLEFT", r, "TOPLEFT", 0, -5)
    r.words = UI.Words(r, {
        onAdd = function(text) Tab.Do(function(d) Draft.AddWord(d, row, text) return true end) end,
        onRemove = function(i) Tab.Do(function(d) Draft.RemoveWord(d, row, i) return true end) end,
    })
    if type(row) == "number" and row > 1 then
        r.drop = UI.CloseMark(r, DROP_W, UI.BUTTON_H, function() Tab.Do(function(d) Draft.RemoveRow(d, row) return true end) end,
            L["Take this row out."])
        r.drop:SetPoint("TOPRIGHT", r, "TOPRIGHT", 0, 0)
    end
    return r
end

-- With no word at all a rule for addons takes every line, which its first row says.
local function hintFor(d, row)
    return row == 1 and d.item.source and Draft.IsEmpty(d) and L["Any words"] or L["+ word"]
end

local function putWords(p, s, row, d, caption)
    local r = p.rows[row] or makeWordRow(p, row)
    p.rows[row] = r
    local x = caption and CAPTION_W or 0
    r.caption:SetText(caption or "")
    r.words.add.hint:SetText(hintFor(d, row))
    r.words:ClearAllPoints()
    r.words:SetPoint("TOPLEFT", r, "TOPLEFT", x, 0)
    local h = r.words:SetWords(Draft.Row(d, row), s.w - x - (r.drop and DROP_W + 6 or 0))
    r:SetSize(s.w, h)
    s.put(r, h)
    s.gap(ROW_GAP)
end

local function putArea(p, s, d, area, caption, hint)
    s.caption(p.areaLabel, caption)
    area:SetSize(s.w - CAPTION_W, AREA_H)
    area.box:Fill(Draft.Text(d))
    s.put(area, AREA_H, CAPTION_W)
    s.gap(4)
    s.text(p.hint, hint, CAPTION_W)
    s.gap(ROW_GAP)
end

-- What stands for a rule that asks for neither side, and for one that looks at what players say.
local EITHER, PLAYERS = "either", "players"

-- Whose lines the rule looks at, and for other addons' which ones.
local function putSource(p, s, d)
    s.caption(p.lookLabel, L["Look at"])
    p.look:Set(d.item.source or PLAYERS)
    s.put(p.look, UI.BUTTON_H, CAPTION_W)
    s.gap(ROW_GAP)
    if not d.item.source then return end
    local addons = d.item.addons or {}
    s.caption(p.fromLabel, L["from"])
    p.from.add.text:SetText(#addons == 0 and L["Any addon"] or L["+ addon"])
    s.put(p.from, p.from:SetWords(addons, s.w - CAPTION_W), CAPTION_W)
    s.gap(ROW_GAP)
end

-- Only what players say has a side.
local function putSide(p, s, d)
    if d.item.source then return end
    s.caption(p.sideLabel, L["and it is"])
    p.side:Set(d.item.cond.side or EITHER)
    s.put(p.side, UI.BUTTON_H, CAPTION_W)
    s.gap(ROW_GAP)
end

local VIEWS = {}

function VIEWS.builder(p, s, d)
    for i = 1, Draft.Rows(d) do putWords(p, s, i, d, Menu.CaptionOf(d, i)) end
    putWords(p, s, "none", d, Menu.CaptionOf(d, "none"))
    putSide(p, s, d)
end

function VIEWS.text(p, s, d)
    if d.item.source then
        return putArea(p, s, d, p.textArea, L["and says"],
            L["/ means or, + means and, - means not, {name} is a ready-made list, {price} is any price, \"two words\" stay together. With nothing here it takes every line."])
    end
    putArea(p, s, d, p.textArea, L["If it says"],
        L["/ means or, + means and, - means not, {name} is a ready-made list, {price} is any price, \"two words\" stay together. =offer or =wanted at the end asks for one side."])
end

function VIEWS.regex(p, s, d)
    putArea(p, s, d, p.regexArea, d.item.source and L["and matches"] or L["If it matches"],
        L["It looks at the message in small letters, without punctuation. Works with ( | ) [ ] ? * + \\b \\d and more. A pattern that takes too long is stopped and marked."])
    putWords(p, s, "none", d, Menu.CaptionOf(d, "none"))
    putSide(p, s, d)
end

-- ── what a rule gives ───────────────────────────────────────────────────────────────────────

-- The button follows the last tag, or stands at the right end when they take more than one line.
local function putTags(p, s, d)
    s.caption(p.tagsLabel, L["then tag it"])
    local tags, w = Draft.Tags(d.item), s.w - CAPTION_W - CHANGE_W - 6
    p.tags:SetWidth(w)
    local n, x = p.tags:SetTags(tags, w), 0
    for i = 1, n do x = x + p.tags.shown[i]:GetWidth() + 4 end
    p.tagButton.text:SetText(n > 0 and L["Change"] or L["Pick a tag"])
    p.tagButton:ClearAllPoints()
    p.tagButton:SetPoint("TOPLEFT", p.body, "TOPLEFT", CAPTION_W + math.min(x, w) + (n > 0 and 2 or 0), -s.y)
    p.tagButton:Show()
    s.gap(2)
    s.put(p.tags, math.max(UI.BUTTON_H - 2, p.tags:GetHeight()), CAPTION_W)
    s.gap(ROW_GAP)
end

local function putWhere(p, s, d)
    if not d.item.channels then return end
    s.caption(p.whereLabel, L["but only in"])
    p.where:SetWidth(math.min(s.w - CAPTION_W, 300))
    p.where.text:SetText(NS.Board.ChannelNames(d.item.channels))
    s.put(p.where, UI.BUTTON_H, CAPTION_W)
    s.gap(ROW_GAP)
end

-- ── a word list ─────────────────────────────────────────────────────────────────────────────

-- The rules that use a list, by name.
local function usedBy(id)
    local out = {}
    if NS.Rules.MeansPrice(id) then return out end      -- an old list of that name, which no rule reads
    for _, rule in ipairs(NS.Rules.All("rules")) do
        local cond, uses = rule.cond, false
        for _, row in ipairs(cond.any or {}) do
            for _, term in ipairs(row) do uses = uses or Menu.Names(term, id) end
        end
        for _, term in ipairs(cond.none or {}) do uses = uses or Menu.Names(term, id) end
        if uses then out[#out + 1] = rule.name end
    end
    return out
end

-- What a list is for besides the rules, when it tells the side of an ad.
local OPENS = {
    [NS.Side.ALL.offer.list] = L["An ad with one of these words offers something, unless it has one of the wanted words too."],
    [NS.Side.ALL.want.list] = L["An ad with one of these words wants something, unless it has one of the offers words too."],
    ["offer hints"] = L["An ad that shows no side otherwise offers something when it has one of these."],
    ["wanted hints"] = L["An ad that shows no side otherwise wants something when it has one of these."],
}

local function putList(p, s, d)
    s.text(p.label, L["The words and phrases in this list"])
    s.gap(5)
    putWords(p, s, "list", d)
    local rules = d.new and {} or usedBy(d.item.id)
    if d.item.first then
        s.text(p.opens, L["These count only at the beginning of a message."])
        s.gap(5)
    end
    if not d.new and OPENS[d.item.id] then
        s.text(p.opens, OPENS[d.item.id])
        s.gap(5)
        if #rules == 0 then return end
    end
    s.text(p.hint, #rules == 0 and L["No rule uses this list yet."] or L["Used by: %s"]:format(table.concat(rules, ", ")))
    s.gap(ROW_GAP)
end

-- ── the middle ──────────────────────────────────────────────────────────────────────────────

local function putProblem(p, s, d)
    local note = Tab.Note()
    local problem = note or Draft.Problem(d)
    if not problem then return end
    local token = (note or d.err) and "sem.bad" or "sem.statusWarn"
    if p.problem.token ~= token then
        p.problem.token = token
        NS.Skin.Text(p.problem, token)
    end
    s.text(p.problem, d.err and L["%s Until then the rule works as before."]:format(problem) or problem)
    s.gap(4)
end

-- For a rule that was made from a message or an addon's line: the rules that catch that as it is, while the rule still looks at
-- lines of its kind.
local function putCaught(p, s, d)
    local from = d.from
    if not from or Tab.Message() ~= from.raw or (from.addon ~= nil) ~= (d.item.source ~= nil) then return end
    local names = NS.Tester.CaughtBy(from.raw, from.channel, from.addon)
    if #names == 0 then return end
    s.text(p.caught, L["This message is already caught by: %s."]:format(table.concat(names, ", ")))
    s.gap(4)
end

-- How much of the middle can be seen.
local function fit(p)
    local room = math.max(60, (p.frame:GetHeight() or 0) - HEAD_H - FOOT_H - (p.tryH or 0))
    p.scroll:SetHeight(math.min(p.need or 60, room))
end

local function paintBody(p, d)
    for _, part in ipairs(p.parts) do part:Hide() end
    for _, r in pairs(p.rows) do r:Hide() end
    local s = stack(p)
    if d.kind == "lists" then
        putList(p, s, d)
    else
        putSource(p, s, d)
        VIEWS[d.view](p, s, d)
        putTags(p, s, d)
        putWhere(p, s, d)
    end
    putCaught(p, s, d)
    putProblem(p, s, d)
    p.need = math.ceil(s.y)
    p.body:SetHeight(p.need)
end

local function buildBody(p, f)
    p.scroll, p.body = UI.ScrollPane(f)
    p.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -HEAD_H)
    p.scroll:SetPoint("TOPRIGHT", f, "TOPRIGHT", -22, -HEAD_H)
    p.width, p.rows = 600, {}
    p.scroll:HookScript("OnSizeChanged", function(_, w)
        w = math.floor(w or 0)
        if w <= 0 or w == p.width then return end
        p.width = w
        Tab.Repaint()
    end)
    f:SetScript("OnSizeChanged", function() fit(p) end)
    local body = p.body
    p.label, p.opens, p.hint = UI.Label(body, "muted"), UI.Label(body, "muted", { wrap = true }), UI.Label(body, "muted", { wrap = true })
    p.problem = UI.Label(body, "sem.statusWarn", { wrap = true })
    p.caught = UI.Label(body, "body", { wrap = true })
    p.areaLabel, p.sideLabel, p.tagsLabel, p.whereLabel = UI.Label(body, "heading"), UI.Label(body, "heading"), UI.Label(body, "heading"), UI.Label(body, "heading")
    p.lookLabel, p.fromLabel = UI.Label(body, "heading"), UI.Label(body, "heading")
    p.look = UI.Choice(body, {
        { PLAYERS, L["Players"], L["What players say in the channels you watch."] },
        { "addon", L["Other addons"], L["What your other addons print in chat."] },
    }, 112, function(source) Tab.Do(function(d) Draft.SetSource(d, source ~= PLAYERS and source or nil) return true end) end)
    p.from = UI.Words(body, { menu = Menu.OpenAddons, tip = L["Pick the addons this rule looks at."],
        onRemove = function(i) Tab.Do(function(d) Draft.FlipAddon(d, d.item.addons[i]) return true end) end })
    local function typed(text) Tab.Do(function(d) Draft.Type(d, text) return true end) end
    p.textArea = UI.Area(body, { onType = typed, hint = L["{selling} / cheap + {summon} -lf"] })
    p.regexArea = UI.Area(body, { onType = typed, hint = L["\\b(wts|selling)\\b.*summon"] })
    NS.Skin.Font(p.regexArea.box, "mono")
    p.side = UI.Choice(body, {
        { EITHER, L["Offer or wanted"], L["Both sides, and messages that show neither."] },
        { "offer", L["Only offers"], L["Only who has something to give: selling, a crafter looking for work, a group with room, a guild that recruits."] },
        { "want", L["Only wanted"], L["Only who is looking for it: buying, looking for a crafter, a group or a guild."] },
    }, 112, function(side) Tab.Do(function(d) Draft.SetSide(d, side ~= EITHER and side or nil) return true end) end)
    p.tagButton = UI.Button(body, CHANGE_W, "", Menu.OpenTags, { tip = L["Pick the tags this rule gives."] })
    p.tags = UI.Chips(body, { wrap = true, tip = L["Click to take it off."],
        onPick = function(id) Tab.Do(function(d) Draft.FlipTag(d, id) return true end) end })
    p.where = UI.Button(body, 200, "", Menu.OpenChannels, { tip = L["The channels this rule looks at."] })
    p.parts = { p.label, p.opens, p.hint, p.problem, p.caught, p.areaLabel, p.sideLabel, p.tagsLabel, p.whereLabel, p.textArea, p.regexArea,
        p.side, p.tagButton, p.tags, p.where, p.lookLabel, p.look, p.fromLabel, p.from }
end

-- ── the head ────────────────────────────────────────────────────────────────────────────────

local function buildHead(p, f)
    p.more = UI.Button(f, 76, L["More"], Menu.Open, { tip = L["Everything else you can do here."] })
    p.more:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -6)
    p.more.text:SetPoint("RIGHT", p.more, "RIGHT", -16, 0)
    local arrow = p.more:CreateTexture(nil, "OVERLAY")
    arrow:SetSize(8, 8)
    arrow:SetPoint("RIGHT", p.more, "RIGHT", -8, 0)
    arrow:SetTexture(NS.Icon("chevron-down"))
    NS.Skin.Mark(arrow)
    p.name = UI.Edit(f, { hint = L["Name"], onType = function(text)
        Tab.Do(function(d)
            d.item[d.kind == "lists" and "id" or "name"] = text
            Draft.Touch(d)
            return true
        end)
    end })
    p.name:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -6)
    p.name:SetPoint("RIGHT", p.more, "LEFT", -8, 0)
    p.title = UI.Label(f, "heading", { font = "GameFontNormalLarge" })
    p.title:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -9)
    p.title:SetPoint("RIGHT", p.more, "LEFT", -8, 0)
end

-- A name is only a box while it is being given: a new one's, or a rule's after Rename. A saved list goes by its name.
local function paintHead(p, d, gone)
    local naming = d ~= nil and (d.new ~= nil or d.naming == true)
    p.name:SetShown(naming)
    p.title:SetShown(not naming)
    if naming then p.name:Fill(d.kind == "lists" and d.item.id or d.item.name) end
    p.title:SetText(d and Tab.NameOf(d.item) or gone and Tab.NameOf(gone) or "")
end

-- ── the tester ──────────────────────────────────────────────────────────────────────────────

local function buildTester(p, f)
    local t = CreateFrame("Frame", nil, f)
    t:SetPoint("TOPLEFT", p.scroll, "BOTTOMLEFT", 0, -FOOT_H)
    t:SetPoint("TOPRIGHT", p.scroll, "BOTTOMRIGHT", 22, -FOOT_H)      -- as wide as the page, the scroll bar's place too
    t:SetHeight(TRY_H)
    p.tester = t
    local line = t:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPLEFT", t, "TOPLEFT", 0, 0)
    line:SetPoint("TOPRIGHT", t, "TOPRIGHT", 0, 0)
    line:SetHeight(NS.PixelSize(t, 1))
    NS.Skin.Divider(line)
    t.box = UI.Edit(t, { raw = true, hint = L["Paste a message to try this rule"], onType = Tab.SetMessage })
    t.box:SetPoint("TOPLEFT", t, "TOPLEFT", 0, -10)
    t.box:SetPoint("TOPRIGHT", t, "TOPRIGHT", 0, -10)
    t.all = UI.Button(t, 150, "", function() Tab.SetShowAll(not Tab.ShowsAll()) end,
        { tip = L["What chat does with this message, and every rule that matches it, with the words that did it."] })
    t.all:SetPoint("TOPRIGHT", t, "TOPRIGHT", 0, -38)
    t.answer = UI.Label(t, "muted")
    t.answer:SetPoint("LEFT", t, "TOPLEFT", 0, -49)
    t.answer:SetPoint("RIGHT", t.all, "LEFT", -8, 0)
    t.lines = {}
    for i = 1, LINES do
        local text, chips = UI.Label(t, "body"), UI.Chips(t)
        chips:SetPoint("TOPRIGHT", t, "TOPRIGHT", 0, -TRY_H - 2 - (i - 1) * LINE_H)
        chips:SetWidth(CHIPS_W)
        text:SetPoint("TOPLEFT", t, "TOPLEFT", 0, -TRY_H - 4 - (i - 1) * LINE_H)
        text:SetPoint("RIGHT", chips, "LEFT", -8, 0)
        text.chips = chips
        t.lines[i] = text
    end
end

local function say(fs, words, color)
    fs:SetText(words)
    if fs.role == color then return end
    fs.role = color
    NS.Skin.Text(fs, color)
end

local NONE = {}

-- What every rule makes of it, as far as there are lines.
local function paintLines(t, found)
    local said = found and NS.Tester.Lines(found) or NONE
    if #said > LINES then
        said[LINES] = { text = L["and %d more"]:format(#said - LINES + 1), color = "muted" }
    end
    for i, text in ipairs(t.lines) do
        local line = said[i] or NONE
        say(text, line.text or "", line.color or "muted")
        text.chips:SetTags(line.tags or NONE, CHIPS_W)
    end
end

local function paintTester(p, d)
    local t = p.tester
    local isRule = d ~= nil and d.kind == "rules"
    t:SetShown(isRule)
    p.tryH = 0
    if not isRule then return end
    local message, addon = Tab.Message()
    t.box:Fill(message)
    t.box.hint:SetText(d.item.source and L["Paste a line to try this rule"] or L["Paste a message to try this rule"])
    local found = NS.Tester.Explain(message, d.item, addon)
    local words, color = NS.Tester.Verdict(found, d.item)
    say(t.answer, words or "", color or "muted")
    local all = words ~= nil and Tab.ShowsAll()
    t.all:SetShown(words ~= nil)
    t.all.text:SetText(all and L["Only this rule"] or L["What all rules say"])
    paintLines(t, all and found or nil)
    p.tryH = TRY_H + (all and LINES * LINE_H or 0)
    t:SetHeight(p.tryH)
end

-- ── the foot ────────────────────────────────────────────────────────────────────────────────

local function buildFoot(p, f)
    p.save = UI.Button(f, 80, L["Save"], Tab.Save, { primary = true, tip = L["From then on chat is sorted by it."] })
    p.save:SetPoint("TOPLEFT", p.scroll, "BOTTOMLEFT", 0, -6)
    p.undo = UI.Button(f, 90, "", Tab.Undo, { tip = function()
        local d = Tab.Current()
        return d and d.new and L["It was never saved, so it is gone then."] or L["Back to how it was last saved."]
    end })
    p.undo:SetPoint("LEFT", p.save, "RIGHT", 6, 0)
end

local function paintFoot(p, d)
    local changed = d ~= nil and d.dirty == true
    p.save:SetShown(changed)
    p.undo:SetShown(changed)
    if not changed then return end
    UI.Able(p.save, not d.err)
    p.undo.text:SetText(d.new and L["Throw away"] or L["Undo"])
end

-- ── the page ────────────────────────────────────────────────────────────────────────────────

local function build(parent)
    local f = CreateFrame("Frame", nil, parent)
    local p = { frame = f }
    buildHead(p, f)
    buildBody(p, f)
    buildTester(p, f)
    buildFoot(p, f)
    p.none = UI.Label(f, "muted", { wrap = true })
    p.none:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -HEAD_H)
    p.none:SetPoint("TOPRIGHT", f, "TOPRIGHT", -22, -HEAD_H)
    p.putBack = UI.Button(f, 110, L["Put it back"], function() Tab.PutBack(Tab.Removed().id) end, { tip = L["Put it back to how it came with the addon."] })
    p.putBack:SetPoint("TOPLEFT", p.none, "BOTTOMLEFT", 0, -ROW_GAP)
    return p
end

local function paint(p)
    local d, gone = Tab.Current(), Tab.Removed()
    paintHead(p, d, gone)
    p.scroll:SetShown(d ~= nil)
    p.none:SetShown(d == nil)
    p.putBack:SetShown(d == nil and gone ~= nil)
    if d then
        if p.shown ~= d.key then
            p.shown = d.key
            p.scroll:SetVerticalScroll(0)
            -- the boxes serve every rule, and a word that was typed and not added belongs to the one that was open
            for _, r in pairs(p.rows) do r.words.add:Fill("") end
        end
        paintBody(p, d)
    else
        p.none:SetText(gone and L["You removed this one. It came with the addon, so it can be put back."] or L["There is nothing here yet."])
    end
    paintTester(p, d)
    paintFoot(p, d)
    fit(p)
end

Tab.PAGES.edit = { build = build, paint = paint }
