-- tests/test_settings.lua — the settings of the Chat and Notifications pages and of General's Ads tab: that each
-- one does what it says at once, which of them are shared by every profile, and the commands beside them. Every line,
-- name and channel here is made up.
local T = _G.CS_TEST
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse
local Chat = dofile("tests/chat_client.lua")

local ZONES = { general = { 1, "General - Sampletown" }, trade = { 2, "Trade - Sampletown" }, lfg = { 26, "LookingForGroup" },
                services = { 42, "Trade (Services) - Sampletown" }, custom = { 0, "SampleRoom" } }
local EVENTS = { say = "CHAT_MSG_SAY", yell = "CHAT_MSG_YELL", guild = "CHAT_MSG_GUILD", party = "CHAT_MSG_PARTY",
                 raid = "CHAT_MSG_RAID", system = "CHAT_MSG_SYSTEM" }

-- An enabled addon with one rule for the word "sampleware". `w.hidden(where, text, guid)` says a line and answers whether
-- chat hides it, `w.reads(where)` whether an ad said there is filed.
local function fresh(opts)
    local w = { at = 1000000, line = 0, friends = {}, guild = {}, group = {} }
    local iNS, m = T.newAddon({ mock = function(m)
        Chat.install(m)
        m.GetServerTime = function() return w.at end
        m.GetTime = function() return w.at end
        local create = m.CreateFrame
        m.CreateFrame = function(...)
            local f = create(...)
            rawset(f, "SetScale", function(self, s) self.__scaled = s end)
            rawset(f, "SetSize", function(self, width) self.__wide = width end)
            return f
        end
        m.UnitGUID = function() return "Player-1-00000001" end
        m.C_FriendList = { IsFriend = function(guid) return w.friends[guid] == true end }
        m.IsGuildMember = function(guid) return w.guild[guid] == true end
        m.IsGUIDInGroup = function(guid) return w.group[guid] == true end
        m.__popups = {}
        m.StaticPopup_Show = function(name, text, _, data) m.__popups[#m.__popups + 1] = { name = name, text = text, data = data } end
    end })
    local S = iNS.SHIPPED
    S.shared, S.forever, S.retail = {
        tags = { { id = "ware", name = "Ware", color = "f0a940", order = 1, chat = "hide" } }, lists = {},
        rules = { { id = "ware", name = "Ware rule", when = "sampleware", tags = { "ware" } } },
    }, {}, {}
    if opts and opts.filter then S.shared.tags[2] = { id = "languages", name = "Other languages", color = "8fa3b8", order = 2, chat = "block" } end
    iNS.addon:OnInitialize()
    iNS.db.profile.skin.pickerSeen = true
    iNS.db.global.welcomed = true
    iNS.addon:OnEnable()
    iNS.Float.Sync()      -- what the frame after the login does
    function w.hidden(where, text, guid, name)
        w.line = w.line + 1
        local event, zone = EVENTS[where] or "CHAT_MSG_CHANNEL", ZONES[where] or { 0, "" }
        local args = { text, name or "Mocka-Samplerealm", "", "", "", "", zone[1], 1, zone[2], 0, w.line, guid or "Player-1-0000000A", 0, false }
        m.__fire(event, unpack(args, 1, 14))
        local filter = m.__filters[event]
        return filter ~= nil and filter(m.DEFAULT_CHAT_FRAME, event, unpack(args, 1, 14)) == true
    end
    function w.reads(where)
        local before = 0
        for _, row in ipairs(iNS.Store.Query()) do before = before + row.count end
        w.hidden(where, "sampleware here")
        local after = 0
        for _, row in ipairs(iNS.Store.Query()) do after = after + row.count end
        return after > before
    end
    return iNS, w, m
end

local function set(iNS, path, value) assertEqual(iNS.SetByPath(path, value), true, path) end
local function said(m) return table.concat(m.__printed(), "\n") end

-- The page's ctx, on show with a tab open.
local function showPage(iNS, key, tab)
    local ctx = iNS.Helpers.__panelFor(key)
    ctx.panel:Show()
    ctx.panel:__fire("OnShow")
    if tab then
        for _, b in ipairs(ctx.__tabLayout.buttons) do
            if ctx.activeTab ~= tab then b:__fire("OnClick") end
        end
        assertEqual(ctx.activeTab, tab)
    end
    return ctx
end
-- Every widget on a page, whatever it sits in, that `wanted` answers true for.
local function find(ctx, wanted)
    local out = {}
    local function walk(w)
        for _, child in ipairs(w.children or {}) do
            if wanted(child) then out[#out + 1] = child end
            walk(child)
        end
    end
    walk(ctx.scroll)
    return out
end
local function labeled(ctx, label)
    return find(ctx, function(w) return w.labelText == label or w.text == label end)[1]
end
local function words(ctx)
    local out = {}
    local said_ = find(ctx, function(x) return type(x.text) == "string" end)
    for _, w in ipairs(said_) do out[#out + 1] = w.text end
    return table.concat(out, "\n")
end

-- ── every setting does something ────────────────────────────────────────────────────────────

-- path -> a value other than the default, and what is different then; `before` sets the scene.
local function reads(where) return function(_, w) return w.reads(where) and "read" or "not read" end end
local function known(list)
    return function(_, w)
        w[list]["Player-1-0000000A"] = true
        return w.hidden("trade", "sampleware " .. list) and "hidden" or "shown"
    end
end
local function limit(key) return function(iNS) return iNS.Learn.Limits()[key] end end
local function raises(kind)
    return function(iNS) return iNS.Notify.Raise(kind, { key = tostring({}), text = "Sample" }) end
end
local function color(kind) return function(iNS) return (iNS.Notify.Color(kind)) end end

-- Whether the language filter takes a line out of chat.
local function filtered(text)
    return function(_, w) return w.hidden("general", text) and "hidden" or "shown" end
end

-- How many entries the menu of a name in chat gets from us.
local function menuEntries(iNS)
    local n = 0
    local function add() n = n + 1 end
    iNS.ChatMenu.OnMenu(nil, { CreateDivider = add, CreateTitle = add, CreateButton = add }, { chatType = "SAY", chatTarget = "Mocka Sampler" })
    return n
end

-- The floating buttons: what each setting of theirs changes, all for the one frame it is for.
local function floats(key, read)
    return function(iNS, w)
        if key == "ticker" then set(iNS, "float.join", false) end      -- joined, the ring's settings hold for it
        if not iNS.Float.Config(key).on then set(iNS, "float." .. key .. ".on", true) end
        return read(iNS.Float.Frame(key), iNS, w)
    end
end
local function shown(key) return function(iNS) return iNS.Float.IsShown(key) end end
local function shownApart(key)
    return function(iNS)
        set(iNS, "float.join", false)
        return iNS.Float.IsShown(key)
    end
end
local function scaled(f) return f.__scaled end
local function resting(f) return f.fader:RestingAlpha() end
local function dragged(f)
    f:GetScript("OnDragStart")(f)
    return f.moving == true
end
local function faded(f, _, w)
    w.at = w.at + 40
    w.m.__fireTimers()
    return resting(f) < 1
end
local function inCombat(f, iNS, w)
    w.m.__fire("PLAYER_REGEN_DISABLED")
    return iNS.Float.IsShown(f.key)
end
local function inInstance(f, iNS, w)
    w.m.IsInInstance = function() return true end
    w.m.__fire("PLAYER_ENTERING_WORLD")
    return iNS.Float.IsShown(f.key)
end
local function ad(w, text, name)
    w.hidden("trade", text or "sampleware", nil, name)
    w.m.__fireTimers()
end
-- Eight tags of the player's own, and an ad of all of them.
local function manyTags(iNS, w)
    local ids = {}
    for i = 1, 8 do ids[i] = iNS.Rules.Save("tags", { name = "Sample " .. i }) end
    iNS.Rules.Save("rules", { name = "Sample rule", tags = ids, cond = iNS.RuleText.Parse("moongem") })
    ad(w, "moongem")
end
-- What the broker's title says, without its colors.
local function title(iNS, w)
    w.at = w.at + 1
    w.m.__fireTimers()
    return (iNS.Broker.Object().text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
-- How many tags and ads its list has.
local function listed(iNS, w)
    for i = 1, 12 do ad(w, "sampleware " .. ("x"):rep(i * 9), "Mock" .. i) end
    iNS.Broker.Object().OnEnter(w.m.CreateFrame("Button"))
    local list, n = iNS.FreshList.Frame(), 0
    for _, line in ipairs(list.lines) do if line:IsShown() then n = n + 1 end end
    return #list.chips.shown .. " " .. n
end
local function each(key)
    return {
        on = { key == "stack", shownApart(key), key ~= "stack", key == "stack" },
        scale = { 1.5, floats(key, scaled), 1, 1.5 },
        opacity = { 0.5, floats(key, resting), 1, 0.5 },
        lock = { true, floats(key, dragged), true, false },
        fade = { false, floats(key, faded), true, false },
        hideCombat = { true, floats(key, inCombat), true, false },
        hideInstance = { false, floats(key, inInstance), false, true },
    }
end

local EFFECTS = {
    chatMenu = { false, menuEntries, 3, 0 },
    ["languages.cyrillic"] = { false, filtered("продам ткань"), "hidden", "shown" },
    ["languages.chinese"] = { false, filtered("出售布料"), "hidden", "shown" },
    ["languages.korean"] = { false, filtered("옷감 팝니다"), "hidden", "shown" },
    ["languages.japanese"] = { false, filtered("布を売ります"), "hidden", "shown" },
    ["languages.share"] = { 1, filtered("продам ткань cheap"), "hidden", "shown" },
    paused = { true, function(_, w) return w.hidden("trade", "sampleware") and "hidden" or "shown" end, "hidden", "shown" },
    ["global.keep"] = { 10800, function(iNS, w)
        w.hidden("trade", "sampleware")
        w.at = w.at + 7200
        iNS.Store.Prune(w.at)
        return #iNS.Store.Query()
    end, 0, 1 },
    ["watch.trade"] = { false, reads("trade"), "read", "not read" },
    ["watch.services"] = { false, reads("services"), "read", "not read" },
    ["watch.lfg"] = { false, reads("lfg"), "read", "not read" },
    ["watch.general"] = { false, reads("general"), "read", "not read" },
    ["watch.custom"] = { false, reads("custom"), "read", "not read" },
    ["watch.say"] = { false, reads("say"), "read", "not read" },
    ["watch.yell"] = { false, reads("yell"), "read", "not read" },
    ["watch.guild"] = { true, reads("guild"), "not read", "read" },
    ["watch.party"] = { true, reads("party"), "not read", "read" },
    ["watch.raid"] = { true, reads("raid"), "not read", "read" },
    ["watch.system"] = { true, reads("system"), "not read", "read" },
    ["watch.channels"] = { { sampleroom = false }, reads("custom"), "read", "not read" },
    ["neverHide.friend"] = { false, known("friends"), "shown", "hidden" },
    ["neverHide.guild"] = { false, known("guild"), "shown", "hidden" },
    ["neverHide.group"] = { false, known("group"), "shown", "hidden" },
    ["global.learn.on"] = { false, function(iNS) return iNS.Learn.IsOn() end, true, false },
    ["global.learn.adRepeats"] = { 9, limit("adRepeats"), 4, 9 },
    ["global.learn.adWithin"] = { 600, limit("adWithin"), 3600, 600 },
    ["global.learn.phraseMessages"] = { 9, limit("phraseMessages"), 5, 9 },
    ["global.learn.phrasePlayers"] = { 2, limit("phrasePlayers"), 3, 2 },
    ["global.learn.phraseWithin"] = { 3600, limit("phraseWithin"), 86400, 3600 },
    ["notify.warning"] = { false, raises("warning"), true, false },
    ["notify.wanted"] = { false, raises("wanted"), true, false },
    ["notify.addon"] = { false, raises("addon"), true, false },
    ["notify.suggestion"] = { false, raises("suggestion"), true, false },
    ["notify.warningColor"] = { { 0.5, 0, 0, 1 }, color("warning"), 0.90, 0.5 },
    ["notify.wantedColor"] = { { 0.5, 0, 0, 1 }, color("wanted"), 0.94, 0.5 },
    ["notify.addonColor"] = { { 0.5, 0, 0, 1 }, color("addon"), 0.25, 0.5 },
    ["notify.suggestionColor"] = { { 0.5, 0, 0, 1 }, color("suggestion"), 0.25, 0.5 },
    ["float.dots"] = { false, floats("ring", function(f, iNS)
        iNS.Notify.Raise("warning", { key = "sample", text = "Sample" })
        iNS.Notify.Sync()
        return f.dots.warning ~= nil and f.dots.warning:IsShown() == true
    end), true, false },
    ["float.join"] = { false, shown("ticker"), false, true },      -- joined, it is there with an ad only
    ["float.skip"] = { { ware = true }, function(iNS, w) ad(w) return iNS.Fresh.Count() end, 1, 0 },
    ["float.ring.number"] = { false, floats("ring", function(f, _, w) ad(w) return f.number:IsShown() == true end), true, false },
    ["float.ring.wave"] = { false, floats("ring", function(_, _, w)
        local n = 0
        w.m.__onWave = function() n = n + 1 end
        ad(w)
        return n
    end), 2, 1 },      -- the ticker has one of its own
    ["float.ring.peek"] = { 5, floats("ring", function(f, iNS, w)
        for i = 1, 12 do ad(w, "sampleware " .. ("x"):rep(i * 9), "Mock" .. i) end
        f:GetScript("OnEnter")(f)
        return #iNS.FreshList.Frame().lines
    end), 10, 5 },
    ["float.ticker.width"] = { 200, floats("ticker", function(f) return f.__wide end), 300, 200 },
    ["float.ticker.name"] = { false, floats("ticker", function(f, _, w) ad(w) return f.name:GetText() end), "Mocka", "" },
    ["float.ticker.hold"] = { 3, floats("ticker", function(f, _, w)
        ad(w)
        w.at = w.at + 4
        w.m.__fireTimers()
        return f.text:IsShown() == true
    end), true, false },
    ["float.stack.rows"] = { 3, floats("stack", function(f, iNS, w)
        manyTags(iNS, w)
        local n = 0
        for _, line in ipairs(f.lines) do if line:IsShown() then n = n + 1 end end
        return n
    end), 6, 3 },
    ["float.stack.order"] = { "newest", floats("stack", function(f, iNS, w)
        manyTags(iNS, w)
        ad(w, "moongem again and more", "Mockb")
        ad(w)
        return f.lines[1].name:GetText()
    end), "Sample 1", "Ware" },
    ["broker.view"] = { "tags", function(iNS, w) ad(w) return title(iNS, w) end, "1 new", "Ware 1" },
    ["broker.letters"] = { 20, function(iNS, w)
        set(iNS, "broker.view", "latest")
        ad(w, "sampleware " .. ("x"):rep(60))
        return #title(iNS, w)
    end, #"1 Mocka: " + 40 + 3, #"1 Mocka: " + 20 + 3 },
    ["broker.tags"] = { 5, function(iNS, w)
        set(iNS, "broker.view", "tags")
        manyTags(iNS, w)
        return select(2, title(iNS, w):gsub("Sample", ""))
    end, 3, 5 },
    ["broker.alerts"] = { false, function(iNS, w)
        iNS.Notify.Raise("warning", { key = "sample", text = "Sample" })
        iNS.Notify.Sync()
        return title(iNS, w)
    end, "0 new  1 warning", "0 new" },
    ["broker.list"] = { "tags", function(iNS, w) return listed(iNS, w) end, "1 10", "1 0" },
    ["broker.ads"] = { 5, function(iNS, w) return listed(iNS, w) end, "1 10", "1 5" },
    ["notify.toast"] = { false, function(iNS, w)
        iNS.Judge.SetTagAlert("ware", true)
        w.hidden("trade", "sampleware")
        w.m.__fireTimers()
        return iNS.NotifyToast.instance:Stats().shown
    end, true, false },
    ["notify.sound"] = { true, function(iNS, w)
        w.m.SOUNDKIT, w.sounds = { TELL_MESSAGE = 3081 }, 0
        w.m.PlaySound = function() w.sounds = w.sounds + 1 end
        iNS.Judge.SetTagAlert("ware", true)
        w.hidden("trade", "sampleware")
        w.m.__fireTimers()
        return w.sounds
    end, 0, 1 },
}

for _, key in ipairs({ "ring", "ticker", "stack" }) do
    for name, effect in pairs(each(key)) do EFFECTS["float." .. key .. "." .. name] = effect end
end

local function ownRows(iNS)
    local out = {}
    for _, row in ipairs(iNS.Schema) do
        if row.page ~= "general" or row.group == iNS.PageRows.ADS then out[#out + 1] = row end
    end
    return out
end

test("settings_every_row_applies", function()
    local iNS = fresh()
    local n = 0
    for _, row in ipairs(ownRows(iNS)) do
        n = n + 1
        local e = EFFECTS[row.path]
        -- red under: a row added with no effect named here, so with nobody having looked for one
        assertTrue(e ~= nil, "no effect named for " .. row.path)
        for turned = 0, 1 do
            local jNS, w, m = fresh({ filter = true })
            w.m = m
            if turned == 1 then set(jNS, row.path, e[1]) end
            -- red under: a row without its onChange, or one that writes where nothing reads
            assertEqual(e[2](jNS, w), e[3 + turned], row.path .. (turned == 1 and " changed" or " as it comes"))
        end
    end
    local named = 0
    for _ in pairs(EFFECTS) do named = named + 1 end
    assertEqual(n, named, "every effect has its row")
end)

test("settings: every row's default is the defaults tree's, also where the row reads for itself", function()
    local iNS = fresh()
    for _, row in ipairs(ownRows(iNS)) do
        assertTrue(iNS.SchemaRuntime.Get(row.path) ~= nil, row.path)
        assertTrue(iNS.__schemaLib.SameValue(iNS.SchemaRuntime.Get(row.path), row.default), row.path .. " starts at its default")
    end
end)

test("settings: a tooltip says its default, and first of all when a setting is shared by every profile", function()
    local iNS = fresh()
    for _, row in ipairs(ownRows(iNS)) do
        local shared = row.path:sub(1, 7) == "global."
        assertEqual(row.desc:find("Account-wide: shared by every profile.", 1, true) == 1, shared, row.path)
        if row.type ~= "color" then assertTrue(row.desc:find("Default: ", 1, true) ~= nil, row.path .. " says its default") end
        if row.disabledIf then assertTrue(row.desc:find("Needs ", 1, true) ~= nil, row.path .. " says what it needs") end
    end
end)

test("settings: a tooltip's default has its unit, as the label has", function()
    -- red under: "Default: 300." for a row whose label ends in (px)
    local iNS, found = fresh(), 0
    for _, row in ipairs(ownRows(iNS)) do
        if row.label:find("(px)", 1, true) then
            found = found + 1
            assertTrue(row.desc:find(("Default: %d px."):format(row.default), 1, true) ~= nil, row.path .. ": " .. row.desc)
        end
    end
    assertEqual(found, 1)
end)

test("settings: each page says which of its settings go with the profile and which are for the whole account", function()
    local iNS = fresh()
    local PROFILE, ACCOUNT = iNS.L["These settings go with your profile."], iNS.L["These settings are account-wide: every profile shares them."]
    local want = { chat = { ["Watched chat"] = PROFILE, ["Never hidden"] = PROFILE, Learning = ACCOUNT },
                   notifications = { General = PROFILE },
                   floating = { General = PROFILE, Ring = PROFILE, Ticker = PROFILE, ["Tag stack"] = PROFILE, Broker = PROFILE } }
    for page, tabs in pairs(want) do
        for tab, words_ in pairs(tabs) do
            local ctx = showPage(iNS, page, tab)
            local text = words(ctx)
            assertTrue(text:find(words_, 1, true) ~= nil, page .. " > " .. tab)
            assertEqual(text:find(words_ == PROFILE and ACCOUNT or PROFILE, 1, true), nil, page .. " > " .. tab .. " says one thing")
        end
    end
    local text = words(showPage(iNS, "general", iNS.PageRows.ADS))
    assertTrue(text:find(iNS.L["Goes with your profile."], 1, true) ~= nil, "Ads: the pause")
    assertTrue(text:find(iNS.L["Account-wide: every profile shares it."], 1, true) ~= nil, "Ads: how long ads are kept")
end)

-- ── the limits ──────────────────────────────────────────────────────────────────────────────

test("settings: the limits of learning stay in their ranges, on /cs set too", function()
    local iNS, _, m = fresh()
    for key, range in pairs(iNS.Learn.LIMITS) do
        local row = iNS.FindSchemaRow("global.learn." .. key)
        if row.values then
            assertEqual(row.values[1].value, range[1], key)
            assertEqual(row.values[#row.values].value, range[2], key)
        else
            assertEqual(row.min, range[1], key)
            assertEqual(row.max, range[2], key)
        end
    end
    iNS.Slash:OnSlash("set global.learn.adRepeats 99")
    assertEqual(iNS.db.global.learn.adRepeats, 20)
    m.__resetPrinted()
    iNS.Slash:OnSlash("set global.keep 5")
    assertEqual(iNS.db.global.keep, 3600, "no such choice")
end)

test("settings: there are never more players than messages, whichever is changed", function()
    local iNS = fresh()
    set(iNS, "global.learn.phraseMessages", 10)
    set(iNS, "global.learn.phrasePlayers", 20)
    assertEqual(iNS.db.global.learn.phrasePlayers, 10)
    local ctx = showPage(iNS, "chat", "Learning")
    labeled(ctx, "Messages"):__fire("OnMouseUp", 4)
    assertEqual(iNS.db.global.learn.phraseMessages, 4)
    assertEqual(iNS.db.global.learn.phrasePlayers, 4)
    assertEqual(labeled(ctx, "Different players").value, 4, "and the page shows it")
end)

test("settings: with learning off its limits are gray", function()
    local iNS = fresh()
    local ctx = showPage(iNS, "chat", "Learning")
    assertFalse(labeled(ctx, "Messages").disabled)
    labeled(ctx, "Enable learning"):__fire("OnValueChanged", false)
    assertFalse(iNS.Learn.IsOn())
    assertTrue(labeled(ctx, "Messages").disabled)
end)

-- ── how long ads are kept ───────────────────────────────────────────────────────────────────

test("settings: joined, what the ring decides is gray on the ticker's tab, which says so", function()
    local iNS = fresh()
    local led = { "Ticker scale", "Ticker opacity", "Lock the ticker", "Fade when quiet", "Hide in combat", "Hide in instances" }
    local own = { "Show the ticker", "Ticker width (px)", "Show the player's name", "Keep an ad for" }
    local function grays(tab, labels, gray)
        local ctx = showPage(iNS, "floating", tab)
        for _, label in ipairs(labels) do assertEqual(labeled(ctx, label).disabled == true, gray, tab .. ": " .. label) end
        return ctx
    end
    local ctx = grays("Ticker", led, true)
    grays("Ticker", own, false)
    assertEqual(labeled(ctx, "Reset position"), nil)
    assertTrue(words(ctx):find("The ticker is joined to the ring and moves with it.", 1, true) ~= nil)
    for _, row in ipairs(iNS.PageRows.rows) do
        if row.path == "float.ticker.scale" then
            assertTrue(row.desc:find("Joined to the ring, the ticker goes by the ring's setting.", 1, true) ~= nil)
        end
    end
    grays("Ring", { "Ring scale", "Lock the ring", "Hide in combat" }, false)
    set(iNS, "float.join", false)
    grays("Ticker", led, false)
    ctx = grays("Ticker", own, false)
    assertTrue(labeled(ctx, "Reset position") ~= nil)
    -- the switch waits for both of them
    grays("General", { "Join the ring and the ticker" }, false)
    set(iNS, "float.ring.on", false)
    iNS.Helpers.RefreshScalars()
    grays("General", { "Join the ring and the ticker" }, true)
end)

test("settings: joined from elsewhere, the open Ticker tab trades its button for the sentence, and back", function()
    local iNS = fresh()
    set(iNS, "float.ring.on", false)
    local ctx = showPage(iNS, "floating", "Ticker")
    local function has() return labeled(ctx, "Reset position") ~= nil, words(ctx):find("moves with it.", 1, true) ~= nil end
    local button, sentence = has()
    assertTrue(button and not sentence)
    iNS.Float.Switch("ring", true)
    button, sentence = has()
    -- red under: a button that takes away the ticker's own place and moves nothing
    assertTrue(sentence and not button)
    assertTrue(labeled(ctx, "Ticker scale").disabled)
    iNS.Float.Switch("ring", false)
    button, sentence = has()
    assertTrue(button and not sentence)
end)

test("settings: a shorter time takes out the old ads at once, and this session only saves none, of any realm", function()
    local iNS, w = fresh()
    set(iNS, "global.keep", 86400)
    w.hidden("trade", "sampleware one")
    w.at = w.at + 4 * 3600
    w.hidden("trade", "other sampleware entirely different", "Player-1-0000000B", "Mockb-Samplerealm")
    iNS.db.sv.factionrealm["Horde - Mockrealm"] = { rows = { [1] = { id = 1, tags = {} } }, lastRow = 1 }
    set(iNS, "global.keep", 3 * 3600)
    -- red under: a write that waits for the next five minutes
    assertEqual(#iNS.Store.Query(), 1)
    set(iNS, "global.keep", 0)
    assertEqual(next(iNS.db.factionrealm.rows), nil, "nothing saved")
    assertEqual(next(iNS.db.sv.factionrealm["Horde - Mockrealm"].rows), nil, "nor for another realm")
    assertEqual(#iNS.Store.Query(), 1, "still on the board")
end)

-- ── channels by name ────────────────────────────────────────────────────────────────────────

local function channels(iNS)
    local out = {}
    for name, on in pairs(iNS.GetSetting("watch.channels")) do out[#out + 1] = name .. "=" .. tostring(on) end
    table.sort(out)
    return table.concat(out, " ")
end

test("settings: a channel added by name does the opposite of the others, until it is switched or removed", function()
    local iNS, w, m = fresh()
    local ctx = showPage(iNS, "chat", "Watched chat")
    local box = labeled(ctx, "Add a channel by name")
    box:__fire("OnEnterPressed", " 5. SampleRoom ")
    assertEqual(channels(iNS), "sampleroom=false")
    assertFalse(w.reads("custom"))
    m.__resetPrinted()
    iNS.Slash:OnSlash("get watch.channels")
    -- red under: the library's own answer for a table, which is <secret>
    assertTrue(said(m):find("sampleroom=false", 1, true) ~= nil, said(m))
    labeled(ctx, "sampleroom"):__fire("OnValueChanged", true)
    assertTrue(w.reads("custom"))
    labeled(ctx, "Remove"):__fire("OnClick")
    assertEqual(channels(iNS), "")
    -- with players' channels off, one can be read by itself
    set(iNS, "watch.custom", false)
    assertFalse(w.reads("custom"))
    labeled(ctx, "Add a channel by name"):__fire("OnEnterPressed", "#sampleroom")
    assertEqual(channels(iNS), "sampleroom=true")
    assertTrue(w.reads("custom"))
    assertEqual(iNS.db.profile.watch.trade, true, "the other switches are not touched")
end)

-- The page's box as the client has it: with the edit frame the library's save box needs, and released before the page
-- makes it anew.
local function typing(iNS, m)
    local gui, last = m.LibStub("AceGUI-3.0"), nil
    gui.WidgetRegistry.EditBox = function()
        if last then gui:Release(last) end
        last = m.__makeAceGUIWidget("EditBox")
        last.editbox = m.CreateFrame("EditBox")
        return last
    end
    local ctx = showPage(iNS, "chat", "Watched chat")
    local X = {}
    function X.box() return labeled(ctx, "Add a channel by name") end
    function X.type(text)
        X.box().text = text
        X.box().editbox:__fire("OnTextChanged", true)
    end
    function X.enter(text)
        X.type(text)
        X.box():__fire("OnEnterPressed", text)
    end
    function X.shows() return X.box():GetText() .. " " .. iNS.Helpers.SaveBoxState(X.box()) end
    return ctx, X
end

test("settings: a channel's name is added by Enter or Add alone, and a refused one stays in the box", function()
    local iNS, _, m = fresh()
    local ctx, X = typing(iNS, m)
    assertEqual(X.shows(), " empty")
    X.type("SampleRoom")
    X.box().editbox:__fire("OnEditFocusLost")
    iNS.Helpers.RefreshPanel(ctx, true)
    assertEqual(channels(iNS), "")
    -- red under: a box the page draws again empty
    assertEqual(X.shows(), "SampleRoom unsaved")
    rawget(X.box().editbox, "__lkSaveBox").face.save:__fire("OnClick", "LeftButton")
    assertEqual(channels(iNS), "sampleroom=false")
    assertEqual(X.shows(), " justSaved")
    X.enter("two words")
    assertEqual(X.shows(), "two words unsaved")
    assertTrue(words(ctx):find("That is no channel's name.", 1, true) ~= nil, words(ctx))
    X.enter("sampleroom")
    assertEqual(X.shows(), "sampleroom unsaved")
    assertTrue(words(ctx):find("in the list already", 1, true) ~= nil, words(ctx))
    X.box().editbox:__fire("OnEscapePressed")
    assertEqual(X.shows(), " empty")
    assertEqual(channels(iNS), "sampleroom=false")
end)

test("settings: a channel's name typed in combat is kept, and one typed for another profile is not", function()
    local iNS, _, m = fresh()
    local _, X = typing(iNS, m)
    m.InCombatLockdown = function() return true end
    m.__resetPrinted()
    X.enter("SampleRoom")
    assertEqual(channels(iNS), "")
    assertEqual(X.shows(), "SampleRoom unsaved")
    -- red under: a second refusal of our own beside the library's
    assertEqual(#m.__printed(), 1, said(m))
    m.InCombatLockdown = function() return false end
    X.box():__fire("OnEnterPressed", "SampleRoom")
    assertEqual(channels(iNS), "sampleroom=false")
    local own = iNS.db:GetCurrentProfile()
    iNS.db:SetProfile("Mock bank")
    iNS.db:SetProfile(own)
    for name, act in pairs({
        change = function() iNS.db:SetProfile("Mock bank") iNS.db:SetProfile(own) end,
        copy   = function() iNS.db:CopyProfile("Mock bank") end,
        reset  = function() iNS.db:ResetProfile() end,
    }) do
        X.type("OtherRoom")
        assertTrue(X.shows():find("unsaved", 1, true) ~= nil, name)
        act()
        iNS.HideSkinPicker()
        assertEqual(X.shows(), " empty", name)
    end
end)

test("settings: the channels you are in are listed, read from the start, and one can be left out", function()
    local iNS, w, m = fresh()
    m.GetChannelList = function()
        return 1, "General", false, 3, "SampleRoom", false, 4, "LookingForGroup 6", false, 5, "Community:11:1", false,
            6, "LocalDefense", false, 7, T.secret("Hidden"), false
    end
    m.C_ChatInfo = m.C_ChatInfo or {}
    m.C_ChatInfo.GetChannelInfoFromIdentifier = function(name)
        return { zoneChannelID = ({ General = 1, LocalDefense = 22 })[name] or 0 }
    end
    assertEqual(table.concat(iNS.Listen.Joined(), " "), "sampleroom")
    local ctx = showPage(iNS, "chat", "Watched chat")
    local box = labeled(ctx, "sampleroom")
    assertEqual(box:GetValue(), true)
    assertEqual(channels(iNS), "", "listed, and nothing saved")
    assertTrue(w.reads("custom"))
    assertFalse(iNS.PageRows.AddChannel("SampleRoom"), "it is listed already")
    -- the game's channel under the name another language has for it
    m.GetChannelList = function() return 1, "Samplehandel - Stadt", false, 5, "Sampleroom", false end
    m.C_ChatInfo.GetChannelInfoFromIdentifier = function(name) return { zoneChannelID = name == "Sampleroom" and 0 or 2 } end
    assertFalse(iNS.PageRows.AddChannel("Samplehandel"))
    box:__fire("OnValueChanged", false)
    assertEqual(channels(iNS), "sampleroom=false")
    assertFalse(w.reads("custom"))
    assertEqual(labeled(ctx, "sampleroom"):GetValue(), false)
    labeled(ctx, "Remove"):__fire("OnClick")
    assertEqual(labeled(ctx, "sampleroom"):GetValue(), true, "back to Player channels, and still listed")
    assertTrue(w.reads("custom"))
    m.GetChannelList = nil
    assertEqual(#iNS.Listen.Joined(), 0, "a client without the list")
end)

test("settings: a name that is none is not added, and a name twice changes nothing", function()
    local iNS = fresh()
    for _, name in ipairs({ "", "   ", "7.", "#", "two words", "a|b", ("x"):rep(80) }) do
        assertFalse(iNS.PageRows.AddChannel(name), name)
    end
    -- red under: a game channel taken for a player's, whose switch would then do nothing
    for _, name in ipairs({ "Trade", "2. General", "LookingForGroup", "services", "LocalDefense" }) do
        assertFalse(iNS.PageRows.AddChannel(name), name)
    end
    assertEqual(channels(iNS), "")
    assertTrue(iNS.PageRows.AddChannel("TradeGuildRoom"), "a name that only begins like one")
    iNS.PageRows.SetChannel("tradeguildroom", nil)
    assertTrue(iNS.PageRows.AddChannel("Room"))
    set(iNS, "watch.channels", { room = true })
    assertFalse(iNS.PageRows.AddChannel("ROOM"))
    assertEqual(channels(iNS), "room=true")
end)

test("settings: Defaults on the Chat page asks first, and then puts all of it back", function()
    local iNS, _, m = fresh()
    local ctx = showPage(iNS, "chat")
    iNS.PageRows.AddChannel("Room")
    set(iNS, "watch.trade", false)
    set(iNS, "global.learn.adRepeats", 9)
    set(iNS, "neverHide.guild", false)
    set(iNS, "languages.share", 0.9)
    ctx.panel.defaultsOnClick()
    assertEqual(channels(iNS), "room=false", "not before the answer")
    local popup = m.__popups[#m.__popups]
    assertTrue(m.StaticPopupDialogs[popup.name].text:find("language filter", 1, true) ~= nil, "it names what is not on the page")
    assertTrue(iNS.FEATURE_PAGES[1].tip:find("language filter", 1, true) ~= nil)
    m.StaticPopupDialogs[popup.name].OnAccept(nil, popup.data)
    assertEqual(channels(iNS), "")
    assertTrue(iNS.db.profile.watch.trade and iNS.db.profile.neverHide.guild)
    assertEqual(iNS.db.global.learn.adRepeats, 4)
    assertEqual(iNS.db.profile.languages.share, 0.5)
end)

test("settings: Tags that count leaves out a tag that only rules for other addons give, and says so", function()
    local iNS = fresh()
    local id = iNS.Rules.Save("tags", { name = "Sample lines" })
    iNS.Rules.Save("rules", { name = "Printed", source = "addon", cond = { any = {}, none = {} }, tags = { id } })
    local ctx = showPage(iNS, "floating")
    assertTrue(labeled(ctx, "Ware") ~= nil)
    assertEqual(labeled(ctx, "Sample lines"), nil)
    assertTrue(words(ctx):find("What other addons print never counts", 1, true) ~= nil)
    -- one that the player put on an ad has its box, since that ad counts
    local raw = "sampleware 2g"
    local row = iNS.Store.File({ sender = "Mocka", raw = raw, channel = "trade", kind = "chat" }, iNS.Clean.Text(raw), { "ware" }, 1000000)
    iNS.Store.SetTags(row.id, { id })
    ctx.panel:Hide()
    showPage(iNS, "floating")      -- looked at again, it is up to date
    assertTrue(labeled(ctx, "Sample lines") ~= nil)
    iNS.Store.SetTags(row.id, { "ware" })
    iNS.Helpers.RefreshPanel(ctx, true)
    assertEqual(labeled(ctx, "Sample lines"), nil)
    -- one that a rule gives players' ads as well has it too
    iNS.Rules.Save("rules", { name = "Said", cond = iNS.RuleText.Parse("mock"), tags = { id } })
    iNS.Helpers.RefreshPanel(ctx, true)
    assertTrue(labeled(ctx, "Sample lines") ~= nil)
end)

-- ── who is never hidden ─────────────────────────────────────────────────────────────────────

test("settings: someone known in two ways stays in chat while either is ticked, and you always do", function()
    local iNS, w = fresh()
    w.friends["Player-1-0000000A"], w.guild["Player-1-0000000A"] = true, true
    set(iNS, "neverHide.friend", false)
    assertFalse(w.hidden("trade", "sampleware"))
    set(iNS, "neverHide.guild", false)
    assertTrue(w.hidden("trade", "sampleware"))
    set(iNS, "neverHide.group", false)
    assertFalse(w.hidden("trade", "sampleware", "Player-1-00000001", "Me-Samplerealm"))
    assertFalse(w.hidden("trade", "sampleware", "", "Who-Samplerealm"), "nor someone the client does not name")
end)

test("settings: what is said in guild chat follows the guild's tick", function()
    local iNS, w = fresh()
    set(iNS, "watch.guild", true)
    assertFalse(w.hidden("guild", "sampleware"))
    set(iNS, "neverHide.guild", false)
    assertTrue(w.hidden("guild", "sampleware"))
end)

-- ── the profile and the account ─────────────────────────────────────────────────────────────

local function ownRule(iNS)
    return iNS.Rules.Save("rules", { name = "Mine", enabled = true, cond = { any = { { "moongem" } }, none = {} }, tags = { "ware" } })
end

test("profile_switch_keeps_rules", function()
    local iNS, w = fresh()
    local id = ownRule(iNS)
    assertTrue(id ~= nil)
    iNS.Store.Mute("Mockc-Samplerealm")
    set(iNS, "global.keep", 10800)
    set(iNS, "global.learn.adRepeats", 9)
    set(iNS, "watch.trade", false)
    set(iNS, "paused", true)
    iNS.db:SetProfile("Bank")
    iNS.HideSkinPicker()
    assertEqual(iNS.Rules.Get("rules", id).name, "Mine")
    assertEqual(#iNS.Store.Mutes(), 1)
    assertEqual(iNS.db.global.keep, 10800)
    assertEqual(iNS.db.global.learn.adRepeats, 9)
    assertTrue(iNS.db.profile.watch.trade, "which chat is watched is the profile's")
    assertTrue(w.hidden("trade", "moongem"), "and so is the pause")
end)

test("profile_reset_keeps_rules", function()
    local iNS, w = fresh()
    local id = ownRule(iNS)
    set(iNS, "global.keep", 10800)
    iNS.Learn.SetOn(false)
    set(iNS, "neverHide.guild", false)
    iNS.Judge.SetTagChat("ware", "show")
    iNS.PageRows.AddChannel("SampleRoom")
    iNS.Helpers.RestoreAllDefaults()
    iNS.HideSkinPicker()
    assertEqual(iNS.Rules.Get("rules", id).name, "Mine")
    assertEqual(iNS.db.global.keep, 10800)
    assertFalse(iNS.Learn.IsOn())
    assertTrue(iNS.db.profile.neverHide.guild)
    assertEqual(iNS.Judge.TagChat("ware"), "hide")
    assertTrue(w.reads("custom"), "the channel that was left out is read again")
end)

-- ── the commands ────────────────────────────────────────────────────────────────────────────

test("settings: /cs pause stops hiding and starts it again, and says so", function()
    local iNS, w, m = fresh()
    m.__resetPrinted()
    iNS.Slash:OnSlash("pause")
    assertTrue(iNS.Listen.IsPaused())
    assertTrue(said(m):find("Hiding is paused: ads and addon messages stay in chat", 1, true) ~= nil, said(m))
    assertFalse(w.hidden("trade", "sampleware"))
    iNS.Slash:OnSlash("pause on")
    assertTrue(iNS.Listen.IsPaused(), "on stays on")
    m.__resetPrinted()
    iNS.Slash:OnSlash("pause")
    assertFalse(iNS.Listen.IsPaused())
    assertTrue(said(m):find("Ads are hidden again", 1, true) ~= nil, said(m))
    iNS.Slash:OnSlash("pause off")
    assertFalse(iNS.Listen.IsPaused())
end)

test("settings: the board's footer says so while hiding is paused", function()
    local iNS = fresh()
    iNS.Window.Show()
    local foot, right = iNS.Window.Frame().foot, nil
    foot.SetRight = function(_, text) right = text end
    set(iNS, "paused", true)
    assertEqual(right, "Hiding is paused")
    set(iNS, "paused", false)
    assertEqual(right, "Kept 1 hour")
end)

test("settings: /cs learn turns learning off and clears it, and on again", function()
    local iNS, _, m = fresh()
    iNS.db.global.learned.phrases.sample = { 1 }
    m.__resetPrinted()
    iNS.Slash:OnSlash("learn")
    assertFalse(iNS.Learn.IsOn())
    assertEqual(next(iNS.db.global.learned.phrases), nil)
    assertTrue(said(m):find("Learning is off", 1, true) ~= nil, said(m))
    iNS.Slash:OnSlash("learn")
    assertTrue(iNS.Learn.IsOn())
end)

test("settings: /cs mute mutes a player for good, and without a name says how", function()
    local iNS, _, m = fresh()
    iNS.Slash:OnSlash("mute Mockb Sampleton")
    local mute = iNS.Store.Mutes()[1]
    assertEqual(mute.name, "Mockb Sampleton")
    assertFalse(mute.session)
    m.__resetPrinted()
    iNS.Slash:OnSlash("mute")
    assertEqual(#iNS.Store.Mutes(), 1)
    assertTrue(said(m):find("/cs mute", 1, true) ~= nil, said(m))
end)

test("settings: /cs mute mutes for good whatever is picked on the Muted tab, which mutes as it is picked", function()
    local iNS = fresh()
    iNS.Window.Show()
    iNS.Tabs.Select("muted")
    local p = iNS.Window.Frame().panes.muted
    local pick = p.long.buttons.session
    pick:GetScript("OnClick")(pick, "LeftButton")
    -- red under: the verb goes by the choice last made on the tab
    iNS.Slash:OnSlash("mute Mocka")
    p.name.value = "Mockb"
    p.mute:GetScript("OnClick")(p.mute, "LeftButton")
    local mutes = iNS.Store.Mutes()
    assertEqual(mutes[1].name .. " " .. tostring(mutes[1].session), "Mocka false")
    assertEqual(mutes[2].name .. " " .. tostring(mutes[2].session), "Mockb true")
end)

test("settings: /cs try opens the tester on a message, and without one says how", function()
    local iNS, _, m = fresh()
    m.__resetPrinted()
    iNS.Slash:OnSlash("try")
    assertFalse(iNS.Window.IsShown())
    assertTrue(said(m):find("/cs try", 1, true) ~= nil, said(m))
    iNS.Slash:OnSlash("try WTS SampleWare 2g")
    assertTrue(iNS.Window.IsShown())
    assertEqual(iNS.RulesTab.Message(), "WTS SampleWare 2g", "as it was typed")
end)

test("settings: the Ads tab's buttons lead to the window's tabs", function()
    local iNS = fresh()
    local ctx = showPage(iNS, "general", iNS.PageRows.ADS)
    for _, key in ipairs({ "tags", "board", "muted", "rules" }) do
        labeled(ctx, key == "muted" and "Open muted players" or "Open " .. key):__fire("OnClick")
        assertTrue(iNS.Tabs.OnScreen(key), key)
    end
end)

test("settings: the suggestions' footer names a channel that is read by itself", function()
    local iNS = fresh()
    for _, key in ipairs({ "trade", "services", "lfg", "general", "custom", "say", "yell" }) do set(iNS, "watch." .. key, false) end
    set(iNS, "watch.channels", { sampleroom = true, otherroom = false })
    assertEqual((iNS.RulesTab.PAGES.suggest.footer()), "Learning from: sampleroom")
end)

-- ── the language filter ─────────────────────────────────────────────────────────────────────

test("settings: the script of the client's own language starts off, the others on", function()
    for locale, own in pairs({ ruRU = "cyrillic", zhCN = "chinese", zhTW = "chinese", koKR = "korean", enUS = "" }) do
        local iNS = T.newAddon({ mock = function(m) m.GetLocale = function() return locale end end })
        iNS.addon:OnInitialize()
        for _, key in ipairs(iNS.Script.KEYS) do
            assertEqual(iNS.db.profile.languages[key], key ~= own, locale .. " " .. key)
            assertEqual(iNS.FindSchemaRow("languages." .. key).default, key ~= own, locale .. " " .. key .. " as the setting says it")
        end
        assertEqual(iNS.db.profile.languages.share, 0.5)
    end
end)

test("settings: the filter's five are no controls of the Chat page, and an open window follows them", function()
    local iNS = fresh()
    local draws, real = 0, iNS.Window.Render
    iNS.Window.Render = function(...)
        draws = draws + 1
        return real(...)
    end
    for i, key in ipairs({ "cyrillic", "chinese", "korean", "japanese", "share" }) do
        local row = iNS.FindSchemaRow("languages." .. key)
        assertTrue(row.skipRender == true, key)
        set(iNS, row.path, key == "share" and 0.75 or false)
        assertEqual(draws, i, key)
    end
    local share = iNS.FindSchemaRow("languages.share")
    assertEqual(("%g %g %g"):format(share.min, share.max, share.step), "0.1 1 0.05")
end)
