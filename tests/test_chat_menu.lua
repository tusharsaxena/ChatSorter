-- tests/test_chat_menu.lua — Filter and Mute in the menu of a player's name in chat (modules/ChatMenu.lua) and the rule that is
-- made from a message (modules/RuleFrom.lua). The rules are the shipped ones. Every message and player here is made up.
local T = _G.CS_TEST
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse
local Chat = dofile("tests/chat_client.lua")

local ME, CLOTH = "Player-1-00000001", "|cffffffff|Hitem:2589::::::::::::|h[Linen Cloth]|h|r"
local CHANNELS = { trade = { 2, "Trade - Sampletown" }, lfg = { 26, "LookingForGroup" } }

-- A name as chat writes it: two words on WoW Forever, with the realm on Retail.
local function named(first) return T.forever and first .. " Sampler" or first .. "-Samplerealm" end

-- An enabled addon in a client with chat lines and menus. `w.say` has somebody say a line and answers its id; `w.click` is a
-- right-click on the name in it, and answers the menu's lines after the game's own.
local function fresh(opts)
    opts = opts or {}
    local w = { line = 100, texts = {}, asked = {}, censored = {}, menus = {}, ran = {} }
    local iNS, _, m = T.newAddon({ mock = function(mock)
        Chat.install(mock)
        mock.GetServerTime = function() return 1000000 end
        mock.UnitGUID = function() return ME end
        mock.C_ChatInfo = {
            GetChatLineText = function(id)
                w.asked[#w.asked + 1] = id
                return w.texts[id]
            end,
            IsChatLineCensored = function(id) return w.censored[id] == true end,
        }
        mock.Menu = not opts.noMenus and { ModifyMenu = function(tag, fn)
            w.menus[tag] = w.menus[tag] or {}
            table.insert(w.menus[tag], fn)
        end } or nil
        mock.RegionalUniqueNamesEnabled = function() return T.forever end
    end })
    iNS.addon:OnInitialize()
    iNS.db.profile.skin.pickerSeen, iNS.db.global.welcomed = true, true
    iNS.addon:OnEnable()
    -- the frame after the login
    for _, timer in ipairs(m.__timers) do if timer.delay == 0.01 then timer.fn() end end

    function w.say(text, more)
        more = more or {}
        w.line = w.line + 1
        w.texts[w.line] = text
        local place = CHANNELS[more.on or "trade"]
        if not more.unheard then
            m.__fire("CHAT_MSG_CHANNEL", text, more.by or named("Mocka"), "", "2. " .. place[2], "", "", place[1], 2, place[2], 0, w.line,
                "Player-1-0000000A", 0, false)
        end
        return w.line
    end
    -- Opens one of the client's menus the way UnitPopupManager:OpenMenu does (Blizzard_UnitPopupShared): its own entries, then
    -- the additions. Answers the additions as { kind, text, press }.
    function w.open(tag, context)
        local own = { "Whisper", "Invite", "Report" }
        local all = {}
        local root = {}
        function root.CreateDivider() all[#all + 1] = { kind = "divider", text = "---" } end
        function root.CreateTitle(_, text) all[#all + 1] = { kind = "title", text = text } end
        function root.CreateButton(_, text, fn) all[#all + 1] = { kind = "button", text = text, press = fn } end
        for _, name in ipairs(own) do root:CreateButton(name, function() w.ran[#w.ran + 1] = name end) end
        for _, fn in ipairs(w.menus[tag] or {}) do fn(m.DEFAULT_CHAT_FRAME, root, context) end
        for i, name in ipairs(own) do
            assertEqual(all[1].text, name, "the game's entry " .. i .. " is where it was")
            all[1].press()
            assertEqual(table.remove(w.ran), name, "and does what it did")
            table.remove(all, 1)
        end
        return all
    end
    -- What FriendsFrame_ShowDropdown puts in the context for a player's link: its parts are text.
    function w.context(line, more)
        more = more or {}
        local full = more.by or named("Mocka")
        return {
            which = "FRIEND", name = full:match("^[^%-]+"), chatTarget = full, chatFrame = m.DEFAULT_CHAT_FRAME, ownerFrame = m.DEFAULT_CHAT_FRAME,
            lineID = line and tostring(line), chatType = more.kind or "CHANNEL",
        }
    end
    function w.click(line, more) return w.open("MENU_UNIT_FRIEND", w.context(line, more)) end
    return iNS, w, m
end

local function texts(menu)
    local out = {}
    for i, entry in ipairs(menu) do out[i] = entry.text end
    return table.concat(out, ", ")
end
local function press(menu, text)
    for _, entry in ipairs(menu) do if entry.kind == "button" and entry.text == text then return entry.press() end end
    error("no entry " .. text .. " in: " .. texts(menu))
end

local function editor(iNS) return iNS.RulesTab.Page("edit") end
local function muted(iNS) return iNS.Window.Frame().panes.muted end
local function asText(iNS, d) return iNS.RuleText.Format(d.item.cond) end

test("context_menu_order", function()
    local iNS, w = fresh()
    local menu = w.click(w.say("WTS " .. CLOTH .. " x20"))
    assertEqual(texts(menu), "---, Chat Sorter, Filter, Mute")
    assertEqual(menu[1].kind .. " " .. menu[2].kind .. " " .. menu[3].kind .. " " .. menu[4].kind, "divider title button button")
    -- additions come in the order they were made, so ours is made after the login
    assertEqual(#w.menus.MENU_UNIT_FRIEND, 1)
    iNS.SetByPath("enabled", false)
    iNS.SetByPath("enabled", true)
    assertEqual(#w.menus.MENU_UNIT_FRIEND, 1, "and only once")
end)

test("context: a client without the menu call goes without the entries", function()
    local iNS = fresh({ noMenus = true })
    assertEqual(iNS.ChatMenu.Status(), 0)
end)

test("context_filter_opens_draft", function()
    local iNS, w = fresh()
    local said = "WTS " .. CLOTH .. " x20, 2g a stack"
    local before = #iNS.Rules.All("rules")
    press(w.click(w.say(said)), "Filter")
    assertTrue(iNS.Window.IsShown() and iNS.Tabs.Active() == "rules", "the Rules tab is open")
    local d = iNS.RulesTab.Current()
    assertTrue(d.new ~= nil and d.dirty, "a new rule that is not saved")
    assertEqual(asText(iNS, d), '"linen cloth" =offer')
    assertEqual(d.item.name, "Linen cloth")
    assertEqual(table.concat(d.item.tags, ","), "goods", "the tag learning would guess")
    local p = editor(iNS)
    assertEqual(p.tester.box.value, said, "the message is in the box, link and all")
    assertEqual(p.tester.answer:GetText(), "This rule catches it.")
    assertTrue(p.caught:IsShown() and p.caught:GetText():find("Things for sale", 1, true) ~= nil, "it says what catches it already")
    assertEqual(#iNS.Rules.All("rules"), before, "nothing is saved")
    iNS.RulesTab.Save()
    assertEqual(#iNS.Rules.All("rules"), before + 1, "until Save")
end)

test("context: a message no rule knows opens a rule without a tag, which says that it needs one", function()
    local iNS, w = fresh()
    press(w.click(w.say("my moonmoss turned purple again")), "Filter")
    local d, p = iNS.RulesTab.Current(), editor(iNS)
    assertEqual(#d.item.tags, 0)
    assertTrue(p.problem:IsShown() and p.problem:GetText():find("no tag", 1, true) ~= nil, p.problem:GetText())
    assertFalse(p.caught:IsShown(), "and no rule has it")
    -- another message in the box is not the one it was made from
    press(w.click(w.say("WTS " .. CLOTH)), "Filter")
    assertTrue(p.caught:IsShown())
    iNS.RulesTab.SetMessage("good morning")
    assertFalse(p.caught:IsShown())
end)

local MESSAGES = {
    "WTS " .. CLOTH .. " x20, 2g a stack, more in the bank", "WTB copper bars, paying 5g for 40", "LF enchanter, my mats, tips for a quick one",
    "Warrior looking for a guild that raids on weekends", "Anyone selling a big moon pearl?", "Anyone selling or buying old maps?",
    "{star} Enchanter by the bank, your mats, tips welcome {star}", "Tailor LFW, bags of every size",
    "<Sample Guild> is recruiting healers and raiders. Two evenings a week, no drama", "WTS boost runs, any level, 50g each",
    "cheap gold, fast delivery, sample gold site", "Selling bags with 16 slots, 3g", "LFM BRD, need a tank and a healer", "LF2M sample crypt",
    "LFTank for the sample crypt", "Holy priest LFG strat or scholo", "RATCHET SUMMON 5G, INV ME", "Any summons to Winterspring?",
    "Portals to every city, 1g", "LFM", "wtb", "anyone here?", "good morning", "hello", "5g", "wtselixir of samples 2g50s", "1,500g for the lot",
    "lf 2 more", "or and + / - =offer {selling} \"quoted\"", "WTS |cff0070dd|Hitem:1::::::::::::|h[Recipe: Sample Stew]|h|rx2",
    "LF1M |cffa335ee|Hkeystone:1:2:10|h[Keystone: Sample Hall (10)]|h|r", "\208\159\209\128\208\190\208\180\208\176\208\188 \208\188\208\181\209\135",
    "moongem moongem moongem", "need 1 dps", "W T S gems", "-lf +wts /cheap", "|cff71d5ff|Hspell:1|h[Sample Bolt]|h|r is broken again",
    "WTS 100 40 20 10", "x20 20x x5", "ISO sword+shield/axe=mine",
}

test("context_rule_matches_its_message", function()
    local iNS, w = fresh()
    assertTrue(#MESSAGES >= 25)
    for _, said in ipairs(MESSAGES) do
        press(w.click(w.say(said)), "Filter")
        local d = iNS.RulesTab.Current()
        assertEqual(iNS.RulesTab.Message(), said)
        local c = iNS.Clean.Text(said)
        local text = asText(iNS, d)
        assertTrue(iNS.Rules.Test(iNS.Rules.Compile(d.item.cond), c) ~= nil, said .. " -> " .. text)
        assertTrue(#d.item.cond.any >= 1 and #d.item.cond.any <= 3, text)
        assertEqual(d.item.cond.side, iNS.Side.Of(c), "its side: " .. said)
        assertTrue(d.item.name ~= "" and #d.item.name < 60, d.item.name)
        assertTrue(iNS.Tester.Explain(said, d.item).matches[1].edited, "the tester says the same")
    end
    -- signs alone have nothing to look for
    assertEqual(texts(w.click(w.say("{star} !!! {star}"))), "---, Chat Sorter, Mute")
end)

test("context: the words are the telling ones", function()
    local iNS = fresh()
    for said, want in pairs({
        ["WTB copper bars, paying 5g for 40"] = '"copper bars" =wanted',
        ["LF enchanter, my mats, tips for a quick one"] = "enchanter =wanted",
        ["Selling bags with 16 slots, 3g"] = "bags + slots =offer",
        ["RATCHET SUMMON 5G, INV ME"] = '"ratchet summon" =offer',
        ["LFM BRD, need a tank and a healer"] = "brd + tank + healer =offer",
        ["WTS |cff0070dd|Hitem:1::::::::::::|h[Recipe: Sample Stew]|h|rx2"] = '"recipe sample stew" =offer',
        ["LF1M |cffa335ee|Hkeystone:1:2:10|h[Keystone: Sample Hall (10)]|h|r"] = '"keystone sample hall" =offer',
        ["wts 5g"] = "wts =offer",
    }) do
        assertEqual(iNS.RuleText.Format(iNS.RuleFrom.Message(said, named("Mocka")).cond), want, said)
    end
end)

test("context_no_names", function()
    local iNS, w = fresh()
    w.say("good evening", { by = named("Mockdora") })
    iNS.db.keys.char = T.forever and "Mockself Sampler" or "Mockself - Samplerealm"
    local link = "|Hplayer:" .. named("Mockcarl") .. ":7:CHANNEL:2|h[" .. named("Mockcarl") .. "]|h"
    local names = { "mocka", "mockanator", "mockbert", "mockcarl", "mockdora", "mockself", "samplerealm" }
    if T.forever then names[#names + 1] = "sampler" end
    for _, said in ipairs({
        "WTS moongem, whisper Mockbert", "WTS Mocka moongem", "Mocka selling moongem", "moongem by Mockanator", "/w Mockbert for moongem",
        "pst Mockbert moongem", "ask " .. link .. " for moongem", link .. " moongem", "Mockdora Sampler has moongem", "wtb moongem from " .. named("Mockdora"),
        "Mockself Sampler moongem",
    }) do
        local item = iNS.RuleFrom.Message(said, named("Mocka"))
        local text = " " .. iNS.RuleText.Format(item.cond):lower():gsub('"', " ") .. " " .. item.name:lower() .. " "
        assertTrue(text:find("moongem", 1, true) ~= nil, said .. " ->" .. text)
        for _, name in ipairs(names) do assertFalse(text:find(" " .. name .. " ", 1, true) ~= nil, said .. " ->" .. text) end
    end
    assertEqual(iNS.RuleFrom.Message("Mocka", named("Mocka")), nil, "a name alone makes no rule")
    -- red under: the words that are talk only beside others are not in WEAK
    for said, want in pairs({ ["moss blade for sale, nothing cheaper"] = '"moss blade" =offer', ["remember moss raffle tonight"] = '"moss raffle"',
        ["i hate moss"] = "moss", ["farm moss yourself"] = '"farm moss"' }) do
        assertEqual(iNS.RuleText.Format(iNS.RuleFrom.Message(said, named("Mocka")).cond), want, said)
    end
    assertEqual(texts(w.click(w.say("Mocka"))), "---, Chat Sorter, Mute")
    -- somebody may be called what a thing is called
    w.say("good evening", { by = "Enchanter" })
    assertEqual(iNS.RuleText.Format(iNS.RuleFrom.Message("LF enchanter", named("Mocka")).cond), "enchanter =wanted")
end)

-- The conditions and the rule's name for a message, as one lower-case text between spaces.
local function madeFrom(iNS, said)
    local item = iNS.RuleFrom.Message(said, named("Mocka"))
    return item and " " .. iNS.RuleText.Format(item.cond):lower():gsub('"', " ") .. " " .. item.name:lower() .. " " or ""
end
local function checkNames(iNS, messages, names)
    for _, said in ipairs(messages) do
        local text = madeFrom(iNS, said)
        assertTrue(text:find("moongem", 1, true) ~= nil, said .. " ->" .. text)
        for _, name in ipairs(names) do assertFalse(text:find(name, 1, true) ~= nil, said .. " ->" .. text) end
    end
end

test("context_no_names: all of the name after whisper and the like", function()
    -- red under: one word marked, so the surname on WoW Forever and the realm on Retail were left
    local iNS = fresh()
    checkNames(iNS, T.forever and {
        "WTS moongem, pst Zedbert Quillon", "/w Zedbert Quillon for moongem", "WTS moongem, PST ZEDBERT QUILLON", "wts moongem pst zedbert quillon",
        "WTS moongem, whisper  Zedbert  Quillon.",
    } or {
        "WTS moongem, pst Zedbert-Othergarde", "/w Zedbert-Othergarde for moongem", "wts moongem pst zedbert-othergarde",
        "whisper Zedbert-Other'garde: moongem", "/w Zedbert-Other-Garde for moongem",
    }, { "zedbert", "quillon", "garde", "other" })
    -- what follows a name and is no part of it stays
    checkNames(iNS, { "pst Zedbert moongem", "pst Zedbert, Moongem here", "pst Zedbert: moongem", "pst Zedbert - moongem" }, { "zedbert" })
    assertEqual(iNS.RuleText.Format(iNS.RuleFrom.Message("pst Zedbert tank", named("Mocka")).cond), "tank", "nor is a word of the lists a surname")
end)

test("context_no_names: all of the name in a line an addon printed", function()
    -- red under: whether names have two words read from the addon's folder
    local iNS = fresh()
    local function cond(raw, addon) return iNS.RuleText.Format(iNS.RuleFrom.Line(raw, addon).cond) end
    for _, addon in ipairs({ "SampleAddon", "Sample-Addon" }) do
        if T.forever then
            assertEqual(cond("Invite sent. whisper Mocka Sampleton", addon), "sent")
            assertEqual(cond("tell Mocka Sampleton", addon), "tell")
        else
            assertEqual(cond("whisper Mocka moongem", addon), "moongem", "a name is one word there")
        end
    end
end)

test("context_no_names: a first name or a surname alone", function()
    -- red under: a name of two words found only when both stand together
    local iNS, w = fresh()
    w.say("good evening", { by = T.forever and "Mockdora Quillon" or "Mockdora-Othergarde" })
    iNS.db.keys.char = T.forever and "Mockself Sampler" or "Mockself - Samplerealm"
    local link = "|Hplayer:" .. named("Mockcarl") .. ":7:CHANNEL:2|h[" .. named("Mockcarl") .. "]|h"
    local messages = { "Mockdora selling moongem", "WTS moongem, Mockself has more", "WTS moongem, " .. link .. " knows, Mockcarl has more" }
    if T.forever then
        messages[#messages + 1] = "Quillon selling moongem"
        messages[#messages + 1] = "WTS moongem, Sampler has more"
    end
    checkNames(iNS, messages, { "mockdora", "quillon", "mockself", "mockcarl", "sampler" })
end)

test("context: a link after whisper is no name", function()
    local iNS = fresh()
    assertEqual(iNS.RuleText.Format(iNS.RuleFrom.Message("WTS, pst " .. CLOTH, named("Mocka")).cond), '"linen cloth" =offer')
end)

test("context: part of a speaker's name keeps its meaning in the lists and in an item's name", function()
    if not T.forever then return end
    local iNS, w = fresh()
    w.say("good evening", { by = "Enchanter Linen" })
    local function cond(said) return iNS.RuleText.Format(iNS.RuleFrom.Message(said, named("Mocka")).cond) end
    assertEqual(cond("LF enchanter"), "enchanter =wanted")
    assertEqual(cond("WTS " .. CLOTH .. ", Linen has more"), '"linen cloth" =offer')
end)

test("context: a name that is not in the message is read once and no more", function()
    -- red under: each of the up to 512 latest speakers cleaned three times and looked up in every list
    local iNS, w = fresh()
    w.say("WTS moongem")
    collectgarbage("stop")      -- it may drop a term that modules/Rules.lua has read, which is then read again
    iNS.RuleFrom.Message("WTS moongem", named("Mocka"))      -- what is read only once is behind us
    local real, reads = iNS.Clean.Text, 0
    iNS.Clean.Text = function(...) reads = reads + 1 return real(...) end
    iNS.RuleFrom.Message("WTS moongem", named("Mocka"))
    local before = reads
    for i = 1, 26 do w.say("good evening", { by = named("Mocknew" .. string.char(96 + i)) }) end
    reads = 0
    iNS.RuleFrom.Message("WTS moongem", named("Mocka"))
    iNS.Clean.Text = real
    collectgarbage("restart")
    assertEqual(reads - before, 26)
end)

test("context_whisper_never_read", function()
    local iNS, w = fresh()
    for _, kind in ipairs({ "WHISPER", "WHISPER_INFORM", "BN_WHISPER", "AFK", "OFFICER", "INSTANCE_CHAT", "COMMUNITIES_CHANNEL", "SOMETHING" }) do
        local line = w.say("WTS moongem", { unheard = true })
        assertEqual(texts(w.click(line, { kind = kind })), "---, Chat Sorter, Mute", kind)
    end
    local nameless = w.context(w.say("WTS moongem", { unheard = true }))
    nameless.chatType = nil
    assertEqual(texts(w.open("MENU_UNIT_FRIEND", nameless)), "---, Chat Sorter, Mute", "a line that does not say what it is")
    -- a Battle.net friend's name is hidden, so it goes by the character they are on
    local function friend(game, kind)
        return w.open("MENU_UNIT_BN_FRIEND", { name = "|Kq1|k", chatTarget = "|Kq1|k", bnetIDAccount = 7, chatType = kind,
            lineID = tostring(w.line), accountInfo = { gameAccountInfo = game } })
    end
    local menu = friend({ characterName = T.forever and "Mockb Sampler" or "Mockb", realmName = "Samplerealm" }, "BN_WHISPER")
    assertEqual(texts(menu), "---, Chat Sorter, Mute")
    assertEqual(#friend({}, "BN_WHISPER"), 0, "on no character there is nobody to mute")
    assertEqual(texts(friend({ characterName = "Mockb Sampler", realmName = "Samplerealm" }, "CHANNEL")), "---, Chat Sorter, Mute")
    press(menu, "Mute")
    assertEqual(muted(iNS).name.value, named("Mockb"))
    assertEqual(#w.asked, 0, "and the text is never asked for")
end)

test("context_mute_prefills", function()
    local iNS, w = fresh()
    press(w.click(w.say("sample talk", { by = named("Mockb") }), { by = named("Mockb") }), "Mute")
    assertTrue(iNS.Window.IsShown() and iNS.Tabs.Active() == "muted")
    local p = muted(iNS)
    assertEqual(p.name.value, named("Mockb"), "the name with its realm")
    assertFalse(iNS.Store.IsMuted(named("Mockb")), "nobody is muted yet")
    -- for this session
    p.long.buttons.session:GetScript("OnClick")(p.long.buttons.session)
    p.mute:GetScript("OnClick")(p.mute)
    assertTrue(iNS.Store.IsMuted(named("Mockb")))
    assertTrue(iNS.Store.Mutes()[1].session, "for this session")
    assertEqual(p.name.value, "")
    -- and for good
    press(w.click(w.say("sample talk", { by = named("Mockc") }), { by = named("Mockc") }), "Mute")
    p.long.buttons.always:GetScript("OnClick")(p.long.buttons.always)
    p.mute:GetScript("OnClick")(p.mute)
    assertFalse(iNS.Store.Mutes()[2].session, "for good")
end)

test("context_unmute", function()
    local iNS, w = fresh()
    local line = w.say("WTS moongem")
    iNS.Store.Mute(named("Mocka"))
    local menu = w.click(line)
    assertEqual(texts(menu), "---, Chat Sorter, Filter, Unmute")
    press(menu, "Unmute")
    assertFalse(iNS.Store.IsMuted(named("Mocka")), "at once")
    assertFalse(iNS.Window.IsShown(), "without the window")
    assertEqual(texts(w.click(line)), "---, Chat Sorter, Filter, Mute")
end)

test("context_only_in_chat", function()
    local iNS, w, m = fresh()
    assertEqual(#w.open("MENU_UNIT_FRIEND", { name = "Mocka", chatTarget = "Mocka" }), 0, "the who list")
    assertEqual(#w.open("MENU_UNIT_FRIEND", { name = "Mocka", chatTarget = "Mocka", friendsList = 1 }), 0, "the friends list")
    assertEqual(#w.open("MENU_UNIT_BN_FRIEND", { name = "|Kq1|k", bnetIDAccount = 7, friendsList = 1,
        accountInfo = { gameAccountInfo = { characterName = "Mocka Sampler", realmName = "Samplerealm" } } }), 0, "a Battle.net friend there")
    assertEqual(#w.open("MENU_UNIT_FRIEND", { name = "Mocka", chatTarget = "Mocka", chatFrame = m.__stubFrame() }), 0, "another window")
    assertEqual(#w.open("MENU_UNIT_TARGET", { unit = "target", name = "Mocka" }), 0, "a unit frame")
    -- a name in a chat line the game wrote, such as who came online
    assertEqual(texts(w.open("MENU_UNIT_FRIEND", { name = "Mocka", chatTarget = named("Mocka"), chatFrame = m.DEFAULT_CHAT_FRAME })), "---, Chat Sorter, Mute")
    -- your own name
    iNS.db.keys.char = T.forever and "Mocka Sampler" or "Mocka - Samplerealm"
    iNS.db.keys.realm = T.forever and "PvP" or "Samplerealm"
    assertEqual(#w.click(w.say("WTS moongem")), 0, "your own name")
end)

test("context_keeps_open_draft", function()
    local iNS, w = fresh()
    local first = w.say("WTS " .. CLOTH)
    press(w.click(first), "Filter")
    local mine = iNS.RulesTab.Current()
    iNS.Draft.AddWord(mine, 1, "mock cloth")
    local text = asText(iNS, mine)
    press(w.click(w.say("WTB copper bars")), "Filter")
    assertTrue(iNS.RulesTab.Current() ~= mine, "another one is open")
    assertEqual(#iNS.Draft.News("rules"), 2)
    assertEqual(asText(iNS, iNS.Draft.Get(mine.key)), text, "and the first is as it was left")
    press(w.click(first), "Filter")
    assertTrue(iNS.RulesTab.Current() == mine, "the same message brings its rule back")
    assertEqual(asText(iNS, mine), text)
    assertEqual(#iNS.Draft.News("rules"), 2)
    -- a saved rule with changes stays too
    local d = iNS.Draft.Open("rules", "junk")
    iNS.Draft.AddWord(d, "none", "sample")
    press(w.click(w.say("WTB iron bars")), "Filter")
    assertTrue(iNS.Draft.IsChanged("rules", "junk"))
end)

test("context_hidden_line", function()
    local iNS, w = fresh()
    local line = w.say("WTS moongem", { unheard = true })
    w.texts[line] = T.secret("WTS moongem")
    assertEqual(texts(w.click(line)), "---, Chat Sorter, Mute", "a text hidden from addons")
    line = w.say("WTS moongem")
    w.censored[line] = true
    assertEqual(texts(w.click(line)), "---, Chat Sorter, Mute", "one the client covered")
    line = w.say("WTS moongem")
    w.texts[line] = nil
    local menu = w.click(line)
    assertEqual(texts(menu), "---, Chat Sorter, Filter, Mute", "the client forgot it and we heard it")
    press(menu, "Filter")
    assertEqual(iNS.RulesTab.Message(), "WTS moongem")
    line = w.say("WTS moongem", { unheard = true })
    w.texts[line] = nil
    assertEqual(texts(w.click(line)), "---, Chat Sorter, Mute", "nobody has it")
    local hidden = w.context(line)
    hidden.name, hidden.chatTarget = T.secret("Mocka"), T.secret("Mocka")
    assertEqual(#w.open("MENU_UNIT_FRIEND", hidden), 0, "a name hidden from addons")
    hidden = w.context(line)
    hidden.lineID, hidden.chatType = T.secret("7"), T.secret("CHANNEL")
    assertEqual(texts(w.open("MENU_UNIT_FRIEND", hidden)), "---, Chat Sorter, Mute", "a line hidden from addons")
end)

test("context: a rule kept to some channels catches it only when it was said there", function()
    local iNS, w = fresh()
    iNS.Rules.Save("rules", { name = "Sample stuff", cond = { any = { { "moonmoss" } } }, tags = { "goods" }, channels = { "lfg" } })
    press(w.click(w.say("purple moonmoss here")), "Filter")
    assertFalse(editor(iNS).caught:IsShown())
    press(w.click(w.say("purple moonmoss there", { on = "lfg" })), "Filter")
    assertEqual(editor(iNS).caught:GetText(), "This message is already caught by: Sample stuff.")
end)

test("context_off", function()
    local iNS, w = fresh()
    local line = w.say("WTS moongem")
    local menu = w.click(line)
    iNS.SetByPath("chatMenu", false)
    assertEqual(#w.click(line), 0, "switched off")
    iNS.SetByPath("chatMenu", true)
    assertEqual(#w.click(line), 4)
    iNS.SetByPath("enabled", false)
    assertEqual(#w.click(line), 0, "the addon is off")
    press(menu, "Filter")
    press(menu, "Mute")
    assertFalse(iNS.Window.IsShown(), "and a menu that was open does nothing")
    assertEqual(#iNS.Draft.News("rules"), 0)
end)

test("context: test mode ends first, as the message is from the player's own chat", function()
    local iNS, w = fresh()
    iNS.Store.Mute(named("Mockb"))
    local line = w.say("WTS moongem")
    iNS.ToggleTestMode()
    assertEqual(texts(w.click(line, { by = named("Mockb") })), "---, Chat Sorter, Filter, Unmute", "your own mute list counts")
    press(w.click(line), "Filter")
    assertFalse(iNS.IsTestMode())
    assertTrue(iNS.Window.IsShown() and iNS.RulesTab.Current().from ~= nil)
    assertEqual(iNS.RulesTab.Message(), "WTS moongem")
end)
