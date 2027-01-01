local _, NS = ...
-- modules/TagsTab.lua — NS.TagsTab, the Tags tab: every tag with what chat does with its ads, its alert and how many there
-- are, and at the right the one that is open (modules/TagPane.lua). Under switches of their own the other addons that have
-- printed something, each with Hide or Show, and the languages (modules/LanguagePane.lua).
--
-- NOTHING IS A DRAFT here but a name that is not stored yet (modules/TagPane.lua): a press works at once. A tag by itself hides nothing.
--
-- WHEN IT DRAWS. When the player does something, and every few seconds while it is on the screen (modules/Tabs.lua), for
-- the numbers.
--
-- LOAD ORDER. After modules/Tabs.lua and core/ChatSorter.lua (NS.STAND_DOWN), both reached at FILE SCOPE.
local Tab = {}
NS.TagsTab = Tab

local L = NS.L
local UI = NS.UI

local EVERY_S = 2
local TOP, HEADER_H, ROW_H = 34, 22, 28          -- where the list's header begins, from the pane's top
local PANE_W, SPLIT = 226, 8
local PAD, GAP, BAR_W = 10, 8, 20                -- BAR_W: the list's scroll bar
local ADS_W, ALERT_W, CHAT_W, CHIPS_W = 52, 48, 72, 180
local ABOUT_H = 34

local kind = "tags"          -- or "addons", or "languages"
local open                   -- the id of the tag that is open, one that was removed as well
local note                   -- why the last press did nothing
local tags, addons = {}, {}  -- what is listed: { tag, removed }, and NS.AddonLines.List()
local counts = {}
local pane

NS.World.HoldPage(function(to)
    local was = { kind = kind, open = open, note = note }
    to = to or { kind = "tags" }
    kind, open, note = to.kind, to.open, to.note
    return was
end)

-- The four settings a tag can have, and the two an addon can.
local TAG_CHAT = {
    { "show", L["Show"], L["Chat shows these ads as always, and the board lists them too."] },
    { "once", L["Show once"], L["Chat shows an ad once, and again after it has been quiet for half an hour."] },
    { "hide", L["Hide"], L["Out of chat, and on the board. When an ad has other tags, the most visible setting counts."] },
    { "block", L["Block"], L["Out of chat whatever its other tags say. On the board only when you click this tag."] },
}
local ADDON_CHAT = {
    { "show", L["Show"], L["What this addon prints stays in chat, unless a tag on Block has it."] },
    { "hide", L["Hide"], L["Its lines go by their tags, so most are on the board only. Answers to a command you typed always stay in chat."] },
}

-- ── what is listed and open ─────────────────────────────────────────────────────────────────

local function listTags()
    local n = 0
    local function add(tag, removed)
        n = n + 1
        local entry = tags[n] or {}
        tags[n], entry.tag, entry.removed = entry, tag, removed
    end
    for _, tag in ipairs(NS.Rules.All("tags")) do add(tag, false) end
    for _, tag in ipairs(NS.Rules.Removed("tags")) do add(tag, true) end
    for i = n + 1, #tags do tags[i] = nil end
end

--- The tag that is open and whether it was removed; nil when there is none.
function Tab.Current()
    for _, entry in ipairs(tags) do
        if entry.tag.id == open then return entry.tag, entry.removed end
    end
end

--- Its id.
function Tab.OpenId() return open end
--- Why the last press did nothing, in words, or nil.
function Tab.Note() return note end
function Tab.Kind() return kind end

-- ── drawing ─────────────────────────────────────────────────────────────────────────────────

local function paintRow(row)
    if row.id then UI.ListRow(row, row.index % 2 == 1, kind == "tags" and row.id == open) end
end

-- The parts at a row's right end, from the right: its number, then what `cells` holds.
local function lay(row, cells)
    row.ads = UI.Label(row, "muted", { justify = "RIGHT" })
    row.ads:SetPoint("RIGHT", row, "RIGHT", -PAD, 0)
    row.ads:SetWidth(ADS_W)
    local x = PAD + ADS_W + GAP
    for _, cell in ipairs(cells) do
        cell:SetPoint("RIGHT", row, "RIGHT", -x, 0)
        x = x + cell:GetWidth() + GAP
    end
end

local function alertTip(b)
    if not b:IsEnabled() then return L["Rules for other addons give this tag, and what other addons print raises no alert."] end
    return L["Tell me about ads with this tag: a gold dot on the minimap button and a message on the screen."]
end

