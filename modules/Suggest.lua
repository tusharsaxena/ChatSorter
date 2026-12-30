local _, NS = ...
-- modules/Suggest.lua — NS.Suggest, the Rules tab's suggestions page: what learning found (modules/Learn.lua), one card
-- each, with what the rule would look for, the tag it would give and a few of the messages. Nothing becomes a rule before
-- the player presses for it. A second view lists what was answered with "never", to be taken off again.
--
-- WHEN IT DRAWS. As the Rules tab does (modules/RulesTab.lua). What learning finds by itself waits while the mouse is on
-- the cards, so that no button moves away under it.
--
-- LOAD ORDER. After modules/RulesTab.lua, which it registers into at FILE SCOPE.
local Suggest = {}
NS.Suggest = Suggest

local Tab, UI, Draft = NS.RulesTab, NS.UI, NS.Draft
local L = NS.L

local HEAD_H, PAD, CARD_GAP = 72, 10, 8
local BOX_H, BOX_PAD, BOX_GAP = 20, 7, 6
local ROW_H, ALLOW_W = 42, 100

local view = "open"
local never = {}          -- what the never view lists, newest first
local editing = {}        -- a suggestion's id -> the key of its draft

NS.World.HoldPage(function(to)
    local was = { view = view, editing = editing }
    to = to or { view = "open", editing = {} }
    view, editing = to.view, to.editing
    return was
end)

-- The draft of a suggestion that is being edited, or nil.
local function draftKey(id)
    local key = editing[id]
    if key and not Draft.Get(key) then editing[id], key = nil, nil end
    return key
end

-- ── what the player does ────────────────────────────────────────────────────────────────────

--- Make it a rule as it is.
function Suggest.Add(s)
    local id, err = NS.Learn.Accept(s.id)
    Tab.Say(id and L["%s is one of your rules now."]:format(s.name) or err)
end

--- Open it as a rule to change. It becomes a rule when the player saves it there.
function Suggest.Edit(s)
    local key = draftKey(s.id)
    if key then return Tab.OpenDraft(key) end
    editing[s.id] = Tab.EditNew("rules", { name = s.name, cond = s.cond, tags = { s.tag }, newTag = s.newTag },
        function(item) return NS.Learn.Accept(s.id, item) end)
end

--- Put it away: until it keeps coming again, or for good.
function Suggest.PutAway(s, forever)
    NS.Learn.Dismiss(s.id, forever)
    Tab.Say((forever and L["%s will not be suggested again, unless you allow it under Never."]
        or L["%s is put away. It comes back if it keeps coming."]):format(s.name))
end

--- Take one off the never list.
function Suggest.Allow(s)
    NS.Learn.Allow(s.id)
    Tab.Say(L["%s can be suggested again."]:format(s.name))
end

--- "open" for the suggestions or "never" for what is not suggested any more.
function Suggest.SetView(to)
    view = to
    Tab.Say(nil)
end

-- ── a card ──────────────────────────────────────────────────────────────────────────────────

local function boxTip(box) return box.cut and box.text:GetText() or nil end

local function makeBox(card)
    local box = CreateFrame("Frame", nil, card, "BackdropTemplate")
    box:SetHeight(BOX_H)
    NS.Skin.Card(box)
    box.text = UI.Label(box, "body")
    box.text:SetPoint("LEFT", box, "LEFT", BOX_PAD, 0)
    box.text:SetPoint("RIGHT", box, "RIGHT", -BOX_PAD, 0)
    -- the word in front of it: "+" between two boxes
    box.plus = UI.Label(card, "muted")
    box.plus:SetText("+")
    NS.Tip.Attach(box, boxTip, "chrome")
    return box
end

local function makeCard(p, i)
    local card = CreateFrame("Frame", nil, p.body, "BackdropTemplate")
    NS.Skin.Inset(card)
    card.name, card.count = UI.Label(card, "heading", { font = "GameFontNormal" }), UI.Label(card, "muted")
    card.name:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -PAD)
    card.count:SetPoint("LEFT", card.name, "RIGHT", 8, 0)
    card.boxes, card.lines = {}, {}
    card.gives = UI.Label(card, "muted")
    card.gives:SetText(L["gives"])
    card.side = UI.Label(card, "body")
    card.tag = UI.Chips(card)
    card.warning = UI.Label(card, "sem.statusWarn", { wrap = true })
    local x = PAD
    local function button(width, words, fn, opts)
        local b = UI.Button(card, width, words, function() if card.item then fn(card.item) end end, opts)
        b:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", x, PAD)
        x = x + width + 5
        return b
    end
    card.add = button(80, L["Add rule"], Suggest.Add, { primary = true, tip = L["Make it a rule of yours. The messages of this kind from this session go to the board."] })
    card.edit = button(100, "", Suggest.Edit, { tip = L["Open it as a rule that you can change. It does nothing until you save it."] })
    card.later = button(72, L["Not now"], function(s) Suggest.PutAway(s, false) end, { tip = L["Put it away. It comes back if it keeps coming."] })
    card.never = button(60, L["Never"], function(s) Suggest.PutAway(s, true) end, { tip = L["Never suggest it again. You can take that back under Never."] })
    p.cards[i] = card
    return card
