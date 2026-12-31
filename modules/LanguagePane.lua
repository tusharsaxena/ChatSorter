local _, NS = ...
-- modules/LanguagePane.lua — the Languages view of the Tags tab: the scripts the language filter looks for, each with a
-- switch and how many ads on the board are in it, and the share of a message's letters it asks for.
--
-- WHERE A CHANGE GOES. Through the schema's one writer (NS.SetByPath), whose reaction draws the window. In a demo it goes
-- to the made-up world's copy, which is what the filter reads then (core/World.lua) and what is never saved.
--
-- LOAD ORDER. After modules/TagsTab.lua, which it registers into and whose parts it reads, at FILE SCOPE.

local Tab, UI = NS.TagsTab, NS.UI
local L = NS.L
local PARTS = Tab.PARTS

local LOW, HIGH, STEP = 10, 100, 5          -- percent
local SLIDER_W, SLIDER_H, THUMB_W = 200, 16, 8
local SHARE_H = 34
local NAME_W = 90
local KNOB = "Interface\\Buttons\\WHITE8X8"

-- What is worth saying beside a script's name.
local MORE = { cyrillic = L["Russian, Ukrainian and others"] }

local function conf() return NS.World.Db().profile.languages end

local function save(part, value)
    if NS.World.Kind() then
        conf()[part] = value
        Tab.Repaint()
    else
        NS.SetByPath("languages." .. part, value)
    end
end

local function toPercent(share) return math.floor(share * 100 + 0.5) end

-- ── drawing ─────────────────────────────────────────────────────────────────────────────────

local function paintRow(row) UI.ListRow(row, row.index % 2 == 0, false) end

-- What the filter does at the moment, and whether that is nothing.
local function about(now)
    local tag = NS.Rules.Get("tags", NS.Judge.LANGUAGE_TAG)
    if not tag then
        return L["The tag Other languages was removed, so this check is off. Put the tag back to use it."], true
    end
    for _, key in ipairs(NS.Script.KEYS) do
        if now[key] then
            return L["A message mostly in one of these scripts gets the tag %s. What chat does with it is set beside that tag."]:format(tag.name), false
        end
    end
    return L["Every script is off, so no message gets the tag %s."]:format(tag.name), true
end

local function paint(p)
    local now, counts = conf(), NS.Store.ScriptCounts()
    PARTS.sayAbout(p, about(now))
    local percent = toPercent(now.share)
    p.percent:SetText(L["%d%%"]:format(percent))
    p.drawing = true
    p.slider:SetValue(percent)
    p.drawing = false
    for _, row in ipairs(p.rows) do
        row.switch.text:SetText(now[row.key] and L["On"] or L["Off"])
        UI.SetOn(row.switch, now[row.key])
        row.ads:SetText(tostring(counts[row.key] or 0))
        paintRow(row)
    end
end

-- ── building ────────────────────────────────────────────────────────────────────────────────

local function buildSlider(p, parent)
    local slider = CreateFrame("Slider", nil, parent)
    slider:SetSize(SLIDER_W, SLIDER_H)
    slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(LOW, HIGH)
    slider:SetValueStep(STEP)
    slider:SetObeyStepOnDrag(true)
    local thumb = slider:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(KNOB)
    thumb:SetSize(THUMB_W, SLIDER_H)
    slider:SetThumbTexture(thumb)
    NS.Skin.Slider(slider, { thumb = thumb })
    -- the client tells of a value a draw puts in as well, moved to the nearest step
    slider:SetScript("OnValueChanged", function(_, value)
        if p.drawing then return end
        local percent = math.floor(value / STEP + 0.5) * STEP
        if percent ~= toPercent(conf().share) then save("share", percent / 100) end
    end)
    NS.Tip.Attach(slider, L["How many of a message's letters have to be in the scripts that are on. At 100% one word in Latin letters keeps it from getting the tag."], "chrome")
    return slider
end

local function buildRow(page, key, index, y)
    local row = CreateFrame("Button", nil, page)
    row:SetHeight(PARTS.ROW_H)
    row:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -y)
    row:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, -y)
    row.key, row.index = key, index
    local name = NS.Script.NAMES[key]
    row.switch = UI.Button(row, PARTS.SWITCH_W, "", function() save(key, not conf()[key]) end,
        { tip = L["Gives messages in %s letters the tag Other languages."]:format(name) })
    PARTS.lay(row, { row.switch })
    row.name = UI.Label(row, "body")
    row.name:SetPoint("LEFT", row, "LEFT", PARTS.PAD, 0)
    row.name:SetWidth(NAME_W)
    row.name:SetText(name)
    row.more = UI.Label(row, "muted")
    row.more:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
    row.more:SetPoint("RIGHT", row.switch, "LEFT", -8, 0)
    row.more:SetText(MORE[key] or "")
    UI.HotRow(row, paintRow)
    return row
end

local function build(page)
    local p = { rows = {} }
    p.about = PARTS.buildAbout(page)
    local y = PARTS.ABOUT_H
    local words = UI.Label(page, "body")
    words:SetPoint("LEFT", page, "TOPLEFT", PARTS.PAD, -y - SHARE_H / 2)
    words:SetText(L["Tag it when at least this much is in them"])
    p.slider = buildSlider(p, page)
    p.slider:SetPoint("LEFT", words, "RIGHT", 24, 0)
    p.percent = UI.Label(page, "text.accent")
    p.percent:SetPoint("LEFT", p.slider, "RIGHT", 12, 0)
    y = y + SHARE_H + 4
    local head = PARTS.buildHeader(page, L["Script"], { { L["Ads now"], PARTS.ADS_W }, { L["Tag it"], PARTS.SWITCH_W } })
    head:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -y)
    head:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, -y)
    y = y + PARTS.HEADER_H
    for i, key in ipairs(NS.Script.KEYS) do
        p.rows[i] = buildRow(page, key, i, y)
        y = y + PARTS.ROW_H
    end
    return p
end

Tab.LANGUAGES = { build = build, paint = paint }