local function createTag(row)
    row.ids = {}
    row.alert = UI.Button(row, ALERT_W, "", function() Tab.FlipAlert(row.id) end, { tip = alertTip })
    row.alert:SetMotionScriptsWhileDisabled(true)      -- grayed out, it says why
    row.chat = UI.Choice(row, TAG_CHAT, CHAT_W, function(chat) Tab.SetChat(row.id, chat) end)
    lay(row, { row.alert, row.chat })
    row.chips = UI.Chips(row)
    row.chips:SetPoint("LEFT", row, "LEFT", PAD, 0)
    row.chips:SetPoint("RIGHT", row.chat, "LEFT", -GAP, 0)
    row.chips:SetClipsChildren(true)      -- a name may be long
    row.name = UI.Label(row, "muted")
    row.name:SetPoint("LEFT", row, "LEFT", PAD, 0)
    row.name:SetPoint("RIGHT", row, "RIGHT", -PAD, 0)
    row:SetScript("OnClick", function(self) if self.id then Tab.Open(self.id) end end)
    UI.HotRow(row, paintRow)
end

local function bindTag(row, index)
    local entry = tags[index]
    row.id, row.index = entry and entry.tag.id, index
    if not entry then return end
    local tag, there = entry.tag, not entry.removed
    row.chips:SetShown(there)
    row.chat:SetShown(there)
    row.alert:SetShown(there)
    row.ads:SetShown(there)
    row.name:SetShown(not there)
    if there then
        row.ids[1] = tag.id
        row.chips:SetTags(row.ids, CHIPS_W)
        row.chat:Set(NS.Judge.TagChat(tag.id))
        local can = not NS.Judge.OnlyAddons(tag.id)
        local alert = can and NS.Judge.TagAlert(tag.id)
        row.alert.text:SetText(alert and L["On"] or L["Off"])
        UI.SetOn(row.alert, alert)
        UI.Able(row.alert, can)
        row.ads:SetText(tostring(counts[tag.id] or 0))
    elseif row.removed ~= tag.name then
        row.removed = tag.name
        row.name:SetText(L["%s (removed)"]:format(tag.name))
    end
    paintRow(row)
end

local function createAddon(row)
    row.chat = UI.Choice(row, ADDON_CHAT, CHAT_W, function(chat) Tab.SetAddonChat(row.id, chat) end)
    lay(row, { row.chat })
    row.name = UI.Label(row, "body")
    row.name:SetPoint("LEFT", row, "LEFT", PAD, 0)
    row.name:SetPoint("RIGHT", row.chat, "LEFT", -GAP, 0)
    UI.HotRow(row, paintRow)
end

local function bindAddon(row, index)
    local addon = addons[index]
    row.id, row.index = addon and addon.name, index
    if not addon then return end
    row.name:SetText(addon.name)
    row.chat:Set(addon.chat)
    row.ads:SetText(tostring(addon.rows))
    paintRow(row)
end

-- What Hide and Show do at the moment, and whether that is less than they say.
local function aboutAddons()
    local chat = NS.Judge.TagChat("addons")
    if not chat then
        return L["The Addons tag was removed. What other addons print stays in chat and is not listed, unless a rule gives it another tag. Put the tag back to change that."], true
    end
    if chat == "show" then
        return L["The Addons tag is set to Show, so these lines stay in chat unless a tag on Block has them. Set it to Hide to choose for each addon."], true
    end
    return L["The rules for other addons decide what stays in chat. An addon set to Show keeps its lines there, unless a tag on Block has them."], false
end

-- Write the sentence over a list, `p.about`, in the color of a warning or not.
local function sayAbout(p, text, warn)
    p.about:SetText(text)
    if p.aboutWarns ~= warn then
        p.aboutWarns = warn
        NS.Skin.Text(p.about, warn and "sem.statusWarn" or "muted")
    end
end