end

local function countText(s)
    local said = s.caught == 1 and L["1 message"] or L["%d messages"]:format(s.caught)
    -- counted before a login, when who said them is not known any more
    if not s.players or s.players == 0 then return said end
    return s.players == 1 and L["%s from 1 player"]:format(said) or L["%s from %d players"]:format(said, s.players)
end

-- The rule in boxes, one for each row of words, and the tag, over as many lines as they take. Answers the height.
local function putRule(card, s, top, width)
    local x, y = 0, 0
    local function place(frame, w, drop)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", card, "TOPLEFT", PAD + x, -top - y - (drop or 0))
        x = x + w + BOX_GAP
    end
    -- begins a new line when a word and what follows it have no room
    local function lead(label, w)
        local own = math.ceil(label:GetUnboundedStringWidth())
        if x > 0 and x + own + BOX_GAP + w > width then x, y = 0, y + BOX_H + BOX_GAP end
        place(label, own, 4)
    end
    for i, group in ipairs(s.cond.any) do
        local box = card.boxes[i] or makeBox(card)
        card.boxes[i] = box
        box.text:SetText(table.concat(group, " / "))
        local full = math.ceil(box.text:GetUnboundedStringWidth()) + 2 * BOX_PAD + 2
        local w = math.min(full, width - 30)
        box.cut = w < full
        box:SetWidth(w)
        box.plus:SetShown(i > 1)
        if i > 1 then lead(box.plus, w) end
        place(box, w)
        box:Show()
    end
    for i = #s.cond.any + 1, #card.boxes do
        card.boxes[i]:Hide()
        card.boxes[i].plus:Hide()
    end
    local side = NS.Side.ALL[s.cond.side]
    card.side:SetShown(side ~= nil)
    if side then
        card.side:SetText(side.only)
        lead(card.side, 0)
    end
    card.tag:SetTags({ s.tag or Draft.NewTag(s.newTag) }, width)
    local chip = card.tag.shown[1]
    local w = chip and chip:GetWidth() or 0
    card.tag:SetWidth(math.max(1, w))
    lead(card.gives, w)
    place(card.tag, w, 1)
    return y + BOX_H
end

