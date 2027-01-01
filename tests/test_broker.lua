-- tests/test_broker.lua — the broker (modules/Broker.lua): its data object, what the title says in each view and when it is
-- written, its clicks and its list. Every line and name is made up.
local T = _G.CS_TEST
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse
local Chat = dofile("tests/chat_client.lua")

local LDB = "LibDataBroker-1.1"
local TAGS = { { id = "ware", name = "Ware", color = "f0a940", order = 1, chat = "hide" },
               { id = "gem", name = "Gem", color = "5fd07a", order = 2, chat = "hide" },
               { id = "ore", name = "Ore", color = "3080ff", order = 3, chat = "hide" } }
local RULES = { { id = "ware", name = "Ware rule", when = "sampleware", tags = { "ware" } },
                { id = "gem", name = "Gem rule", when = "moongem", tags = { "gem" } },
                { id = "ore", name = "Ore rule", when = "mockore", tags = { "ore" } } }

-- An enabled addon with three rules and no floating button. `w.say` says a line in trade; `w.tick` lets a second go by and every
-- timer that waits run; `w.writes` counts how often the title was written, as a bar would hear of it.
local function fresh(opts)
    opts = opts or {}
    local w = { at = 1000000, line = 0, writes = 0 }
    local iNS, m = T.newAddon({ mock = function(m)
        Chat.install(m)
        m.GetServerTime = function() return w.at end
        m.GetTime = function() return w.at end
        m.UnitGUID = function() return "Player-1-00000001" end
        m.IsShiftKeyDown = function() return w.shift == true end
        if opts.noLibrary then m.__libs[LDB] = nil return end
        local lib = m.__libs[LDB]
        local make = lib.NewDataObject
        lib.NewDataObject = function(self, name, fields)
            if not name:find("Ads$") then return make(self, name, fields) end
            w.fields = fields
            return make(self, name, setmetatable({}, { __index = function(_, k) return fields[k] end, __newindex = function(_, k, v)
                if k == "text" then w.writes = w.writes + 1 end
                fields[k] = v
            end }))
        end
    end })
    local S = iNS.SHIPPED
    S.shared, S.forever, S.retail = { tags = TAGS, lists = {}, rules = RULES }, {}, {}
    iNS.addon:OnInitialize()
    iNS.db.profile.skin.pickerSeen = true
    iNS.db.global.welcomed = true
    if not opts.buttons then iNS.db.profile.float.ring.on, iNS.db.profile.float.ticker.on = false, false end
    iNS.addon:OnEnable()
    function w.say(text, sender)
        w.line = w.line + 1
        m.__fire("CHAT_MSG_CHANNEL", text, (sender or "Mocka") .. "-Samplerealm", "", "2. Trade - Sampletown", "", "", 2, 2,
            "Trade - Sampletown", 0, w.line, "Player-1-0000000A", 0, false)
    end
    function w.tick()
        w.at = w.at + 1
        m.__fireTimers()
    end
    -- without the gap to the picture, which every title has
    function w.title()
        local text = iNS.Broker.Object().text
        assertEqual(text:sub(1, 1), " ", "a gap in front")
        return text:sub(2)
    end
    -- without the color codes, as it is read
    function w.plain() return (w.title():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
    w.bar = m.CreateFrame("Button")
    function w.click(button) iNS.Broker.Object().OnClick(w.bar, button or "LeftButton") end
    function w.enter() iNS.Broker.Object().OnEnter(w.bar) end
    if not opts.noLibrary then w.tick() end
    return iNS, w, m
end

local function set(iNS, key, value) assertEqual(iNS.SetByPath("broker." .. key, value), true, key) end
local function lines(iNS)
    local n = 0
    for _, line in ipairs(iNS.FreshList.Frame().lines) do if line:IsShown() then n = n + 1 end end
    return n
end
local function code(r, g, b)
    return ("|cff%02x%02x%02x"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

test("broker: one data source beside the launcher, not given to LibDBIcon", function()
    local iNS, _, m = fresh()
    local names = {}
    for name in pairs(m.__ldbObjects) do names[#names + 1] = name end
    table.sort(names)
    assertEqual(table.concat(names, " "), "ChatSorter ChatSorterAds")
    local object = iNS.Broker.Object()
    assertTrue(object == m.__ldbObjects.ChatSorterAds)
    assertEqual(object.type, "data source")
    assertEqual(object.label, "Ka0s Chat Sorter: Ads")
    assertTrue(object.icon:find("funnel", 1, true) ~= nil, object.icon)
    assertEqual(object.OnTooltipShow, nil, "or some displays would show two")
    assertEqual(m.__ldbObjects.ChatSorter.type, "launcher")
    assertTrue(m.__minimapButtons.ChatSorter ~= nil)
    assertEqual(m.__minimapButtons.ChatSorterAds, nil)
end)

test("broker: the count is what is new, with every floating button off", function()
    local iNS, w = fresh()
    assertEqual(w.title(), "0 new")
    w.say("sampleware 2g")
    w.say("a moongem", "Mockb")
    w.say("a moongem", "Mockb")
    w.tick()
    -- red under: a model that counts only while a floating button is on
    assertEqual(w.title(), "2 new")
    iNS.SetByPath("float.skip", { gem = true })
    w.tick()
    assertEqual(w.title(), "1 new", "Tags that count holds here too")
    iNS.Tabs.Open("board")
    w.tick()
    assertEqual(w.title(), "0 new")
end)

test("broker: the latest ad, with who said it and how many are new", function()
    local iNS, w = fresh()
    set(iNS, "view", "latest")
    w.tick()
    assertEqual(w.title(), "0 new", "before the first")
    w.say("sampleware 2g")
    w.say("moongem for sale", "Mockb")
    w.tick()
    assertEqual(w.title(), "2 " .. code(iNS.SkinColor("text.heading")) .. "Mockb|r: moongem for sale")
    iNS.Tabs.Open("board")
    iNS.Window.Hide()
    w.tick()
    assertEqual(w.plain(), "Mockb: moongem for sale", "nothing new keeps the ad")
    set(iNS, "name", false)
    w.tick()
    assertEqual(w.plain(), "moongem for sale")
end)

test("broker: addon messages stand for a tag, and go once the board was open", function()
    local iNS, w = fresh()
    set(iNS, "view", "tags")
    iNS.Window.Hide()
    iNS.Notify.Raise("addon", { key = "MockTalker", addon = "MockTalker", n = 16 })
    w.tick()
    w.tick()
    assertEqual(w.plain(), "16 addon messages")
    w.say("a moongem", "Mockb")
    w.tick()
    assertEqual(w.plain(), "Gem 1  16 addon messages")
    iNS.Tabs.Open("board")
    w.tick()
    assertEqual(w.plain(), "no new tags")
end)

test("broker: the tags, busiest first, as many as are set", function()
    local iNS, w = fresh()
    set(iNS, "view", "tags")
    w.tick()
    -- red under: the words of the count, so that the two views look the same once the board was open
    assertEqual(w.title(), "no new tags")
    w.say("a moongem", "Mockb")
    w.say("mockore here", "Mockc")
    w.say("lots of mockore over there", "Mockd")
    w.say("sampleware 2g")
    w.tick()
    assertEqual(w.title(), "|cff3080ffOre|r 2  |cfff0a940Ware|r 1  |cff5fd07aGem|r 1")
    set(iNS, "order", "tags")
    w.tick()
    assertEqual(w.plain(), "Ware 1  Gem 1  Ore 2")
    w.enter()
    assertEqual(iNS.FreshList.Frame().chips.shown[1].text:GetText(), "Ware 1", "the list has the same order")
    set(iNS, "order", "busy")
    set(iNS, "tags", 1)
    w.tick()
    assertEqual(w.plain(), "Ore 2")
    iNS.Rules.Save("tags", { id = "ore", name = "|cffff0000Ore", color = "3080ff" })
    w.tick()
    -- red under: a name that brings a color of its own
    assertEqual(w.title(), "|cff3080ff||cffff0000Ore|r 2")
end)

test("broker: letters are cut whole, Cyrillic too, and codes do not leak", function()
    local iNS, w = fresh()
    set(iNS, "view", "latest")
    set(iNS, "letters", 20)
    w.say("|cffff0000|Hitem:1::::|h[Moongem]|h|r |TInterface\\x:0|t {star} for sale, 5g")
    w.tick()
    assertEqual(w.plain(), "1 Mocka: [Moongem] for sale,...")
    assertEqual(select(2, w.title():gsub("|", "|")), 2, "only the name's own color")
    w.say("moongem " .. ("ж"):rep(12), "Mockb")
    w.tick()
    assertEqual(w.plain(), "2 Mockb: moongem " .. ("ж"):rep(12), "twenty fit")
    w.say("moongem " .. ("щ"):rep(13), "Mockc")
    w.tick()
    -- red under: a cut by bytes, which leaves half a letter
    assertEqual(w.plain(), "3 Mockc: moongem " .. ("щ"):rep(12) .. "...")
    set(iNS, "letters", 40)
    w.tick()
    assertEqual(w.plain(), "3 Mockc: moongem " .. ("щ"):rep(13))
end)

test("broker: alerts in their colors, only those with something new", function()
    local iNS, w = fresh()
    iNS.Notify.Raise("wanted", { key = "a", text = "Sample" })
    iNS.Notify.Raise("wanted", { key = "b", text = "Sample" })
    iNS.Notify.Raise("warning", { key = "a", text = "Sample" })
    w.tick()
    w.tick()
    assertEqual(w.title(), "0 new  " .. code(iNS.Notify.Color("warning")) .. "1 warning|r  " .. code(iNS.Notify.Color("wanted")) .. "2 wanted|r")
    iNS.SetByPath("notify.warning", false)
    w.tick()
    assertEqual(w.plain(), "0 new  2 wanted")
    set(iNS, "alerts.wanted", false)
    w.tick()
    assertEqual(w.title(), "0 new")
    set(iNS, "alerts.wanted", true)
    iNS.Notify.Seen("wanted")
    w.tick()
    assertEqual(w.title(), "0 new")
end)

test("broker: written only when it changes, and a burst is one draw", function()
    local iNS, w, m = fresh()
    w.writes = 0
    local before = #m.__timers()
    for i = 1, 40 do w.say("sampleware " .. ("z"):rep(i), "Mock" .. i) end
    assertEqual(w.writes, 0)
    assertEqual(#m.__timers(), before + 1, "one timer for all of it")
    w.tick()
    assertEqual(w.title(), "40 new")
    assertEqual(w.writes, 1)
    w.say("sampleware z", "Mock1")
    w.tick()
    iNS.Broker.Paint()
    assertEqual(w.writes, 1, "said again, it is not new")
    -- what comes right after a write waits, whoever asks for it
    w.say("sampleware and more", "Mocknew")
    w.tick()
    assertEqual(w.writes, 2)
    iNS.Fresh.Seen()
    iNS.Notify.Raise("warning", { key = "a", text = "Sample" })
    iNS.Notify.Sync()
    -- red under: a write for each of them
    assertEqual(w.writes, 2)
    w.tick()
    assertEqual(w.writes, 3)
    assertEqual(w.plain(), "0 new  1 warning")
end)

test("broker: left, shift and right click", function()
    local iNS, w = fresh()
    w.say("sampleware 2g")
    w.say("a moongem", "Mockb")
    w.tick()
    w.click()
    assertTrue(iNS.Board.OnScreen())
    assertEqual(iNS.Board.Picked().row, nil)
    w.click()
    assertFalse(iNS.Window.IsShown())
    -- shift
    w.shift = true
    local seen = {}
    for i = 1, 3 do
        w.click()
        seen[i] = iNS.db.profile.broker.view
    end
    assertEqual(table.concat(seen, " "), "latest tags count")
    assertFalse(iNS.Window.IsShown())
    w.shift = false
    -- in the view of the latest ad, the board on it
    set(iNS, "view", "latest")
    w.tick()
    w.click()
    assertTrue(iNS.Board.OnScreen())
    assertEqual(iNS.Board.Picked().row, 2)
    w.click()
    assertFalse(iNS.Window.IsShown())
    w.at = w.at + iNS.db.global.keep + 10
    iNS.Store.Prune(w.at)
    w.click()
    assertTrue(iNS.Board.OnScreen(), "an ad that went is no error")
    -- right
    local rows, opened
    iNS.ContextMenu = function(_, r) rows = r return true end
    iNS.OpenOptionsPanel = function(page) opened = page end
    w.click("RightButton")
    local by = {}
    -- each entry: # a title, * ticked, - gray, and what a submenu holds in brackets
    local function read(list)
        local out = {}
        for _, row in ipairs(list) do
            if row.divider then
                out[#out + 1] = "--"
            else
                by[row.label] = row
                out[#out + 1] = (row.title and "# " or "") .. row.label .. (row.selected and row.selected() and "*" or "")
                    .. (row.disabled and row.disabled() and "-" or "") .. (row.submenu and "(" .. read(row.submenu) .. ")" or "")
                -- red under: a menu that closes at each pick
                if row.onClick and row.label ~= "Settings" then assertTrue(row.keepOpen, row.label) end
            end
        end
        return table.concat(out, "|")
    end
    assertEqual(read(rows), "# The title shows|Number of new ads|Latest ad*|New ads by tag|--|Player's name*|Letters of the ad(20|40*|60|80)|"
        .. "Tags in the title-(1|2|3*|4|5|6)|Alerts in the title(Warnings*|Things you want*|Addon messages*|Suggestions*)|"
        .. "# The list shows|Tags and ads*|Only tags|Only ads|--|Ads in the list(3|5|10*|15)|Width of the list(300|380*|460|540|620)|--|"
        .. "Order of the tags(busiest first*|newest first|as on the Tags tab)|Settings")
    local c = iNS.db.profile.broker
    by["Only ads"].onClick()
    by["60"].onClick()
    by["460"].onClick()
    by["15"].onClick()
    by["newest first"].onClick()
    by["Player's name"].onClick()
    by["Addon messages"].onClick()
    assertEqual(table.concat({ c.list, c.letters, c.width, c.ads, c.order, tostring(c.name), tostring(c.alerts.addon) }, " "), "ads 60 460 15 newest false false")
    by["Addon messages"].onClick()
    assertEqual(c.alerts.addon, true)
    by["New ads by tag"].onClick()
    assertEqual(c.view, "tags")
    assertTrue(by["Letters of the ad"].disabled() and by["Player's name"].disabled() and not by["Tags in the title"].disabled())
    by["Only tags"].onClick()
    assertTrue(by["Ads in the list"].disabled())
    iNS.SetByPath("notify.warning", false)
    assertTrue(by.Warnings.disabled(), "a kind that is off everywhere")
    by.Settings.onClick()
    assertEqual(opened, "floating")
end)

test("broker: the list by what is set", function()
    local iNS, w = fresh()
    for i = 1, 12 do w.say("sampleware " .. ("q"):rep(i * 3), "Mock" .. i) end
    w.tick()
    local function opens()
        w.enter()
        assertTrue(iNS.FreshList.IsOpen(w.bar))
        return #iNS.FreshList.Frame().chips.shown .. " " .. lines(iNS)
    end
    assertEqual(opens(), "1 10")
    -- red under: a list that is drawn only with the floating buttons
    w.say("a moongem", "Mockb")
    w.tick()
    assertEqual(#iNS.FreshList.Frame().chips.shown, 2)
    set(iNS, "ads", 3)
    assertEqual(opens(), "2 3")
    set(iNS, "list", "tags")
    assertEqual(opens(), "2 0")
    set(iNS, "list", "ads")
    assertEqual(opens(), "0 3")
    iNS.Broker.Object().OnLeave(w.bar)
    w.tick()
    assertFalse(iNS.FreshList.IsOpen(w.bar))
    w.enter()
    w.click()
    assertFalse(iNS.FreshList.IsOpen(w.bar), "a click closes it")
    -- only the tags, and none has anything new
    iNS.Window.Hide()
    set(iNS, "list", "tags")
    assertEqual(opens(), "0 0")
    assertEqual(iNS.FreshList.Frame().hint:GetText(), "Nothing new")
end)

test("broker: its list opens beside the notification list too", function()
    local iNS, w = fresh()
    iNS.NotifyList.Show()
    assertTrue(iNS.NotifyList.IsShown())
    -- red under: the ring's refusal, made for its alert dots, holding for every bar
    w.enter()
    assertTrue(iNS.FreshList.IsOpen(w.bar))
    assertTrue(iNS.NotifyList.IsShown())
end)

test("broker: off with the addon and back", function()
    local iNS, w, m = fresh()
    w.say("sampleware 2g")
    w.tick()
    w.say("a moongem", "Mockb")
    iNS.SetByPath("enabled", false)
    assertEqual(w.title(), "off")
    assertEqual(#m.__timers(), 0)
    w.enter()
    assertFalse(iNS.FreshList.IsOpen(w.bar))
    -- a click does what one on the minimap button does then
    local buttons = {}
    iNS.Launcher:Object().OnClick = function(_, button) buttons[#buttons + 1] = button end
    w.click()
    w.shift = true
    w.click()
    w.click("RightButton")
    assertEqual(table.concat(buttons, " "), "LeftButton LeftButton RightButton")
    assertEqual(iNS.db.profile.broker.view, "count", "and writes nothing")
    assertFalse(iNS.Window.IsShown())
    w.shift = false
    iNS.SetByPath("enabled", true)
    assertEqual(w.title(), "2 new", "what was new is new")
end)

test("broker: ads that left the board while the addon was off are not counted once it is back", function()
    local iNS, w = fresh()
    iNS.SetByPath("global.keep", 86400)
    w.say("sampleware 2g")
    w.say("a moongem", "Mockb")
    w.tick()
    iNS.SetByPath("enabled", false)
    w.at = w.at + 7200
    assertEqual(iNS.SetByPath("global.keep", 3600), true)
    assertEqual(iNS.Store.Count(), 0)
    iNS.SetByPath("enabled", true)
    -- red under: the board's message, which nobody hears while the bus stands down, as the only thing that counts anew
    assertEqual(w.title(), "0 new")
    assertEqual(iNS.Fresh.Count() + #iNS.Fresh.Tags() + #iNS.Fresh.Latest(10), 0)
end)

test("broker: off at the login it says so", function()
    local iNS = fresh()
    assertTrue(iNS.Broker.Object() ~= nil)
    local jNS = T.bootAddon()
    jNS.db.profile.enabled = false
    jNS.db.profile.skin.pickerSeen = true
    jNS.addon:OnEnable()
    assertEqual(jNS.Broker.Object().text, " off")
end)

test("broker: no library, no error", function()
    local iNS, w, m = fresh({ noLibrary = true })
    assertEqual(iNS.Broker.Object(), nil)
    local before = #m.__timers()
    w.say("sampleware 2g")
    assertEqual(#m.__timers(), before, "nothing shows it, so nothing waits")
    w.tick()
    iNS.Broker.Paint()
    iNS.Broker.NextView()
    iNS.SetByPath("enabled", false)
    iNS.SetByPath("enabled", true)
    assertEqual(iNS.Fresh.Count(), 1)
end)

test("broker: test mode's ads and none of them after", function()
    local iNS, w = fresh()
    set(iNS, "view", "latest")
    for _, kind in ipairs(iNS.Notify.KINDS) do set(iNS, "alerts." .. kind, false) end
    w.say("sampleware 2g")
    w.tick()
    iNS.ToggleTestMode()
    w.tick()
    -- red under: made-up ads that nothing says are made up
    assertEqual(w.title():match("^TEST  (%d+) "), tostring(iNS.Fresh.Count()))
    assertEqual(w.title():find("sampleware", 1, true), nil)
    iNS.ToggleTestMode()
    -- red under: a title that keeps a made-up ad, whose number is one of the player's own
    assertEqual(w.plain(), "1 Mocka: sampleware 2g")
end)

test("broker: another profile has a title of its own, and a change of skin colors it", function()
    local iNS, w = fresh()
    w.say("sampleware 2g")
    w.tick()
    set(iNS, "view", "tags")
    w.tick()
    assertEqual(w.plain(), "Ware 1")
    iNS.MaybeShowSkinPicker = function() end      -- a new profile's, which would turn test mode on
    iNS.db:SetProfile("Sample")
    w.tick()
    assertEqual(w.title(), "1 new")
    set(iNS, "view", "latest")
    w.tick()
    for _, option in ipairs(iNS.SKIN_OPTIONS) do
        iNS.ApplySkinChoice("ka0s", option.value)
        w.tick()
        assertEqual(w.title(), "1 " .. code(iNS.SkinColor("text.heading")) .. "Mocka|r: sampleware 2g", option.value)
        local object, r, g, b = iNS.Broker.Object(), iNS.Float.PictureColor()
        assertTrue(object.iconR == r and object.iconG == g and object.iconB == b, option.value)
    end
end)

-- red under: a menu opened for UIParent, which every press is over, so that none is outside the menu
test("broker: a menu at the pointer goes at a press outside it, not at one on it", function()
    local iNS, w, m = fresh()
    local real, menu, over = iNS.ContextMenu, nil, false
    iNS.ContextMenu = function(...) menu = real(...) return menu end
    rawset(m.UIParent, "IsMouseOver", function() return true end)
    m.GetCursorPosition = function() return 400, 300 end
    local row = m.CreateFrame("Button", nil, m.UIParent)
    rawset(row, "IsMouseOver", function() return true end)
    w.say("WTS sampleware")
    w.tick()
    iNS.Window.Show()
    for name, open in pairs({ broker = function() w.click("RightButton") end, switches = iNS.Float.OpenSwitches,
        ad = function() iNS.Board.OpenMenu(row, iNS.Board.Items()[1]) end }) do
        menu = nil
        open()
        rawset(menu, "IsMouseOver", function() return over end)
        over = true
        m.__fire("GLOBAL_MOUSE_DOWN", "LeftButton")
        assertTrue(menu:IsShown(), name .. ": the pick has still to come")
        over = false
        m.__fire("GLOBAL_MOUSE_DOWN", "LeftButton")
        assertFalse(menu:IsShown(), name)
        open()
        assertTrue(menu:IsShown(), name .. ": opens again")
        iNS.CloseMenu()
    end
end)