local function paintAddons()
    addons = NS.AddonLines.List()
    if pane.addons then pane.addons:SetCount(#addons) end
    sayAbout(pane, aboutAddons())
    pane.none:SetShown(#addons == 0 or pane.addons == nil)
end

local function paintTags()
    counts = NS.Store.TagCounts()
    listTags()
    if not Tab.Current() then open = tags[1] and tags[1].tag.id or nil end
    if pane.tags then pane.tags:SetCount(#tags) end
    Tab.PANE.paint(pane.edit)
end

local function newPage(p)
    local page = CreateFrame("Frame", nil, p)
    page:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -TOP)
    page:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 0)
    return page
end

-- Made when it is first looked at, so that the tab's opening does not pay for it.
local function paintLanguages()
    if not pane.languages then
        pane.languagePage = newPage(pane)
        pane.languages = Tab.LANGUAGES.build(pane.languagePage)
    end
    Tab.LANGUAGES.paint(pane.languages)
end

local function paint()
    local isTags = kind == "tags"
    pane.kinds:Set(kind)
    pane.new:SetShown(isTags)
    pane.tagPage:SetShown(isTags)
    pane.addonPage:SetShown(kind == "addons")
    if pane.languagePage then pane.languagePage:SetShown(kind == "languages") end
    if isTags then paintTags() elseif kind == "addons" then paintAddons() else paintLanguages() end
end

--- Draw the tab again if it is on the screen.
function Tab.Repaint()
    if pane and NS.Tabs.OnScreen("tags") then NS.Tabs.Paint() end
end

-- ── what the player does ────────────────────────────────────────────────────────────────────

--- Show why something was not done, or nil for nothing.
function Tab.Say(text)
    note = text
    Tab.Repaint()
end

--- "tags", "addons" for what other addons print, or "languages" for the language filter.
function Tab.SetKind(to)
    NS.CloseMenu()
    kind = to
    Tab.Say(nil)
end

function Tab.Open(id)
    NS.CloseMenu()
    open = id
    Tab.Say(nil)
end

function Tab.SetChat(id, chat)
    NS.Judge.SetTagChat(id, chat)
    Tab.Repaint()
end

function Tab.FlipAlert(id)
    NS.Judge.SetTagAlert(id, not NS.Judge.TagAlert(id))
    Tab.Repaint()
end

function Tab.SetAddonChat(name, chat)
    NS.AddonLines.SetChat(name, chat)
    Tab.Repaint()
end

-- The tag of this name, another one than `id`, or nil.
local function named(name, id)
    for _, tag in ipairs(NS.Rules.All("tags")) do
        if tag.id ~= id and tag.name:lower() == name:lower() then return tag end
    end
end

--- Whether another tag than `id` has this name.
function Tab.IsTaken(name, id) return named(name, id) ~= nil end

--- Put "+ New tag" under a menu's tags. It asks for a name, makes the tag at once and calls `fn(id)`; a name that is taken
--- answers the tag that has it. Answers `rows`.
function Tab.AddNewRow(rows, fn)
    rows[#rows + 1] = { divider = true }
    rows[#rows + 1] = { value = "newtag", label = L["+ New tag"], onClick = function()
        UI.AskName(L["Name the new tag. Its color and what chat does with its ads are on the Tags tab."], function(name)
            local tag = named(name)
            local id = tag and tag.id or NS.Rules.Save("tags", { name = name })
            if id then fn(id) end
        end)
    end }
    return rows
end

--- Make a tag and open it, ready to be named.
function Tab.New()
    NS.CloseMenu()
    local name, n = L["New tag"], 1
    while Tab.IsTaken(name) do
        n = n + 1
        name = L["New tag %d"]:format(n)
    end
    open = NS.Rules.Save("tags", { name = name })
    Tab.Say(nil)
    if not Tab.Current() then return end
    if pane.tags then pane.tags:ScrollTo(#NS.Rules.All("tags")) end
    local box = pane.edit.name
    if not box then return end
    box:SetFocus()
    box:HighlightText()
end

-- ── the tab ─────────────────────────────────────────────────────────────────────────────────

-- The words over the columns; `cells` = { { words, width } } from the right, as in lay.
local function buildHeader(parent, first, cells)
    local head = CreateFrame("Frame", nil, parent)
    head:SetHeight(HEADER_H)
    local texts, x = {}, PAD
    local function word(text, justify)
        local fs = head:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetWordWrap(false)
        fs:SetJustifyH(justify)
        fs:SetText(text)
        texts[#texts + 1] = fs
        return fs
    end
    for i, cell in ipairs(cells) do
        local fs = word(cell[1], i == 1 and "RIGHT" or "LEFT")
        fs:SetPoint("RIGHT", head, "RIGHT", -x, 0)
        fs:SetWidth(cell[2])
        x = x + cell[2] + GAP
    end
    word(first, "LEFT"):SetPoint("LEFT", head, "LEFT", PAD, 0)
    NS.Skin.SortHeaderBar(head, { texts = texts, arrows = {} })
    return head
end

-- A header and the list under it, filling `host` from `top` down.
local function buildList(host, top, head, opts)
    head:SetPoint("TOPLEFT", host, "TOPLEFT", 0, -top)
    head:SetPoint("TOPRIGHT", host, "TOPRIGHT", -BAR_W, -top)
    local body = CreateFrame("Frame", nil, host)
    body:SetPoint("TOPLEFT", host, "TOPLEFT", 0, -top - HEADER_H)
    body:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", 0, 0)
    return NS.MakeList(body, opts), body
end

-- The sentence at a page's top.
local function buildAbout(page)
    local about = UI.Label(page, "muted", { wrap = true })
    about:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, -2)
    about:SetPoint("TOPRIGHT", page, "TOPRIGHT", -PAD, -2)
    about:SetHeight(ABOUT_H)
    about:SetJustifyV("TOP")
    return about
end

--- What modules/LanguagePane.lua builds its page from, so that it looks as the other two.
Tab.PARTS = { buildHeader = buildHeader, lay = lay, buildAbout = buildAbout, sayAbout = sayAbout,
    PAD = PAD, ROW_H = ROW_H, HEADER_H = HEADER_H, ABOUT_H = ABOUT_H, ADS_W = ADS_W, SWITCH_W = ALERT_W }

local function middle(host, words)
    local fs = UI.Label(host, "muted", { font = "GameFontHighlight", justify = "CENTER", wrap = true })
    fs:SetPoint("LEFT", host, "LEFT", 20, 0)
    fs:SetPoint("RIGHT", host, "RIGHT", -20, 0)
    fs:SetText(words)
    return fs
end

local function buildTags(p)
    local page = newPage(p)
    p.tagPage = page
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -PANE_W - SPLIT, 0)
    local head = buildHeader(left, L["Tag"], { { L["Ads now"], ADS_W }, { L["Alert"], ALERT_W }, { L["In chat"], #TAG_CHAT * CHAT_W } })
    local host
    p.tags, host = buildList(left, 0, head, { rowHeight = ROW_H, create = createTag, bind = bindTag })
    if not p.tags then middle(host, L["%s, so the tags cannot be listed."]:format(NS.LIBKA0S_MISSING)) end
    local line = page:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPRIGHT", page, "TOPRIGHT", -PANE_W - SPLIT / 2, 0)
    line:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -PANE_W - SPLIT / 2, 0)
    line:SetWidth(NS.PixelSize(page, 1))
    NS.Skin.Divider(line)
    local right = CreateFrame("Frame", nil, page)
    right:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    right:SetWidth(PANE_W)
    p.edit = Tab.PANE.build(right)
end

local function buildAddons(p)
    local page = newPage(p)
    p.addonPage = page
    p.about = buildAbout(page)
    local head = buildHeader(page, L["Addon"], { { L["On board"], ADS_W }, { L["In chat"], #ADDON_CHAT * CHAT_W } })
    local host
    p.addons, host = buildList(page, ABOUT_H + 4, head, { rowHeight = ROW_H, create = createAddon, bind = bindAddon })
    p.none = middle(host, p.addons and L["No other addon has printed anything yet."]
        or L["%s, so the addons cannot be listed."]:format(NS.LIBKA0S_MISSING))
end

local function build(p)
    pane = p
    p.kinds = UI.Choice(p, {
        { "tags", L["Tags"], L["What chat does with each kind of ad."] },
        { "addons", L["Other addons"], L["What your other addons print, one by one."] },
        { "languages", L["Languages"], L["Messages in Cyrillic, Chinese, Korean or Japanese letters."] },
    }, 110, Tab.SetKind)
    p.kinds:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -6)
    p.new = UI.Button(p, 90, L["+ New tag"], function() Tab.New() end,
        { tip = L["Make a tag. Then let a rule give it, on the Rules tab."] })
    p.new:SetPoint("LEFT", p.kinds, "RIGHT", 8, 0)
    buildTags(p)
    buildAddons(p)
end

local function footer()
    if kind == "addons" then
        return #addons == 1 and L["1 addon"] or L["%d addons"]:format(#addons), ""
    end
    if kind == "languages" then return L["Click a setting to change it"], L["These settings go with your profile."] end
    return L["Click a setting to change it"], L["Settings and alerts are for this profile. The tags are for all your characters."]
end

NS.Tabs.Register("tags", {
    label = L["Tags"], tip = L["What chat does with each kind of ad, and with what other addons print."],
    build = build, paint = paint, footer = footer, every = EVERY_S,
})
