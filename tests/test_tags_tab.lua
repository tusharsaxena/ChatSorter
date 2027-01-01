-- tests/test_tags_tab.lua — the Tags tab (each tag's chat setting, adding, changing, moving and removing one, the list of
-- other addons, the languages) and the Muted tab. Every line, player, addon and tag here is made up.
local T = _G.CS_TEST
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local Chat = dofile("tests/chat_client.lua")

-- An enabled addon that ships four tags and four rules, with the window open on a tab. Its edit boxes hold their text,
-- which the kit's do not, and a slider its value. `filter` ships the language filter's tag as well, on a client with chat.
local function fresh(tab, filter)
    local asked = {}
    local iNS, m = T.newAddon({ mock = function(mock)
        if filter then Chat.install(mock) end
        local create = mock.CreateFrame
        mock.CreateFrame = function(kind, ...)
            local f = create(kind, ...)
            if kind == "Slider" then
                rawset(f, "SetValue", function(self, v) self.value = v end)
                rawset(f, "GetValue", function(self) return self.value end)
            end
            if kind == "EditBox" then
                local held = ""
                rawset(f, "GetText", function() return held end)
                rawset(f, "SetText", function(self, text)
                    held = text
                    local fn = self:GetScript("OnTextChanged")
                    if fn then fn(self, false) end
                end)
            end
            return f
        end
        mock.StaticPopup_Show = function(_, text, _, data) asked[#asked + 1] = { text = text, go = data } end
        mock.ColorPickerFrame = { SetupColorPickerAndShow = function(self, info) self.info = info end,
                                  GetColorRGB = function(self) return unpack(self.rgb) end }
    end })
    local S = iNS.SHIPPED
    S.shared, S.forever, S.retail = {
        tags = { { id = "ware", name = "Ware", color = "f0a940", order = 10, chat = "hide" },
                 { id = "gem", name = "Gem", color = "5fd07a", order = 20, chat = "hide" },
                 { id = "spam", name = "Spam", color = "ff7a6b", order = 30, chat = "block" },
                 { id = "addons", name = "Addons", color = "a9b4c2", order = 40, chat = "hide" } },
        lists = {},
        rules = { { id = "wares", name = "Wares", when = "wts", tags = { "ware" } },
                  { id = "gems", name = "Gems", when = "gem", tags = { "gem" } },
                  { id = "both", name = "Both", when = "gemware", tags = { "gem", "ware" } },
                  { id = "off", name = "Off", when = "gemdust", tags = { "gem" }, enabled = false } },
    }, {}, {}
    if filter then S.shared.tags[5] = { id = "languages", name = "Other languages", color = "8fa3b8", order = 50, chat = "block" } end
    iNS.addon:OnInitialize()
    iNS.db.profile.skin.pickerSeen = true
    iNS.addon:OnEnable()
    iNS.Window.Show()
    iNS.Tabs.Select(tab or "tags")
    return iNS, m, asked
end

local function pane(iNS, tab) return iNS.Window.Frame().panes[tab or "tags"] end

-- The rows on show of a list that is given room.
local function rows(list)
    list.frame:__setGeom(640, 400)
    list:Resize()
    return list.rows
end
local function click(b)
    assertTrue(b:IsShown() and b:IsEnabled() ~= false, "a button that can be pressed")
    b:GetScript("OnClick")(b, "LeftButton")
end
local function typeIn(box, text)
    rawget(box, "SetText")(box, text)
    box:GetScript("OnTextChanged")(box, true)
end
local function enter(box, text)
    typeIn(box, text)
    box:GetScript("OnEnterPressed")(box)
end
-- What the save box of the open tag's name shows: "empty", "unsaved", "justSaved" or "saved".
local function state(m, box) return m.LibStub("LibKa0s-Widgets-1.0").SaveBoxState(box) end

local function file(iNS, sender, raw, tags, more, script)
    local msg = { sender = sender, raw = raw, channel = "trade", kind = "chat" }
    for k, v in pairs(more or {}) do msg[k] = v end
    return iNS.Store.File(msg, iNS.Clean.Text(raw), tags, iNS.Compat.ServerTime(), script)
end

local function tagNames(iNS)
    local out = {}
    for i, tag in ipairs(iNS.Rules.All("tags")) do out[i] = tag.name end
    return table.concat(out, ", ")
end

test("tags_setting_per_profile", function()
    local iNS = fresh()
    file(iNS, "Mocka", "wts sample", { "ware" })
    iNS.TagsTab.Repaint()
    local row = rows(pane(iNS).tags)[1]
    assertEqual(row.chips.shown[1].text:GetText() .. " " .. row.ads:GetText(), "Ware 1")
    assertTrue(row.chat.buttons.hide.on, "where the tag starts")
    click(row.chat.buttons.show)
    assertTrue(row.chat.buttons.show.on and not row.chat.buttons.hide.on)
    assertEqual(iNS.Judge.TagChat("ware"), "show")
    click(row.alert)
    assertTrue(iNS.Judge.TagAlert("ware") and row.alert.on)
    -- another profile has settings of its own, and the same tags
    iNS.Rules.Save("tags", { name = "Mine" })
    iNS.db:SetProfile("Mock bank")
    iNS.HideSkinPicker()
    assertEqual(iNS.Judge.TagChat("ware"), "hide")
    assertFalse(iNS.Judge.TagAlert("ware"))
    assertTrue(row.chat.buttons.hide.on and not row.alert.on, "the open tab follows")
    assertEqual(tagNames(iNS), "Ware, Gem, Spam, Addons, Mine")
    iNS.db:SetProfile("Default")
    assertEqual(iNS.Judge.TagChat("ware"), "show")
    -- the alert stays when the chat setting goes back to its start
    iNS.Judge.SetTagChat("ware", "hide")
    assertTrue(iNS.Judge.TagAlert("ware"))
    iNS.Judge.SetTagAlert("ware", false)
    assertEqual(next(iNS.db.profile.tags), nil, "only what differs is saved")
end)

test("tags_delete_cleans_up", function()
    local iNS, _, asked = fresh()
    local R, S = iNS.Rules, iNS.Store
    local one = file(iNS, "Mocka", "gem one", { "gem" })
    local two = file(iNS, "Mockb", "gemware two", { "ware", "gem" })
    S.SetTags(one.id, { "gem" })
    iNS.TagsTab.Open("gem")
    local p = pane(iNS).edit
    click(p.remove)
    assertTrue(asked[1].text:find("no other tag: 1", 1, true) ~= nil, "it says how many rules are switched off: " .. asked[1].text)
    assertTrue(R.Get("tags", "gem") ~= nil, "nothing yet")
    asked[1].go()
    -- the rules lose it; one left with none is switched off and still there
    assertEqual(table.concat(R.Get("rules", "both").tags, " ") .. " " .. tostring(R.Get("rules", "both").enabled), "ware true")
    assertEqual(#R.Get("rules", "gems").tags, 0)
    assertEqual(R.Get("rules", "gems").enabled, false)
    assertEqual(#R.Match(iNS.Clean.Text("gem")), 0)
    -- and so do the ads, which stay on the board and take a rule's tags again
    assertEqual(table.concat(two.tags, " "), "ware")
    assertEqual(#one.tags, 0)
    assertEqual(#S.Query() .. " " .. #S.Query({ tag = S.UNFILTERED }), "1 1", "the one without a tag is under Unfiltered")
    assertEqual(S.TagCounts().gem, nil)
    file(iNS, "Mocka", "gem one", { "ware" })
    assertEqual(table.concat(one.tags, " "), "ware")
    -- a rule cannot be switched on without a tag, and with another one it works again
    local d = iNS.Draft.Open("rules", "gems")
    local ok, why = iNS.Draft.SetEnabled(d, true)
    assertTrue(not ok and why ~= nil)
    iNS.Draft.FlipTag(d, "ware")
    assertTrue(d.item.enabled)
    iNS.Draft.FlipTag(d, "ware")
    assertFalse(d.item.enabled)
    -- a shipped tag can be put back: the rules have it again, and one that was off before stays off
    click(p.back)
    assertEqual(tagNames(iNS), "Ware, Gem, Spam, Addons")
    assertEqual(R.Get("rules", "gems").enabled, true)
    assertEqual(R.Get("rules", "off").enabled, false)
    assertEqual(#R.Match(iNS.Clean.Text("gem")), 1)
    -- one's own is gone for good, with its setting on every profile
    local id = R.Save("tags", { name = "Mine" })
    iNS.Judge.SetTagChat(id, "show")
    iNS.db:SetProfile("Mock bank")
    iNS.HideSkinPicker()
    iNS.Judge.SetTagChat(id, "block")
    R.Remove("tags", id)
    for _, profile in pairs(iNS.db.sv.profiles) do assertEqual(profile.tags and profile.tags[id], nil) end
end)

test("tags_switching_a_held_rule", function()
    local iNS = fresh()
    local R = iNS.Rules
    R.Remove("tags", "gem")
    -- a change that is saved meanwhile does not switch it off for good
    local rule = R.Copy("rules", "gems")
    rule.name = "Stones"
    R.Save("rules", rule)
    R.Reset("tags", "gem")
    assertEqual(R.Get("rules", "gems").name .. " " .. tostring(R.Get("rules", "gems").enabled), "Stones true")
    -- given another tag and then switched off by the player, it stays off
    R.Remove("tags", "gem")
    local d = iNS.Draft.Open("rules", "gems")
    iNS.Draft.FlipTag(d, "ware")
    iNS.Draft.SetEnabled(d, false)
    assertTrue(iNS.Draft.Save(d) ~= nil)
    R.Reset("tags", "gem")
    assertEqual(R.Get("rules", "gems").enabled, false)
end)

test("tags_reorder", function()
    local iNS = fresh()
    local R = iNS.Rules
    iNS.TagsTab.Open("spam")
    local p = pane(iNS).edit
    click(p.up)
    assertEqual(tagNames(iNS), "Ware, Spam, Gem, Addons")
    assertEqual(iNS.db.global.content.tags.gem, nil, "only the tag that was moved is changed")
    click(p.up)
    assertEqual(tagNames(iNS), "Spam, Ware, Gem, Addons")
    assertFalse(p.up:IsEnabled(), "it is the first")
    assertFalse(R.Move("spam", -1))
    for _ = 1, 3 do click(p.down) end
    assertEqual(tagNames(iNS), "Ware, Gem, Addons, Spam")
    assertFalse(p.down:IsEnabled())
    -- two with the same place, as an update may bring, can still be told apart
    for _, id in ipairs({ "gem", "addons" }) do
        local tag = R.Copy("tags", id)
        tag.order = 20
        R.Save("tags", tag)
    end
    assertEqual(tagNames(iNS), "Ware, Addons, Gem, Spam")
    assertTrue(R.Move("spam", -1))
    assertEqual(tagNames(iNS), "Ware, Addons, Spam, Gem")
    -- back and forth many times
    for _ = 1, 200 do R.Move("spam", -1) R.Move("spam", 1) end
    assertEqual(tagNames(iNS), "Ware, Addons, Spam, Gem")
end)

test("tags_new_and_changed", function()
    local iNS, m, asked = fresh()
    local R, tab = iNS.Rules, iNS.TagsTab
    local p = pane(iNS)
    click(p.new)
    click(p.new)
    assertEqual(tagNames(iNS), "Ware, Gem, Spam, Addons, New tag, New tag 2")
    local e = p.edit
    assertEqual(e.name:GetText(), "New tag 2", "the new one is open")
    local id = tab.OpenId()
    enter(e.name, " Sample |tag ")
    assertEqual(R.Get("tags", id).name, "Sample  tag")
    enter(e.name, "ware")
    assertEqual(R.Get("tags", id).name, "Sample  tag", "there is one with that name")
    assertTrue(e.note:GetText() ~= "")
    assertEqual(e.name:GetText(), "ware", "and what was typed is still there")
    e.name:GetScript("OnEscapePressed")(e.name)
    assertEqual(e.name:GetText(), "Sample  tag")
    assertEqual(e.note:GetText(), "", "the reason goes with it")
    tab.Open("ware")
    -- the color, tried out and then taken back
    click(e.color)
    local picker = m.ColorPickerFrame
    assertEqual(math.floor(picker.info.r * 255 + 0.5), 0xf0)
    picker.rgb = { 1, 0, 0.5 }
    picker.info.swatchFunc()
    m.__fireTimers()
    assertEqual(R.Get("tags", "ware").color, "ff0080")
    picker.info.cancelFunc()
    assertEqual(R.Get("tags", "ware").color, "f0a940")
    picker.info.swatchFunc()
    m.__fireTimers()
    click(e.reset)
    asked[1].go()
    assertEqual(R.Get("tags", "ware").color, "f0a940")
    -- red under: a color that comes after the tag was removed and puts it back
    R.Remove("tags", "ware")
    picker.info.swatchFunc()
    m.__fireTimers()
    assertEqual(R.Get("tags", "ware"), nil)
end)

test("tags_name_is_stored_on_enter_or_save_alone", function()
    local iNS, m = fresh()
    local R, tab, box = iNS.Rules, iNS.TagsTab, pane(iNS).edit.name
    assertEqual(tab.OpenId() .. " " .. state(m, box), "ware saved")
    typeIn(box, "Goods")
    assertEqual(state(m, box), "unsaved")
    -- red under: a box that stores as it is left, as the table is drawn again or as the window goes
    if box:GetScript("OnEditFocusLost") then box:GetScript("OnEditFocusLost")(box) end
    m.__fireTimers()
    tab.Repaint()
    tab.SetKind("addons")
    tab.SetKind("tags")
    iNS.Window.Hide()
    m.__fireTimers()
    iNS.Window.Show()
    assertEqual(R.Get("tags", "ware").name, "Ware")
    assertEqual(box:GetText() .. " " .. state(m, box), "Goods unsaved")
    click(box.save)
    assertEqual(R.Get("tags", "ware").name, "Goods")
    assertEqual(state(m, box), "justSaved")
    m.__fireTimers()
    assertEqual(state(m, box), "saved")
    -- a name that comes to the same is as good as stored
    enter(box, " Goods| ")
    assertEqual(box:GetText() .. " " .. R.Get("tags", "ware").name, "Goods Goods")
end)

test("tags_unsaved_name_stays_with_its_tag", function()
    local iNS, m, asked = fresh()
    local R, tab = iNS.Rules, iNS.TagsTab
    local e = pane(iNS).edit
    local box = e.name
    typeIn(box, "Goods")
    tab.Open("gem")
    assertEqual(box:GetText() .. " " .. state(m, box), "Gem saved", "another tag has its own")
    typeIn(box, "ware")
    click(box.save)
    -- red under: a refused name that is wiped, or a reason that is not said
    assertEqual(box:GetText() .. " " .. state(m, box), "ware unsaved")
    assertTrue(e.note:GetText():find("already", 1, true) ~= nil, e.note:GetText())
    tab.Open("ware")
    assertEqual(box:GetText() .. " " .. state(m, box), "Goods unsaved")
    enter(box, box:GetText())
    assertEqual(tagNames(iNS), "Goods, Gem, Spam, Addons", "each name went to its own tag")
    tab.Open("gem")
    click(box.save)
    assertEqual(tagNames(iNS), "Goods, ware, Spam, Addons", "the name is free by now")
    enter(box, "  ")
    assertEqual(R.Get("tags", "gem").name, "ware", "a tag has a name")
    -- a new tag, too, leaves it with the tag it was typed for
    typeIn(box, "Stones")
    tab.New()
    assertEqual(box:GetText(), "New tag")
    tab.Open("gem")
    assertEqual(box:GetText(), "Stones")
    -- put back as it came, or removed and put back: what was typed goes
    click(e.reset)
    asked[1].go()
    assertEqual(box:GetText() .. " " .. state(m, box), "Gem saved")
    typeIn(box, "Stones")
    click(e.remove)
    asked[2].go()
    click(e.back)
    assertEqual(box:GetText() .. " " .. state(m, box), "Gem saved")
    -- red under: a draft that only the Remove button drops; an import removes tags as well
    typeIn(box, "Stones")
    iNS.Rules.Remove("tags", "gem")
    tab.Repaint()
    click(e.back)
    assertEqual(box:GetText() .. " " .. state(m, box), "Gem saved")
end)

test("tags_name_with_a_bar", function()
    local iNS, m = fresh()
    local tag = iNS.Rules.Copy("tags", "ware")
    tag.name = "Two|parts"            -- as from a string somebody else made
    iNS.Rules.Save("tags", tag)
    iNS.TagsTab.Repaint()
    local box = pane(iNS).edit.name
    -- red under: a single bar, which begins a code of the client's
    assertEqual(box:GetText(), "Two||parts")
    assertEqual(state(m, box), "saved")
    enter(box, "Three||parts")
    assertEqual(iNS.Rules.Get("tags", "ware").name, "Three parts")
end)

test("addons_list_toggle", function()
    local iNS = fresh()
    local p = pane(iNS)
    file(iNS, nil, "sample report", { "addons" }, { kind = "addon", addon = "MockTalker" })
    click(p.kinds.buttons.addons)
    assertTrue(p.about:GetText():find("rules for other addons", 1, true) ~= nil, "it says what decides")
    local row = rows(p.addons)[1]
    assertEqual(row.name:GetText() .. " " .. row.ads:GetText(), "MockTalker 1")
    assertTrue(row.chat.buttons.hide.on, "hidden is the start")
    click(row.chat.buttons.show)
    assertEqual(iNS.AddonLines.Chat("MockTalker"), "show")
    assertTrue(row.chat.buttons.show.on and not row.chat.buttons.hide.on)
    click(row.chat.buttons.hide)
    assertEqual(iNS.AddonLines.Chat("MockTalker"), "hide")
    iNS.Judge.SetTagChat("addons", "show")
    iNS.TagsTab.Repaint()
    assertTrue(p.about:GetText():find("set to Show", 1, true) ~= nil, "the tag shows them all")
    iNS.Rules.Remove("tags", "addons")
    iNS.TagsTab.Repaint()
    assertTrue(p.about:GetText():find("removed", 1, true) ~= nil)
end)

test("tags: the Addons tag names the rules that give it, like any other", function()
    local iNS = fresh()
    local p = pane(iNS)
    iNS.TagsTab.Open("addons")
    assertTrue(p.edit.used:GetText():find("No rule gives this tag", 1, true) ~= nil)
    iNS.Rules.Save("rules", { name = "Sample lines", source = "addon", cond = { any = {}, none = {} }, tags = { "addons" } })
    iNS.TagsTab.Repaint()
    assertEqual(p.edit.used:GetText(), "Given by: Sample lines")
end)

test("tags: a tag that only rules for other addons give has a gray alert, which says why", function()
    local iNS, m = fresh()
    local function alert() return rows(pane(iNS).tags)[4].alert end
    local function tip()
        local said
        rawset(m.GameTooltip, "SetText", function(_, text) said = text end)
        rawset(m.GameTooltip, "AddLine", function(_, text) said = text end)
        alert():GetScript("OnEnter")(alert())
        return said or ""
    end
    click(alert())
    assertTrue(alert():IsEnabled() ~= false and alert().on, "no rule gives it: nothing is known yet")
    local id = iNS.Rules.Save("rules", { name = "Sample lines", source = "addon", cond = { any = {}, none = {} }, tags = { "addons" } })
    iNS.TagsTab.Repaint()
    assertTrue(iNS.Judge.OnlyAddons("addons"))
    assertFalse(alert():IsEnabled())
    assertFalse(alert().on, "nothing comes of it")
    assertTrue(tip():find("other addons", 1, true) ~= nil, tip())
    -- a rule for players that gives it too brings the switch back as it was
    iNS.Rules.Save("rules", { name = "Said", cond = iNS.RuleText.Parse("mock"), tags = { "addons" } })
    iNS.TagsTab.Repaint()
    assertFalse(iNS.Judge.OnlyAddons("addons"))
    assertTrue(alert():IsEnabled() and alert().on)
    assertTrue(tip():find("gold dot", 1, true) ~= nil, tip())
    iNS.Rules.Remove("rules", id)
    assertFalse(iNS.Judge.OnlyAddons("ware"))
    assertFalse(iNS.Judge.OnlyAddons("nobody"))
end)

test("tags: a tag of an addon rule that a player's ad has as well keeps its alert switch", function()
    local iNS = fresh()
    iNS.Rules.Save("rules", { name = "Sample lines", source = "addon", cond = { any = {}, none = {} }, tags = { "addons" } })
    iNS.Judge.SetTagAlert("addons", true)
    local function alert()
        iNS.TagsTab.Repaint()
        return rows(pane(iNS).tags)[4].alert
    end
    file(iNS, nil, "sample line", { "addons" }, { kind = "addon", addon = "SampleAddon" })
    assertFalse(alert():IsEnabled(), "an addon's own line changes nothing")
    local row = file(iNS, "Mocka", "wts sample", { "ware" })
    assertFalse(alert():IsEnabled())
    -- put on by hand it stays for the ad's repeats, and those raise the alert
    iNS.Store.SetTags(row.id, { "addons" })
    assertFalse(iNS.Judge.OnlyAddons("addons"))
    assertTrue(alert():IsEnabled() and alert().on)
    click(alert())
    assertFalse(iNS.Judge.TagAlert("addons"), "it can be turned off there")
    iNS.Store.SetTags(row.id, { "ware" })
    assertFalse(alert():IsEnabled())
end)

test("tags: the filter gives its tag to players, whatever rules there are for it", function()
    local iNS = fresh("tags", true)
    iNS.Rules.Save("rules", { name = "Sample lines", source = "addon", cond = { any = {}, none = {} }, tags = { "languages" } })
    assertFalse(iNS.Judge.OnlyAddons("languages"))
end)

-- ── the languages ───────────────────────────────────────────────────────────────────────────

local function languages()
    local iNS, m = fresh("tags", true)
    local p = pane(iNS)
    click(p.kinds.buttons.languages)
    return iNS, p.languages, m, p
end

-- As the client tells of a slider the player moves.
local function slide(slider, percent)
    slider:SetValue(percent)
    slider:GetScript("OnValueChanged")(slider, percent, true)
end

-- Whether a stranger's line in General is taken out of chat.
local lines = 0
local function hidden(m, text)
    lines = lines + 1
    local event = "CHAT_MSG_CHANNEL"
    local args = { text, "Mocka-Samplerealm", "", "", "", "", 1, 1, "General", 0, lines, "Player-1-0000000A", 0, false }
    m.__fire(event, unpack(args, 1, 14))
    return m.__filters[event](m.DEFAULT_CHAT_FRAME, event, unpack(args, 1, 14)) == true
end

test("tags: the third view lists four scripts with a switch and a number", function()
    local iNS, p, m, tab = languages()
    assertTrue(tab.languagePage:IsShown() and not tab.tagPage:IsShown() and not tab.addonPage:IsShown())
    assertFalse(tab.new:IsShown())
    assertEqual(#p.rows, 4)
    local function shown()
        local out = {}
        for i, row in ipairs(p.rows) do
            out[i] = row.name:GetText() .. " " .. row.switch.text:GetText() .. " " .. row.ads:GetText()
        end
        return table.concat(out, ", ")
    end
    assertEqual(shown(), "Cyrillic On 0, Chinese On 0, Korean On 0, Japanese On 0")
    assertEqual(p.percent:GetText(), "50%")
    assertEqual(p.slider:GetValue(), 50)
    assertTrue(p.about:GetText():find("Other languages", 1, true) ~= nil, "it names the tag")
    -- the numbers follow by themselves
    file(iNS, "Mocka", "продам ткань", { "languages" }, nil, "cyrillic")
    file(iNS, "Mockb", "куплю ткань", { "languages" }, nil, "cyrillic")
    file(iNS, "Mockc", "出售布料", { "languages" }, nil, "chinese")
    m.__fireTimers()
    assertEqual(shown(), "Cyrillic On 2, Chinese On 1, Korean On 0, Japanese On 0")
    -- and back to the tags
    click(tab.kinds.buttons.tags)
    assertTrue(tab.tagPage:IsShown() and tab.new:IsShown() and not tab.languagePage:IsShown())
end)

test("tags: a switch and the share are saved for the profile and work on the next message", function()
    local iNS, p, m = languages()
    local switch = p.rows[1].switch
    assertTrue(hidden(m, "продам ткань"))
    click(switch)
    assertEqual(iNS.db.profile.languages.cyrillic, false)
    assertEqual(switch.text:GetText(), "Off")
    assertFalse(switch.on)
    assertFalse(hidden(m, "продам нитки"))
    click(switch)
    assertTrue(switch.on)
    assertTrue(hidden(m, "продам кожу"))
    -- ten letters of seventeen
    slide(p.slider, 60)
    assertEqual(iNS.db.profile.languages.share, 0.6)
    assertEqual(p.percent:GetText(), "60%")
    assertFalse(hidden(m, "продам руду cheap ok"))
    slide(p.slider, 55)
    assertTrue(hidden(m, "продам муку cheap ok"))
    -- every place of the slider is one the setting takes
    for percent = 10, 100, 5 do
        slide(p.slider, percent)
        assertEqual(iNS.db.profile.languages.share, percent / 100)
        assertEqual(p.percent:GetText(), percent .. "%")
    end
    -- another profile has its own, and the open view follows
    iNS.db:SetProfile("Mock bank")
    iNS.HideSkinPicker()
    assertEqual(p.percent:GetText(), "50%")
    assertEqual(p.slider:GetValue(), 50)
    iNS.db:SetProfile("Default")
    assertEqual(p.percent:GetText(), "100%")
    -- red under: a draw that takes a share between two places for the player's own move
    iNS.SetByPath("languages.share", 0.52)
    local set = p.slider.SetValue
    p.slider.SetValue = function(self, v)
        set(self, v)
        self:GetScript("OnValueChanged")(self, 50, false)
    end
    iNS.TagsTab.Repaint()
    assertEqual(iNS.db.profile.languages.share, 0.52)
end)

test("tags: with the tag removed the view says the check is off", function()
    local iNS, p, m = languages()
    local plain = p.about:GetText()
    iNS.Rules.Remove("tags", "languages")
    iNS.TagsTab.Repaint()
    assertTrue(p.about:GetText():find("removed", 1, true) ~= nil and p.aboutWarns)
    assertFalse(hidden(m, "продам ткань"))
    iNS.Rules.Reset("tags", "languages")
    iNS.TagsTab.Repaint()
    assertEqual(p.about:GetText(), plain)
    assertFalse(p.aboutWarns)
    -- so it does with nothing to look for
    for _, row in ipairs(p.rows) do click(row.switch) end
    assertTrue(p.about:GetText():find("off", 1, true) ~= nil and p.aboutWarns)
    -- and it knows a tag by the name the player gave it
    click(p.rows[1].switch)
    local tag = iNS.Rules.Copy("tags", "languages")
    tag.name = "Foreign"
    iNS.Rules.Save("tags", tag)
    iNS.TagsTab.Repaint()
    assertTrue(p.about:GetText():find("Foreign", 1, true) ~= nil)
end)

test("tags: the tag's pane says what gives it", function()
    local iNS = fresh("tags", true)
    iNS.TagsTab.Open("languages")
    assertTrue(pane(iNS).edit.used:GetText():find("by itself", 1, true) ~= nil)
    iNS.TagsTab.Open("spam")
    assertTrue(pane(iNS).edit.used:GetText():find("No rule", 1, true) ~= nil)
end)

test("tags: removing the filter's tag says that the filter goes with it, before and after", function()
    local iNS, _, asked = fresh("tags", true)
    local edit = pane(iNS).edit
    iNS.TagsTab.Open("languages")
    click(edit.remove)
    assertTrue(asked[1].text:find("language filter", 1, true) ~= nil, asked[1].text)
    asked[1].go()
    assertTrue(edit.gone:GetText():find("language filter", 1, true) ~= nil, edit.gone:GetText())
    assertTrue(edit.gone:GetText():find("rules", 1, true) == nil, "no rule gives it")
    -- another tag's pane goes on speaking of rules
    iNS.TagsTab.Open("spam")
    click(edit.remove)
    assertTrue(asked[2].text:find("language", 1, true) == nil)
    asked[2].go()
    assertTrue(edit.gone:GetText():find("rules", 1, true) ~= nil)
end)

test("tags: in test mode the languages view shows and changes the made-up world's settings only", function()
    local iNS, p, _, tab = languages()
    click(p.rows[3].switch)
    iNS.ToggleTestMode()
    iNS.Tabs.Select("tags")
    assertTrue(tab.tagPage:IsShown(), "a demo begins on the tags")
    click(tab.kinds.buttons.languages)
    assertEqual(p.rows[1].ads:GetText(), "1", "its ad in Russian")
    assertFalse(p.rows[3].switch.on, "it starts with the player's own")
    click(p.rows[1].switch)
    slide(p.slider, 80)
    assertEqual(p.rows[1].switch.text:GetText() .. " " .. p.percent:GetText(), "Off 80%")
    assertEqual(iNS.Judge.ScriptOf("продам ткань"), nil, "it works there")
    local mine = iNS.db.profile.languages
    assertTrue(mine.cyrillic and mine.share == 0.5)
    iNS.ToggleTestMode()
    assertTrue(tab.languagePage:IsShown(), "back where the player was")
    assertEqual(p.rows[1].switch.text:GetText() .. " " .. p.percent:GetText() .. " " .. p.rows[1].ads:GetText(), "On 50% 0")
end)

test("tags_tab_draws_by_itself", function()
    local iNS, m = fresh()
    local row = rows(pane(iNS).tags)[1]
    file(iNS, "Mocka", "wts sample", { "ware" })
    assertEqual(row.ads:GetText(), "0", "not from inside the chat code")
    m.__fireTimers()
    assertEqual(row.ads:GetText(), "1")
    iNS.Window.Hide()
    m.__fireTimers()
    file(iNS, "Mockb", "wts sample", { "ware" })
    m.__fireTimers()
    assertEqual(row.ads:GetText(), "1", "a closed window draws nothing")
end)

test("mute_session_and_always", function()
    local iNS, m = fresh("muted")
    local p, S = pane(iNS, "muted"), iNS.Store
    assertTrue(p.none:IsShown())
    enter(p.name, "Mocka")
    assertEqual(p.name:GetText(), "")
    enter(p.name, "  ")
    -- red under: a box emptied whatever came of it
    enter(p.name, "-Mockrealm")
    assertEqual(p.name:GetText() .. ": " .. p.note:GetText(), "-Mockrealm: That is no player's name.")
    enter(p.name, "Mockb")
    assertEqual(p.name:GetText() .. p.note:GetText(), "")
    local list = rows(p.list)
    assertEqual(list[1].name:GetText() .. " " .. list[2].name:GetText(), "Mocka Mockb")
    assertTrue(list[1].long.buttons.always.on, "for good, unless said otherwise")
    click(list[1].long.buttons.session)
    assertTrue(list[1].long.buttons.session.on and not list[1].long.buttons.always.on)
    assertTrue(S.IsMuted("Mocka") and S.IsMuted("Mockb"))
    assertEqual(next(iNS.db.global.mutes) ~= nil and next(iNS.db.global.mutes, next(iNS.db.global.mutes)), nil, "one of them is saved")
    -- a line that is stopped shows up without anything being filed
    S.CountMuted("Mocka")
    m.__fireTimers()
    assertEqual(list[1].stopped:GetText(), "1")
    click(list[1].long.buttons.always)
    assertEqual(S.Mutes()[1].stopped, 1, "the count goes along")
    assertFalse(S.Mutes()[1].session)
end)

test("mute_note_goes_when_it_no_longer_fits", function()
    local iNS = fresh("muted")
    local p, S = pane(iNS, "muted"), iNS.Store
    S.Mute("Mocka")
    iNS.MutedTab.Repaint()
    click(rows(p.list)[1].undo)
    assertEqual(p.note:GetText(), "Mocka is not muted any more.")
    iNS.MutedTab.Repaint()
    assertEqual(p.note:GetText(), "Mocka is not muted any more.", "it stays for now")
    -- red under: a note that only a next press here takes back
    S.Mute("Mocka")
    iNS.MutedTab.Repaint()
    assertEqual(p.note:GetText(), "")
    -- and with the tab
    iNS.MutedTab.Prefill("Mockb")
    assertEqual(p.note:GetText(), "Pick how long, then press Mute.")
    p:GetScript("OnHide")(p)
    iNS.MutedTab.Repaint()
    assertEqual(p.note:GetText(), "")
    -- a command that is refused says so in chat, not here
    iNS.Slash:OnSlash("mute -Mockrealm")
    assertEqual(p.note:GetText(), "")
end)

test("mute_undo", function()
    local iNS = fresh("muted")
    local p, S = pane(iNS, "muted"), iNS.Store
    file(iNS, "Mocka", "wts sample", { "ware" })
    S.Mute("Mocka")
    S.Mute("Mockb", true)
    iNS.MutedTab.Repaint()
    assertEqual(#S.Query(), 0)
    local list = rows(p.list)
    click(list[1].undo)
    assertFalse(S.IsMuted("Mocka"))
    assertEqual(#S.Query(), 1, "the ads are back on the board")
    assertEqual(list[1].name:GetText(), "Mockb")
    click(list[1].undo)
    assertEqual(#S.Mutes(), 0)
    assertTrue(p.none:IsShown())
end)

-- The list is one for all characters, so a mute has to be undone and changed from another realm too.
test("mute_from_another_realm", function()
    local iNS = fresh("muted")
    local p, S = pane(iNS, "muted"), iNS.Store
    local home = iNS.db.keys.realm
    S.Mute("Mocka")
    S.Mute("Mockb")
    S.CountMuted("Mocka")
    -- as after a login elsewhere: no name was seen there yet
    iNS.db.keys.realm = "Mock Coast"
    for i = 1, 1000 do S.IsMuted("Mockfiller" .. i) end
    iNS.MutedTab.Repaint()
    local list = rows(p.list)
    assertEqual(list[1].name:GetText(), "Mocka-" .. home, "it says which one is meant")
    click(list[1].long.buttons.session)
    assertEqual(#S.Mutes(), 2, "the same player, not one more")
    assertTrue(S.Mutes()[1].session)
    assertEqual(S.Mutes()[1].stopped, 1)
    assertFalse(S.IsMuted("Mocka"), "a player of this realm is someone else")
    click(list[1].undo)
    assertTrue(p.note:GetText():find("Mocka-" .. home, 1, true) ~= nil)
    assertEqual(#S.Mutes(), 1)
    assertFalse(S.IsMuted("Mocka-" .. home))
    -- one more of the name, of this realm, is told apart and undone alone
    S.Mute("Mockb")
    iNS.MutedTab.Repaint()
    assertEqual(list[1].name:GetText() .. " " .. list[2].name:GetText(), "Mockb Mockb-" .. home)
    click(list[2].undo)
    assertTrue(S.IsMuted("Mockb"))
    assertFalse(S.IsMuted("Mockb-" .. home))
end)

test("tags_and_muted_without_the_library", function()
    local ns = dofile("tests/degraded_env.lua")()
    ns.addon:OnInitialize()
    ns.addon:OnEnable()
    ns.Window.Show()
    ns.Tabs.Select("tags")
    ns.TagsTab.New()
    assertEqual(ns.Window.Frame().panes.tags.edit.nameText:GetText(), "New tag", "a name is read, not changed")
    ns.TagsTab.SetKind("addons")
    ns.TagsTab.SetKind("languages")
    ns.Window.Frame().panes.tags.languages.rows[1].switch:GetScript("OnClick")()
    assertEqual(ns.db.profile.languages.cyrillic, false, "the languages need no list")
    ns.Tabs.Select("muted")
    assertTrue(ns.Window.Frame().panes.muted.built, "they open, without their lists")
end)
