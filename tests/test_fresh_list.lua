-- tests/test_fresh_list.lua — the list of what is new that opens on a floating button (modules/FreshList.lua): its chips and its
-- ads, what a click on each does, how long it stays, and where it opens. Every line and name is made up.
local T = _G.CS_TEST
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse
local Chat = dofile("tests/chat_client.lua")

local TAGS = { { id = "ware", name = "Ware", color = "f0a940", order = 1, chat = "hide" },
               { id = "gem", name = "Gem", color = "5fd07a", order = 2, chat = "hide" } }
local RULES = { { id = "ware", name = "Ware rule", when = "sampleware", tags = { "ware" } },
                { id = "gem", name = "Gem rule", when = "moongem", tags = { "gem" } } }

-- An enabled addon with two rules, in a client whose clock is `w.at`. `w.say` says a line in trade, `w.tick` lets every timer
-- that waits run once, `w.waits` counts those of the list.
local function fresh()
    local w = { at = 1000000, line = 0 }
    local iNS, m = T.newAddon({ mock = function(m)
        Chat.install(m)
        m.GetServerTime = function() return w.at end
        m.GetTime = function() return w.at end
        m.UnitGUID = function() return "Player-1-00000001" end
        local create = m.CreateFrame
        m.CreateFrame = function(...)
            local f = create(...)
            rawset(f, "SetPoint", function(self, ...) self.__at = { ... } end)
            rawset(f, "GetHeight", function(self) return self.__high or 0 end)
            rawset(f, "SetHeight", function(self, height) self.__high = height end)
            return f
        end
    end })
    local S = iNS.SHIPPED
    S.shared, S.forever, S.retail = { tags = TAGS, lists = {}, rules = RULES }, {}, {}
    iNS.addon:OnInitialize()
    iNS.db.profile.skin.pickerSeen = true
    iNS.db.global.welcomed = true
    iNS.addon:OnEnable()
    iNS.Float.Sync()      -- what the frame after the login does
    function w.say(text, sender)
        w.line = w.line + 1
        m.__fire("CHAT_MSG_CHANNEL", text, (sender or "Mocka") .. "-Samplerealm", "", "2. Trade - Sampletown", "", "", 2, 2,
            "Trade - Sampletown", 0, w.line, "Player-1-0000000A", 0, false)
    end
    function w.tick() m.__fireTimers() end
    function w.waits()
        local n = 0
        for _, t in ipairs(m.__timers()) do
            if t.delay == iNS.FreshList.GRACE_S then n = n + 1 end
        end
        return n
    end
    w.ring = iNS.Float.Frame("ring")
    return iNS, w, m
end