local function fillCard(card, s, width)
    local inner = width - 2 * PAD
    local y = PAD
    local function put(fs, words)
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y)
        fs:SetWidth(inner)
        fs:SetText(words)
        fs:Show()
        y = y + math.max(14, math.ceil(fs:GetStringHeight()))
    end
    card.item = s
    card.name:SetText(s.name)
    card.count:SetText(countText(s))
    y = y + 22
    y = y + putRule(card, s, y, inner) + 6
    for i = 1, math.max(#s.examples, #card.lines) do
        local line, raw = card.lines[i] or UI.Label(card, "muted", { wrap = true }), s.examples[i]
        card.lines[i] = line
        if raw then put(line, L["\226\128\156%s\226\128\157"]:format(NS.Clean.Shown(raw))) else line:Hide() end
    end
    card.warning:SetShown(s.alsoCatches > 0)
    if s.alsoCatches > 0 then
        y = y + 4
        put(card.warning, s.alsoCatches == 1 and L["Would also catch 1 ordinary message. Edit it first."]
            or L["Would also catch %d ordinary messages. Edit it first."]:format(s.alsoCatches))
    end
    -- while it is being edited, only the edited one can become the rule
    local edited = draftKey(s.id) ~= nil
    UI.Able(card.add, not edited)
    card.edit.text:SetText(edited and L["Go on editing"] or L["Edit first"])
    card:SetSize(width, y + 8 + UI.BUTTON_H + PAD)
    card:Show()
    return card:GetHeight()
end

local function paintCards(p)
    local all, y = NS.Learn.Suggestions(), 0
    local width = math.max(300, p.width - 4)
    for i, s in ipairs(all) do
        local card = p.cards[i] or makeCard(p, i)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", p.body, "TOPLEFT", 0, -y)
        y = y + fillCard(card, s, width) + CARD_GAP
    end
    for i = #all + 1, #p.cards do
        p.cards[i].item = nil
        p.cards[i]:Hide()
    end
    p.body:SetHeight(math.max(1, y))
    return #all
end

-- ── never ───────────────────────────────────────────────────────────────────────────────────

local function paintRow(row)
    if row.item then UI.ListRow(row, row.index % 2 == 1, false) end
end

local function createRow(row)
    row.allow = UI.Button(row, ALLOW_W, L["Allow again"], function() if row.item then Suggest.Allow(row.item) end end,
        { tip = L["Take it off this list. It is suggested again if it keeps coming."] })
    row.allow:SetPoint("RIGHT", row, "RIGHT", -PAD, 0)
    row.name, row.words = UI.Label(row, "heading"), UI.Label(row, "muted")
    row.name:SetPoint("TOPLEFT", row, "TOPLEFT", PAD, -5)
    row.name:SetPoint("RIGHT", row.allow, "LEFT", -8, 0)
    row.words:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", PAD, 5)
    row.words:SetPoint("RIGHT", row.allow, "LEFT", -8, 0)
    UI.HotRow(row, paintRow)
end

local function bindRow(row, index)
    local s = never[index]
    row.item, row.index = s, index
    if not s then return end
    row.name:SetText(s.name)
    row.words:SetText(NS.RuleText.Format(s.cond))
    paintRow(row)
end

local function paintNever(p)
    local all = NS.Learn.Never()
    never = {}
    for i = #all, 1, -1 do never[#never + 1] = all[i] end
    if p.list then p.list:SetCount(#never) end
    return #never
end

-- ── the page ────────────────────────────────────────────────────────────────────────────────

local function build(parent)
    local f = CreateFrame("Frame", nil, parent)
    local p = { frame = f, cards = {}, width = 600 }
    p.title = UI.Label(f, "heading", { font = "GameFontNormalLarge" })
    p.title:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -9)
    p.title:SetText(L["Suggestions"])
    p.views = UI.Choice(f, {
        { "open", L["Suggested"], L["What keeps coming and has no rule yet."] },
        { "never", L["Never"], L["What you do not want to be suggested again."] },
    }, 90, Suggest.SetView)
    p.views:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -6)
    p.words = UI.Label(f, "muted", { wrap = true })
    p.words:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -36)
    p.words:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -36)
    p.scroll, p.body = UI.ScrollPane(f)
    p.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -HEAD_H)
    p.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -22, 6)
    p.scroll:HookScript("OnSizeChanged", function(_, w)
        w = math.floor(w or 0)
        if w <= 0 or w == p.width then return end
        p.width = w
        Tab.Repaint()
    end)
    p.host = CreateFrame("Frame", nil, f)
    p.host:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -HEAD_H)
    p.host:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 6)
    p.list = NS.MakeList(p.host, { rowHeight = ROW_H, create = createRow, bind = bindRow })
    p.none = UI.Label(f, "muted", { font = "GameFontHighlight", justify = "CENTER", wrap = true })
    p.none:SetPoint("LEFT", f, "LEFT", 20, 0)
    p.none:SetPoint("RIGHT", f, "RIGHT", -20, 0)
    return p
end

-- What stands in place of an empty view.
local function emptyText(p)
    if view == "never" then
        return p.list and L["Nothing here. What you answer with Never is kept on this list, so that you can change your mind."]
            or L["%s, so this list cannot be shown."]:format(NS.LIBKA0S_MISSING)
    end
    return NS.Learn.IsOn() and L["Nothing to suggest right now. New ones appear here as chat goes by."]
        or L["Learning is switched off, so nothing is suggested."]
end

local function paint(p)
    local isNever = view == "never"
    p.views:Set(view)
    p.words:SetText(Tab.Note() or (isNever and L["These are not suggested any more."]
        or L["When the same kind of message keeps coming and no rule covers it, a suggestion waits here. Nothing is added or hidden until you say so."]))
    p.scroll:SetShown(not isNever)
    p.host:SetShown(isNever)
    local n
    if isNever then n = paintNever(p) else n = paintCards(p) end
    local none = n == 0 or (isNever and not p.list)
    p.none:SetShown(none)
    if none then p.none:SetText(emptyText(p)) end
    if not isNever then NS.Notify.Seen("suggestion") end
end

local SOURCES = { "trade", "services", "lfg", "general", "say", "yell" }

local function footer()
    local watch, keys = NS.db.profile.watch, {}
    for _, key in ipairs(SOURCES) do if watch[key] then keys[#keys + 1] = key end end
    for key, on in pairs(watch) do
        if on and not watch.custom and key:sub(1, 1) == "#" then keys[#keys + 1] = key end
    end
    local from = NS.Board.ChannelNames(keys)
    if watch.custom then from = from .. (from ~= "" and ", " or "") .. L["player channels"] end
    return from ~= "" and L["Learning from: %s"]:format(from) or L["No public chat is watched, so there is nothing to learn from."],
        NS.Learn.IsOn() and L["Learning: on"] or L["Learning: off"]
end

Tab.PAGES.suggest = {
    build = build, paint = paint, footer = footer,
    isHeld = function(p) return view == "open" and p.scroll:IsMouseOver() == true end,
}