local function set(iNS, path, value) assertEqual(iNS.SetByPath("float." .. path, value), true, path) end
local function enter(f) f:GetScript("OnEnter")(f) end
local function leave(f) f:GetScript("OnLeave")(f) end
local function click(f) f:GetScript("OnClick")(f, "LeftButton") end
local function lines(iNS)
    local out = {}
    for _, line in ipairs(iNS.FreshList.Frame().lines) do if line:IsShown() then out[#out + 1] = line end end
    return out
end
local function chips(iNS)
    local out = {}
    for i, chip in ipairs(iNS.FreshList.Frame().chips.shown) do out[i] = chip.text:GetText() end
    return table.concat(out, ", ")
end
local function sayMany(w, n)
    for i = 1, n do w.say("sampleware " .. ("q"):rep(i * 3), "Mock" .. i) end
    w.tick()
end

test("list: chips busiest first, then the latest ads with who and when", function()
    local iNS, w = fresh()
    w.say("sampleware 2g")
    w.at = w.at + 120
    w.say("|cffff0000|Hitem:1::::|h[Moongem]|h|r |TInterface\\x:0|t {star} for sale", "Mockb")
    w.at = w.at + 240
    w.say("another moongem here", "Mockc")
    w.tick()
    enter(w.ring)
    assertTrue(iNS.FreshList.IsOpen(w.ring))
    assertTrue(iNS.FreshList.Frame():IsShown())
    assertEqual(chips(iNS), "Gem 2, Ware 1")
    local out = {}
    for i, line in ipairs(lines(iNS)) do
        out[i] = line.name:GetText() .. " (" .. line.tag:GetText() .. "): " .. line.text:GetText() .. " / " .. line.age:GetText()
    end
    assertEqual(table.concat(out, "; "), "Mockc (Gem): another moongem here / now; Mockb (Gem): [Moongem] for sale / 4m; Mocka (Ware): sampleware 2g / 6m",
        "the newest first, no color, link, picture or sign")
    local list = iNS.FreshList.Frame()
    assertEqual(list.title:GetText() .. ", " .. list.new:GetText(), "Latest ads, 3 new")
    assertTrue(iNS.FreshList.WIDTH <= 380)
    -- one that comes while it is open
    w.say("third moongem of the day", "Mockd")
    w.tick()
    assertEqual(chips(iNS), "Gem 3, Ware 1")
    assertEqual(#lines(iNS), 4)
end)

test("list: the name and the tag share the line, and only a name too long for it is cut", function()
    local iNS, w = fresh()
    w.say("sampleware 2g")
    w.tick()
    enter(w.ring)
    local line, wide = lines(iNS)[1], {}
    local function measure(name, tag)
        rawset(line.name, "GetUnboundedStringWidth", function() return name end)
        rawset(line.tag, "GetUnboundedStringWidth", function() return tag end)
        rawset(line.name, "SetWidth", function(_, width) wide.name = width end)
        rawset(line.tag, "SetWidth", function(_, width) wide.tag = width end)
        iNS.FreshList.Repaint()
        return wide.name .. " " .. wide.tag
    end
    assertEqual(measure(80, 50), "81 51")
    -- red under: a tag or an age that a long name runs into
    measure(900, 50)
    assertTrue(wide.tag == 51 and wide.name < 380 - 51 - 34, wide.name)
    measure(900, 900)
    assertTrue(wide.name > 100 and wide.name + wide.tag < 380 - 34, wide.name .. " " .. wide.tag)
end)

test("list: the title, the tags and the hint stand on the skin's own bands, and on a line where it has none", function()
    local iNS, w = fresh()
    w.say("sampleware 2g")
    w.tick()
    local skinColor, without = iNS.SkinColor, nil
    iNS.SkinColor = function(name) if name ~= without then return skinColor(name) end end
    enter(w.ring)
    local list = iNS.FreshList.Frame()
    local colors, alpha = {}, {}
    for _, key in ipairs({ "head", "sub", "base", "under", "rule", "foot" }) do
        rawset(list[key], "SetColorTexture", function(_, ...) colors[key] = table.concat({ ... }, " ", 1, 3) end)
        rawset(list[key], "SetAlpha", function(_, a) alpha[key] = a end)
    end
    local function look()
        iNS.SkinRepaint()
        return ("%d%d%d %d%d%d"):format(alpha.head, alpha.sub, alpha.base, alpha.under, alpha.rule, alpha.foot)
    end
    assertEqual(look(), "111 000")
    for key, token in pairs({ head = "title.bg", sub = "list.header.bg", base = "foot.bg" }) do
        assertEqual(colors[key], table.concat({ skinColor(token) }, " ", 1, 3), token)
    end
    assertTrue(list.sub:IsShown())
    without = "list.header.bg"
    assertEqual(look(), "101 010")
    -- no tags, no band for them
    iNS.FreshList.Enter(w.ring, { ads = 5 })
    assertFalse(list.sub:IsShown())
end)

test("list: plain talk is not on it and does not count as new", function()
    local iNS, w = fresh()
    w.say("good morning everyone")
    w.say("sampleware 2g", "Mockb")
    w.tick()
    enter(w.ring)
    assertEqual(#lines(iNS) .. " " .. iNS.Fresh.Count(), "1 1")
    assertEqual(iNS.Store.Count(), 2, "though it is on the board")
end)

test("list: a chip opens the board on its tag and clears that number only", function()
    local iNS, w = fresh()
    w.say("sampleware 2g")
    w.say("a moongem", "Mockb")
    w.say("another moongem here", "Mockc")
    w.tick()
    enter(w.ring)
    click(iNS.FreshList.Frame().chips.shown[1])
    assertTrue(iNS.Board.OnScreen())
    assertEqual(iNS.Board.Picked().tag, "gem")
    assertFalse(iNS.FreshList.IsOpen(w.ring), "a click closes it")
    assertFalse(iNS.FreshList.Frame():IsShown())
    assertEqual(iNS.Fresh.Count(), 1)
    iNS.Window.Hide()
    enter(w.ring)
    assertEqual(chips(iNS), "Ware 1")
    assertEqual(#lines(iNS), 3, "the latest ads stay")
end)

test("list: an ad opens the board at that ad", function()
    local iNS, w = fresh()
    w.say("sampleware 2g")
    w.say("a moongem", "Mockb")
    w.tick()
    enter(w.ring)
    click(lines(iNS)[2])
    assertTrue(iNS.Board.OnScreen())
    assertEqual(iNS.Board.Picked().row, 1)
    assertFalse(iNS.FreshList.IsOpen(w.ring))
end)

test("list: it stays while the mouse crosses, and closes 0.3 s after", function()
    local iNS, w = fresh()
    w.say("sampleware 2g")
    w.tick()
    enter(w.ring)
    local list = iNS.FreshList.Frame()
    assertEqual(iNS.FreshList.GRACE_S, 0.3)
    assertEqual(w.waits(), 0)
    leave(w.ring)
    assertTrue(list:IsShown(), "in the gap")
    assertEqual(w.waits(), 1)
    -- over the gap, and from part to part of the list
    for _, part in ipairs({ list, list.chips.shown[1], lines(iNS)[1] }) do
        enter(part)
        assertEqual(w.waits(), 0)
        w.tick()
        assertTrue(iNS.FreshList.IsOpen(w.ring))
        leave(part)
        assertEqual(w.waits(), 1)
    end
    enter(w.ring)
    assertEqual(w.waits(), 0, "back on the ring")
    leave(w.ring)
    -- red under: a part that went from under the mouse and told of no way back onto the list
    local over = true
    rawset(list, "IsMouseOver", function() return over end)
    w.tick()
    assertTrue(list:IsShown())
    assertEqual(w.waits(), 1)
    over = false
    w.tick()
    assertFalse(list:IsShown())
    assertFalse(iNS.FreshList.IsOpen(w.ring))
    assertEqual(w.waits(), 0)
end)

test("list: under the mouse the lines and the chips keep their places, and what went leaves its own empty", function()
    local iNS, w = fresh()
    w.say("sampleware 2g")
    w.say("a moongem", "Mockb")
    w.say("other sampleware 3g", "Mockc")
    w.tick()
    enter(w.ring)
    local list, over = iNS.FreshList.Frame(), true
    rawset(list, "IsMouseOver", function() return over end)
    leave(w.ring)
    enter(list)
    local line, chip = lines(iNS)[2], list.chips.shown[1]
    assertEqual(line.text:GetText(), "a moongem")
    assertEqual(chips(iNS), "Ware 2, Gem 1")
    local high = list.__high
    w.at = w.at + 120
    for i, text in ipairs({ "another moongem here", "third moongem of the day" }) do w.say(text, "Mockd" .. i) end
    w.tick()
    -- red under: a click that lands on what came in under the mouse
    assertEqual(line.text:GetText(), "a moongem")
    assertEqual(line.age:GetText(), "2m", "its age goes on")
    assertEqual(chips(iNS), "Ware 2, Gem 3", "the numbers go on, in the same places")
    assertEqual(#lines(iNS), 3)
    assertEqual(list.__high, high)
    -- a tag that counts no more, and with it its ads
    iNS.Judge.SetTagChat("ware", "block")
    w.tick()
    assertFalse(chip:IsShown())
    assertEqual(#lines(iNS), 1)
    assertTrue(lines(iNS)[1] == line, "the one under the mouse did not move")
    click(line)
    assertEqual(iNS.Board.Picked().row, 2)
    iNS.Window.Hide()
    -- the mouse off the list: all that waited comes in
    enter(w.ring)
    assertEqual(#lines(iNS), 3)
    assertEqual(lines(iNS)[1].text:GetText(), "third moongem of the day")
    over = false
    w.say("fourth moongem", "Mocke")
    w.tick()
    assertEqual(#lines(iNS), 4)
end)

test("list: it does not go over from one board to another", function()
    local iNS, w = fresh()
    w.say("sampleware 2g")
    w.tick()
    enter(w.ring)
    rawset(iNS.FreshList.Frame(), "IsMouseOver", function() return true end)
    -- red under: a line held under the mouse whose number is another ad's on test mode's board
    iNS.ToggleTestMode()
    assertFalse(iNS.FreshList.IsOpen(w.ring))
    iNS.ToggleTestMode()
end)

test("list: it stays while the mouse is on an alert dot of the ring", function()
    local iNS, w = fresh()
    iNS.Judge.SetTagAlert("ware", true)
    w.say("sampleware 2g")
    w.tick()
    local dot = w.ring.dots.wanted
    enter(w.ring)
    leave(w.ring)      -- as the client tells it when the mouse comes on a button that lies on the ring
    enter(dot)
    assertEqual(w.waits(), 0)
    assertTrue(iNS.FreshList.IsOpen(w.ring))
    assertTrue(w.ring.hot)
    leave(dot)
    assertEqual(w.waits(), 1)
    w.tick()
    assertFalse(iNS.FreshList.IsOpen(w.ring))
end)

test("list: the ring stays lit while it is open", function()
    local iNS, w = fresh()
    local alpha
    w.ring.fader = { SetRestingAlpha = function(_, a) alpha = a end }
    w.at = w.at + 31
    w.tick()
    assertEqual(alpha, iNS.Float.QUIET)
    enter(w.ring)
    assertEqual(alpha, 1)
    leave(w.ring)
    assertEqual(alpha, 1, "the mouse is on its way to the list")
    w.tick()
    assertEqual(alpha, iNS.Float.QUIET)
end)

test("list: an ad that went while it is open is dropped, and a click on it raises nothing", function()
    local iNS, w = fresh()
    w.say("sampleware 2g")
    w.at = w.at + iNS.db.global.keep - 10
    w.say("a moongem", "Mockb")
    w.tick()
    enter(w.ring)
    assertEqual(#lines(iNS), 2)
    local gone = lines(iNS)[2]
    w.at = w.at + 20
    iNS.Store.Prune(w.at)
    -- before the next draw it is still there to click
    click(gone)
    assertFalse(iNS.FreshList.IsOpen(w.ring))
    assertTrue(iNS.Board.OnScreen(), "the board as it is")
    iNS.Window.Hide()
    enter(w.ring)
    assertEqual(#lines(iNS), 1)
    w.at = w.at + iNS.db.global.keep
    iNS.Store.Prune(w.at)
    w.tick()
    assertEqual(#lines(iNS), 0, "while it is open")
    assertEqual(chips(iNS), "")
end)

test("list: ten ads to start, and as many as are set", function()
    local iNS, w = fresh()
    sayMany(w, 18)
    local function listed()
        enter(w.ring)
        local n = #lines(iNS)
        leave(w.ring)
        w.tick()
        return n
    end
    assertEqual(listed(), 10)
    for _, n in ipairs({ 15, 5, 3 }) do
        set(iNS, "ring.peek", n)
        assertEqual(listed(), n)
    end
end)

test("list: nothing new, no chips", function()
    local iNS, w = fresh()
    enter(w.ring)
    local list = iNS.FreshList.Frame()
    assertEqual(list.hint:GetText(), iNS.L["Waiting for ads"], "before the first ad")
    leave(w.ring)
    w.tick()
    w.say("sampleware 2g")
    w.tick()
    iNS.Tabs.Open("board")
    iNS.Window.Hide()
    enter(w.ring)
    assertEqual(chips(iNS), "")
    assertFalse(list.chips:IsShown())
    assertFalse(list.rule:IsShown())
    assertEqual(#lines(iNS), 1)
    assertTrue(list.hint:GetText() ~= iNS.L["Waiting for ads"])
end)

test("list: the line under it names only what can be clicked", function()
    local iNS, w = fresh()
    w.say("sampleware 2g")
    w.tick()
    local function hint(tags, ads)
        iNS.FreshList.Close()
        iNS.FreshList.Enter(w.ring, { tags = tags, ads = ads, place = "under" })
        return iNS.FreshList.Frame().hint:GetText()
    end
    assertEqual(hint(true, 10), "Click a tag or an ad to open the board on it.")
    assertEqual(hint(true, 0), "Click a tag to open the board on it.")
    assertEqual(hint(false, 10), "Click an ad to open the board on it.")
    -- held under the mouse as well
    rawset(iNS.FreshList.Frame(), "IsMouseOver", function() return true end)
    iNS.FreshList.Repaint()
    assertEqual(iNS.FreshList.Frame().hint:GetText(), "Click an ad to open the board on it.")
end)

test("list: closed by the stand-down, and no timer is left", function()
    local iNS, w, m = fresh()
    w.say("sampleware 2g")
    w.tick()
    enter(w.ring)
    leave(w.ring)
    assertEqual(w.waits(), 1)
    iNS.SetByPath("enabled", false)
    assertFalse(iNS.FreshList.Frame():IsShown())
    assertEqual(w.waits(), 0)
    assertEqual(#m.__timers(), 0)
    -- red under: a display of another addon that still hears the mouse
    iNS.FreshList.Enter(w.ring, { tags = true, ads = 10, place = "under" })
    assertFalse(iNS.FreshList.IsOpen(w.ring))
    -- and with what it hangs on
    iNS.SetByPath("enabled", true)
    w.tick()
    enter(w.ring)
    assertTrue(iNS.FreshList.IsOpen(w.ring))
    set(iNS, "ring.on", false)
    assertFalse(iNS.FreshList.IsOpen(w.ring), "at once, not once it has faded")
    set(iNS, "ring.on", true)
    enter(w.ring)
    w.ring:GetScript("OnHide")(w.ring)
    assertFalse(iNS.FreshList.IsOpen(w.ring))
    assertEqual(w.waits(), 0)
end)

test("list: with peek at none the ring opens none", function()
    local iNS, w = fresh()
    w.say("sampleware 2g")
    w.tick()
    set(iNS, "ring.peek", 0)
    enter(w.ring)
    assertFalse(iNS.FreshList.IsOpen(w.ring))
    assertEqual(iNS.FreshList.Frame(), nil)
end)

test("list: a click on the ring or a drag of it closes the list", function()
    local iNS, w = fresh()
    enter(w.ring)
    click(w.ring)
    assertFalse(iNS.FreshList.IsOpen(w.ring))
    enter(w.ring)
    w.ring:GetScript("OnDragStart")(w.ring)
    assertFalse(iNS.FreshList.IsOpen(w.ring))
end)

test("list: one frame for all, and only the one it is open on can close it", function()
    local iNS, w, m = fresh()
    sayMany(w, 4)
    enter(w.ring)
    local list, other = iNS.FreshList.Frame(), m.CreateFrame("Button")
    iNS.FreshList.Enter(other, { tags = false, ads = 3, place = "center" })
    assertTrue(iNS.FreshList.Frame() == list)
    assertTrue(iNS.FreshList.IsOpen(other))
    assertFalse(iNS.FreshList.IsOpen(w.ring))
    assertEqual(#lines(iNS), 3)
    assertFalse(list.chips:IsShown(), "tags not asked for")
    iNS.FreshList.Leave(w.ring)
    assertEqual(w.waits(), 0)
    iNS.FreshList.Leave(other)
    assertEqual(w.waits(), 1)
    iNS.FreshList.Enter(other, { tags = true, ads = 0, place = "center" })
    assertEqual(#lines(iNS), 0, "ads not asked for")
    assertTrue(list.chips:IsShown())
    assertFalse(list.rule:IsShown())
end)

test("list: it opens where there is room, toward the middle for a bar", function()
    local iNS, w, m = fresh()
    local scr = dofile("tests/_kit/mock_screen.lua")(m, { width = 1600, height = 1000 })
    sayMany(w, 10)
    local function opens(place, left, bottom, scale)
        local at = scr.frame({ left = left, bottom = bottom, width = 56, height = 56, scale = scale })
        iNS.FreshList.Enter(at, { tags = true, ads = 10, place = place })
        local p = iNS.FreshList.Frame().__at
        assertTrue(p[2] == at)
        return p[1] .. " " .. p[3]
    end
    assertEqual(opens("under", 400, 600), "TOP BOTTOM")
    assertEqual(opens("under", 400, 60), "BOTTOM TOP")
    -- red under: the anchor's own units taken for the screen's
    assertEqual(opens("under", 400, 250, 2), "TOP BOTTOM")
    assertEqual(opens("center", 10, 940), "TOPLEFT BOTTOMLEFT")
    assertEqual(opens("center", 1500, 4), "BOTTOMRIGHT TOPRIGHT")
    -- a place the client hides, or none
    m.issecretvalue = T.isSecret
    local at = scr.frame({ width = 56, height = 56 })
    rawset(at, "GetBottom", function() return T.secret(5) end)
    iNS.FreshList.Enter(at, { tags = true, ads = 10, place = "center" })
    assertEqual(iNS.FreshList.Frame().__at[1], "TOP")
    scr.restore()
end)

test("list: who said it is in the color of their class, on the list, the ticker, its card and in the broker's title", function()
    local iNS, w, m = fresh()
    m.RAID_CLASS_COLORS = { MAGE = { r = 0, g = 0.5, b = 1 } }
    m.GetPlayerInfoByGUID = function() return "", "MAGE" end
    local Float, at = iNS.Float, {}
    local set3 = iNS.UI.SetName
    iNS.UI.SetName = function(label, name, class) at[label] = name .. " " .. tostring(class) return set3(label, name, class) end
    set(iNS, "ticker.on", true)
    w.say("sampleware 2g")
    w.tick()
    local ticker = Float.Frame("ticker")
    enter(w.ring)
    assertEqual(at[lines(iNS)[1].name], "Mocka MAGE")
    assertEqual(at[ticker.name], "Mocka MAGE")
    iNS.AdCard.Enter(ticker)
    assertEqual(at[iNS.AdCard.Frame().name], "Mocka MAGE")
    for _, row in pairs(iNS.Fresh.Latest(1)) do assertEqual(row.class, "MAGE") end
end)
