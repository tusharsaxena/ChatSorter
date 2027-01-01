-- tests/test_learn.lua — modules/Learn.lua: what it counts, what it suggests, and what the player's answers do. Every
-- line, name and channel here is made up.
local T = _G.CS_TEST
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse
local Chat = dofile("tests/chat_client.lua")

local START = 1000000

-- An addon with one tag and one rule, "sampleware", in a client whose clock and people the case sets. `say` hands a line
-- to the client's chat event, as another player's; `look` runs a whole search.
local function fresh(opts)
    opts = opts or {}
    local w = { at = START, line = 100, friends = {}, guild = {}, group = {}, errors = {}, me = "Player-1-00000001" }
    local iNS, _, m = T.newAddon({ mock = function(mock)
        Chat.install(mock)
        mock.GetServerTime = function() return w.at end
        mock.UnitGUID = function() return w.me end
        mock.C_FriendList = { IsFriend = function(guid) return w.friends[guid] == true end }
        mock.IsGuildMember = function(guid) return w.guild[guid] == true end
        mock.IsGUIDInGroup = function(guid) return w.group[guid] == true end
        mock.InCombatLockdown = function() return w.combat == true end
        mock.geterrorhandler = function() return function(err) w.errors[#w.errors + 1] = err end end
        if opts.mock then opts.mock(mock) end
    end })
    local S = iNS.SHIPPED
    S.shared, S.forever, S.retail = {
        tags = { { id = "ware", name = "Ware", order = 1, chat = "hide" }, { id = "ride", name = "Rides", order = 2, chat = "once" } },
        lists = { { id = "rides", words = { "samplecart", "mock wagon" } },
                  { id = "offers", words = { "wts", "selling", "lfm" } }, { id = "wanted", words = { "wtb", "lfg" } } },
        rules = opts.rules or { { id = "ware", name = "Ware", when = "sampleware", tags = { "ware" } } },
    }, {}, {}
    if opts.filter then S.shared.tags[3] = { id = "languages", name = "Other languages", order = 3, chat = "block" } end
    if opts.saved then _G.ChatSorterDB = opts.saved end
    iNS.addon:OnInitialize()
    iNS.db.profile.skin.pickerSeen = true
    if opts.before then opts.before(iNS) end
    iNS.addon:OnEnable()
    function w.guid(name) return "Player-1-" .. name end
    function w.sayIn(event, zone, channel, text, name)
        w.line, w.at = w.line + 1, w.at + 1
        -- a WoW Forever sender is two words and no realm (docs/forever-quirks.md)
        m.__fire(event, text, name:find(" ") and name or name .. "-Samplerealm", "", "", "", "", zone, 2, channel, 0, w.line, w.guid(name), 0, false)
        assertEqual(#w.errors, 0, tostring(w.errors[1]))
    end
    function w.say(text, name) w.sayIn("CHAT_MSG_CHANNEL", 2, "Trade - Sampletown", text, name or "Mocka") end
    -- each text once, by one player after another: Mocka, Mockb, ...
    function w.round(texts, people)
        for i, text in ipairs(texts) do w.say(text, "Mock" .. string.char(96 + (i - 1) % (people or #texts) + 1)) end
    end
    function w.look()
        for _ = 1, 100000 do if iNS.Learn.Step(1000) then return iNS.Learn.Suggestions() end end
        error("the search never ends")
    end
    return iNS, w, m
end

-- Five ads of one kind by five players, with nothing else in common.
local GEMS = { "wts moongem 2g", "wtb moongem pst", "wts moongem stack 5g", "WTS [Moongem] cheap", "wtb moongem now" }

local function terms(s)
    local out = {}
    for i, group in ipairs(s.cond.any) do out[i] = table.concat(group, "/") end
    return table.concat(out, " + ")
end
local function list(all)
    local out = {}
    for i, s in ipairs(all) do out[i] = terms(s) end
    return table.concat(out, ", ")
end

-- The steps of a search, one a frame; each is a timer without a delay. How many ran.
local function frames(m, most)
    local ran = 0
    while ran < (most or 1000) do
        local due
        for i, timer in ipairs(m.__timers) do
            if timer.delay == 0 then due = table.remove(m.__timers, i) break end
        end
        if not due then return ran end
        ran = ran + 1
        due.fn()
    end
    return ran
end

-- What runs once a minute, with the search it starts; the second is without.
local function minute(iNS, m)
    for _, timer in ipairs(m.__timers) do
        if timer.delay == iNS.Learn.EVERY then return function() timer.fn() frames(m) end, timer.fn end
    end
    error("the timer is not armed")
end

test("learn_same_ad_four_times", function()
    local _, w = fresh()
    for i = 1, 3 do w.say("visit the moonbright tavern beside harbor gate " .. i .. "x") end
    assertEqual(#w.look(), 0, "three times is not enough")
    w.say("visit the moonbright tavern beside harbor gate 4x")
    local all = w.look()
    assertEqual(#all, 1)
    assertEqual(all[1].caught, 4)
    assertEqual(all[1].alsoCatches, 0)
    assertEqual(#all[1].cond.any, 3, "three of its words")
    assertTrue(all[1].name:find("^Ad: ") ~= nil, all[1].name)
    assertEqual(all[1].examples[1], "visit the moonbright tavern beside harbor gate 4x", "as it was said last")
end)

test("learn: the same ad counts only within its hour, and only from one sender", function()
    local _, w = fresh()
    for _ = 1, 4 do
        w.say("visit the moonbright tavern")
        w.at = w.at + 1300
    end
    assertEqual(#w.look(), 0, "four times in 65 minutes")
    local _, v = fresh()
    v.say("visit the moonbright tavern", "Mocka")
    v.say("visit the moonbright tavern", "Mocka")
    v.say("visit the moonbright tavern", "Mockb")
    v.say("visit the moonbright tavern", "Mockb")
    assertEqual(#v.look(), 0, "twice each by two")
end)

test("learn_phrase_needs_three_senders", function()
    local _, w = fresh()
    w.round({ GEMS[1], GEMS[2], GEMS[3], GEMS[4], GEMS[5], "lfm moongem mine", "wts big moongem 4g" }, 2)
    assertEqual(list(w.look()), "", "seven messages by two players")
    w.say("wtb moongem please", "Mockc")
    local all = w.look()
    assertEqual(list(all), "moongem")
    assertEqual(all[1].caught, 8)
    assertEqual(all[1].name, "Moongem")
    assertEqual(#all[1].examples, 3)
end)

test("learn: four messages of a kind are not enough, the fifth is, and a day later they are forgotten", function()
    local _, w = fresh()
    w.round({ GEMS[1], GEMS[2], GEMS[3], GEMS[4] })
    assertEqual(#w.look(), 0)
    w.at = w.at + 86400
    w.say(GEMS[5], "Mocke")
    assertEqual(#w.look(), 0, "the four are a day old")
end)

test("learn: a phrase of several words is found, and the longest of equals is offered once", function()
    local _, w = fresh()
    w.round({ "wts silver moon bracelet 2g", "wtb silver moon bracelet", "wts silver moon bracelet and other things",
              "lf silver moon bracelet", "wts silver moon bracelet 9g today" })
    assertEqual(list(w.look()), "silver moon bracelet")
end)

test("learn_ignores_matched", function()
    local iNS, w = fresh()
    for _ = 1, 6 do w.say("sampleware beside the harbor gate") end
    assertEqual(iNS.Learn.Status().held, 0)
    assertEqual(#w.look(), 0)
end)

test("learn: what a new rule matches is dropped, with the suggestion about it", function()
    local iNS, w = fresh()
    w.round(GEMS)
    assertEqual(#w.look(), 1)
    iNS.Rules.Save("rules", { name = "Mine", tags = { "ware" }, cond = { any = { { "moongem" } }, none = {} } })
    assertEqual(#w.look(), 0)
    assertEqual(iNS.Learn.Status().held, 0)
end)

test("learn_ignores_private_chat", function()
    local iNS, w, m = fresh({ before = function(iNS)
        for key in pairs(iNS.db.profile.watch) do iNS.db.profile.watch[key] = true end
    end })
    for _, event in ipairs({ "GUILD", "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING", "SYSTEM", "WHISPER", "BN_WHISPER" }) do
        for i = 1, 5 do w.sayIn("CHAT_MSG_" .. event, 0, "", "visit the moonbright tavern", "Mock" .. i) end
    end
    assertEqual(iNS.Learn.Status().held, 0)
    -- nor when they are handed over directly
    for _, channel in ipairs({ "guild", "party", "raid", "system", "whisper", "officer" }) do
        iNS.Learn.See({ kind = "chat", channel = channel, sender = "Mocka", guid = w.guid("Mocka"), raw = "wts moongem" },
            iNS.Clean.Text("wts moongem"))
    end
    iNS.Learn.See({ kind = "addon", addon = "Mockaddon", raw = "wts moongem" }, iNS.Clean.Text("wts moongem"))
    assertEqual(iNS.Learn.Status().held, 0)
    -- say, yell and a player's own channel are public
    w.sayIn("CHAT_MSG_SAY", 0, "", "wts moongem", "Mocka")
    w.sayIn("CHAT_MSG_YELL", 0, "", "wtb other things", "Mockb")
    w.sayIn("CHAT_MSG_CHANNEL", 0, "Samplechannel", "wts moongem", "Mockc")
    assertEqual(iNS.Learn.Status().held, 3)
    assertTrue(m ~= nil)
end)

test("learn: a hidden line is not counted", function()
    local iNS, w, m = fresh({ mock = function(mock) mock.issecretvalue = T.isSecret end })
    m.__fire("CHAT_MSG_CHANNEL", T.secret("wts moongem"), "Mocka", "", "", "", "", 2, 2, "Trade - Sampletown", 0, 1, w.guid("Mocka"), 0, false)
    m.__fire("CHAT_MSG_CHANNEL", "wts moongem", "Mocka", "", "", "", "", 2, 2, "Trade - Sampletown", 0, 2, T.secret(w.guid("Mocka")), 0, false)
    assertEqual(iNS.Learn.Status().held, 0)
    assertEqual(#w.errors, 0, tostring(w.errors[1]))
end)

test("learn: a line shown in several windows counts once, with or without an id", function()
    for _, id in ipairs({ 7, 0 }) do
        local iNS, w, m = fresh()
        for round = 1, 3 do
            m.__now = round * 10
            local line = id == 0 and 0 or id + round
            m.__fire("CHAT_MSG_CHANNEL", "visit the moonbright tavern", "Mocka", "", "", "", "", 2, 2, "Trade - Sampletown", 0, line, "Player-1-A", 0, false)
            for _ = 1, 3 do
                m.__filters.CHAT_MSG_CHANNEL(m.DEFAULT_CHAT_FRAME, "CHAT_MSG_CHANNEL", "visit the moonbright tavern", "Mocka", "", "",
                    "", "", 2, 2, "Trade - Sampletown", 0, line, "Player-1-A", 0, false)
            end
        end
        assertEqual(#w.look(), 0, "said three times, id " .. id)
        assertEqual(iNS.Learn.Status().held, 1)
    end
end)

test("learn_ignores_friends_guild_group_self", function()
    local iNS, w = fresh()
    w.me, w.friends[w.guid("Mocka")], w.guild[w.guid("Mockb")], w.group[w.guid("Mockc")] = w.guid("Mockd"), true, true, true
    for _, name in ipairs({ "Mocka", "Mockb", "Mockc", "Mockd" }) do
        for _ = 1, 5 do w.say("visit the moonbright tavern", name) end
    end
    assertEqual(iNS.Learn.Status().held, 0)
    assertEqual(#w.look(), 0)
end)

test("learn_plain_talk_not_suggested", function()
    local _, w = fresh()
    for round = 1, 4 do
        w.round({ "anyone know where the trainer is", "is the server lagging for you too " .. round, "good morning everyone",
                  "server lagging again", "lol the server lagging", "the auction house is over there", "is the server lagging or me",
                  "server lagging so hard" }, 8)
        for i = 1, 8 do w.say("something else number " .. round * 10 + i, "Mockother" .. round .. i) end
        w.at = w.at + 4000
        assertEqual(list(w.look()), "", "round " .. round)
    end
end)

test("learn: talk repeated a few times by the same people is still talk, and is warned about", function()
    local _, w = fresh()
    for _ = 1, 2 do w.round({ "server lagging again", "yeah server lagging", "is the server lagging" }) end
    assertEqual(list(w.look()), "", "each said twice")
    local _, v = fresh()
    v.round(GEMS)
    for _ = 1, 2 do v.say("that moongem looks nice", "Mockx") end
    local all = v.look()
    assertEqual(all[1].caught, 5)
    assertEqual(all[1].alsoCatches, 2, "said twice, and no ad")
    -- the same ad stays one when it comes more rarely later on
    local _, u = fresh()
    for _ = 1, 4 do u.say("visit the moonbright tavern") end
    assertEqual(#u.look(), 1)
    for _ = 1, 25 do
        u.at = u.at + 2000
        u.say("visit the moonbright tavern")
        all = u.look()
        assertEqual(#all, 1)
    end
    assertEqual(all[1].caught, 29)
    assertEqual(all[1].alsoCatches, 0)
end)

test("learn_single_word_needs_opening", function()
    local iNS, w = fresh()
    w.round({ "that moongem is pretty", "found a moongem", "my moongem broke", "moongem or sungem", "never saw one moongem", "moongem lol" })
    assertEqual(#w.look(), 0)
    assertEqual(iNS.db.global.learned.phrases.moongem, nil, "not even counted")
    local jNS, v = fresh()
    v.round({ "wts moongem", "lf 2 moongem", "moongem 2 g", "5k moongem", "lfm moongem" })
    assertEqual(#jNS.db.global.learned.phrases.moongem, 5, "after an opening word, past a number, and beside a price")
end)

test("learn_joins_spellings", function()
    local _, w = fresh()
    w.round({ "wts teleport 2g", "teleport 3g who", "wtb telepert", "wts telepert 1g", "wts teleport to town" })
    local all = w.look()
    assertEqual(list(all), "teleport/telepert", "counted together, the one said most first")
    assertEqual(all[1].caught, 5)
    -- another word is not another spelling
    local _, v = fresh()
    v.round({ "wts port 2g", "port 3g who", "wtb sort", "wts sort 1g", "wts port to town" })
    assertEqual(list(v.look()), "")
end)

test("learn: a letter changed in one word of a phrase is another spelling of the phrase", function()
    local _, w = fresh()
    w.round({ "wts silver bracelet 2g", "wtb silver bracelet", "lf silver bracelt", "wts shiny silver bracelt", "a silver bracelet 3g" })
    assertEqual(list(w.look()), "silver bracelet/silver bracelt")
end)

test("learn_warns_ordinary_chat", function()
    local iNS, w = fresh()
    w.round(GEMS)
    w.say("that moongem looks nice", "Mockx")
    w.say("who dropped a moongem here", "Mocky")
    local all = w.look()
    assertEqual(list(all), "moongem")
    assertEqual(all[1].caught, 5)
    assertEqual(all[1].alsoCatches, 2)
    -- once it catches more ordinary chat than ads, it is taken back, and does not return
    w.round({ "my moongem broke", "a moongem for the blacksmith quest", "is moongem better than sungem", "moongem lol" })
    assertEqual(#w.look(), 0)
    assertEqual(#w.look(), 0)
    assertTrue(iNS ~= nil)
end)

test("learn_side_of_a_suggestion", function()
    -- all of one side: the rule asks for it, and the word that says no more goes
    local iNS, w = fresh()
    w.round({ "wts silver bracelet", "selling silver bracelet", "wts silver bracelet 2g", "WTS [Silver Bracelet] pst", "wts silver bracelet now" })
    local s = w.look()[1]
    assertEqual(iNS.RuleText.Format(s.cond), '"silver bracelet" =offer')
    assertEqual(s.name, "Silver bracelet")
    assertEqual(s.caught, 5, "the one that says it another way too")
    assertEqual(s.alsoCatches, 0)
    -- one ad again and again
    local jNS, v = fresh()
    for _ = 1, 4 do v.say("wtb moonbright lantern") end
    assertEqual(jNS.RuleText.Format(v.look()[1].cond), "moonbright + lantern =wanted")
    -- both sides, and none: no side, and nothing is taken out
    local kNS, u = fresh()
    u.round(GEMS)
    assertEqual(kNS.RuleText.Format(u.look()[1].cond), "moongem")
    local lNS, x = fresh()
    for _ = 1, 4 do x.say("wts or wtb moonbright") end
    assertEqual(x.look()[1].cond.side, nil)
    assertTrue(lNS.RuleText.Format(x.look()[1].cond):find("wts") ~= nil)
    -- "lf" alone reads as wanted, and this is room in a group: it stays
    local mNS, y = fresh()
    y.round({ "LF tank moonvale", "lf tank moonvale crypt", "LF tank moonvale now", "lf tank moonvale fast", "LF tank moonvale pls" })
    local cond = y.look()[1].cond
    assertEqual(cond.side, "offer")
    assertTrue(mNS.Rules.Compile(cond) ~= nil)
end)

test("learn: asking for a side makes no ad of ordinary talk", function()
    -- red under: every message on the side counted as an ad, so the words went and nothing warned of what that catches
    local iNS, w = fresh()
    w.round({ "wtb silver bracelet", "wtb silver bracelet 2g", "WTB [Silver Bracelet] pst", "wtb silver bracelet now", "wtb silver bracelet cheap" })
    w.say("i am still looking for my first silver bracelet lol", "Mockx")
    local s = w.look()[1]
    assertEqual(iNS.RuleText.Format(s.cond), '"wtb silver bracelet"', "the words stay where the side alone would catch more")
    assertEqual(s.alsoCatches, 0)
    -- said after it was suggested: the card warns
    local jNS, v = fresh()
    v.round({ "wts silver bracelet", "selling silver bracelet", "wts silver bracelet 2g", "WTS [Silver Bracelet] pst", "wts silver bracelet now" })
    assertEqual(jNS.RuleText.Format(v.look()[1].cond), '"silver bracelet" =offer')
    v.say("he is selling a silver bracelet", "Mockx")
    assertEqual(v.look()[1].alsoCatches, 1)
end)

test("learn: the ad of one player still goes for the phrase many use when the side took its opening word", function()
    local iNS, w = fresh()
    for _ = 1, 4 do w.say("wtb moongem") end
    local s = w.look()[1]
    assertEqual(iNS.RuleText.Format(s.cond), "moongem =wanted")
    w.round({ "wts big moongem 2g", "wts moongem crate 3g", "wts moongem stack 5g", "wts raw moongem", "wts moongem now" })
    assertEqual(list(w.look()), "moongem")
    assertEqual(w.look()[1].cond.side, nil)
end)

test("learn_tag_guess", function()
    local rules = {
        { id = "ware", name = "Ware", when = "sampleware / moongem + crate / wts", tags = { "ware" } },
        { id = "ride", name = "Ride", when = "{rides} + safely", tags = { "ride" } },
    }
    local _, w = fresh({ rules = rules })
    for _ = 1, 4 do w.say("join our samplecart along the river") end
    local all = w.look()
    assertEqual(all[1].tag, "ride", "a word of a list in that tag's rule")
    assertEqual(all[1].newTag, nil)
    local _, v = fresh({ rules = rules })
    v.round({ "wtb moongem 1g", "wtb moongem pst", "wtb moongem 5g", "lf moongem", "wtb moongem now" })
    assertEqual(v.look()[1].tag, "ware")
    local _, u = fresh()
    u.round(GEMS)
    all = u.look()
    assertEqual(all[1].tag, nil, "no rule shares a word")
    assertEqual(all[1].newTag, "Moongem")
end)

test("learn_not_now_returns_when_grown", function()
    local iNS, w = fresh()
    w.round(GEMS)
    assertTrue(iNS.Learn.Dismiss(w.look()[1].id))
    assertEqual(#iNS.Learn.Suggestions(), 0)
    assertEqual(#w.look(), 0)
    w.round({ GEMS[1], GEMS[2], GEMS[3], GEMS[4] })
    assertEqual(#w.look(), 0, "four more")
    w.say(GEMS[5], "Mocke")
    assertEqual(list(w.look()), "moongem", "five more")
    assertEqual(iNS.Learn.Status().later, 0)
    -- and the ad of one player
    local jNS, v = fresh()
    for _ = 1, 4 do v.say("visit the moonbright tavern") end
    jNS.Learn.Dismiss(v.look()[1].id)
    for _ = 1, 3 do v.say("visit the moonbright tavern") end
    assertEqual(#v.look(), 0)
    v.say("visit the moonbright tavern")
    assertEqual(#v.look(), 1)
    assertFalse(jNS.Learn.Dismiss("nothing"))
end)

test("learn_never_stays_away", function()
    local iNS, w = fresh()
    w.round(GEMS)
    local id = w.look()[1].id
    assertTrue(iNS.Learn.Dismiss(id, true))
    for _ = 1, 4 do w.round(GEMS) end
    w.round({ "wts blue moongem 2g", "wtb blue moongem", "lf blue moongem", "wts blue moongem 4g", "wts blue moongem" })
    assertEqual(list(w.look()), "", "nor under a longer name")
    assertEqual(iNS.Learn.Never()[1].name, "Moongem")
    assertTrue(iNS.Learn.Allow(id))
    assertFalse(iNS.Learn.Allow(id))
    assertTrue(#w.look() > 0, "and it can be taken off the list")
end)

test("learn_accept_makes_player_rule", function()
    local iNS, w = fresh()
    w.round(GEMS)
    w.say("wts blue sungem", "Mockz")
    local s = w.look()[1]
    assertEqual(#iNS.Store.Query(), 0)
    local id = iNS.Learn.Accept(s.id)
    local rule = iNS.Rules.Get("rules", id)
    assertFalse(rule.shipped)
    assertTrue(rule.enabled)
    assertEqual(iNS.RuleText.Format(rule.cond), "moongem")
    assertEqual(iNS.Rules.Get("tags", rule.tags[1]).name, "Moongem", "with the tag it proposed")
    assertEqual(#iNS.Learn.Suggestions(), 0)
    -- the ones still held are on the board, and chat has shown them
    local rows = iNS.Store.Query()
    assertEqual(#rows, 5)
    assertEqual(rows[1].tags[1], rule.tags[1])
    assertEqual(rows[1].shown, true)
    assertEqual(rows[1].last, START + 5, "at the time it was said")
    -- red under: a message counted twice, or left under Unfiltered beside the ad
    for _, row in ipairs(rows) do assertEqual(row.count, 1) end
    assertEqual(#iNS.Store.Query({ tag = iNS.Store.UNFILTERED }), 1, "the one the rule does not match")
    assertEqual(iNS.Learn.Status().held, 1, "the rest is still held")
    assertEqual(iNS.Learn.Accept(s.id), nil)
    w.say("wts moongem again", "Mockq")
    assertEqual(#iNS.Store.Query(), 6, "and the next one is tagged as it comes")
end)

test("learn: accepting an edited rule saves the edit, and a bad one keeps the suggestion", function()
    local iNS, w = fresh()
    w.round(GEMS)
    local s = w.look()[1]
    local id, err = iNS.Learn.Accept(s.id, { name = " ", cond = s.cond, tags = { "ware" } })
    assertEqual(id, nil)
    assertTrue(type(err) == "string")
    assertEqual(#iNS.Learn.Suggestions(), 1)
    id = iNS.Learn.Accept(s.id, { name = "Shiny", cond = { any = { { "wtb" }, { "moongem" } }, none = {} }, tags = { "ware" } })
    assertEqual(iNS.Rules.Get("rules", id).name, "Shiny")
    assertEqual(#iNS.Store.Query(), 2, "only what the edited rule matches")
end)

test("learn_caps_hold", function()
    local iNS, w = fresh()
    local Learn = iNS.Learn
    local n = 0
    local function word() n = n + 1 return "w" .. ("%05d"):format(n):gsub("%d", function(d) return string.char(97 + d) end) end
    for i = 1, 700 do
        local text = "wts " .. word() .. " " .. word() .. " " .. word() .. " " .. word()
        w.say(text, "Mock" .. word())
        if i <= 400 then w.say(text, "Mock" .. word()) end      -- said twice, so its phrases are counted
    end
    local status = Learn.Status()
    assertEqual(status.held, Learn.MAX_HELD)
    assertEqual(status.phrases, Learn.MAX_PHRASES)
    -- the rarest and oldest go first
    local keep = 0
    for _ = 1, 3 do w.say("wts stillhere", "Mocka") end
    w.look()
    assertTrue(Learn.Status().phrases < Learn.MAX_PHRASES, "room is made")
    for _ = 1, 3 do w.say("wts stillhere", "Mockb") end
    for _ in pairs(iNS.db.global.learned.phrases) do keep = keep + 1 end
    assertEqual(keep, Learn.Status().phrases)
    assertTrue(iNS.db.global.learned.phrases.stillhere ~= nil)
    for _, times in pairs(iNS.db.global.learned.phrases) do assertTrue(#times <= 50) end
    -- at most ten suggestions, the strongest
    local kNS, u = fresh()
    for ad = 1, 13 do
        local text = ("%s %s %s"):format(word(), word(), word())
        for _ = 1, 4 + ad do u.say(text, "Mock" .. ad) end
    end
    local all = u.look()
    assertEqual(#all, kNS.Learn.MAX_OPEN)
    assertEqual(all[1].caught, 17)
    assertEqual(all[10].caught, 8)
    assertEqual(#u.look(), 10, "and it stays so")
end)

-- Every string of a saved table, keys too.
local function strings(t, out)
    out = out or {}
    for k, v in pairs(t) do
        out[#out + 1] = tostring(k):lower()
        if type(v) == "table" then strings(v, out) else out[#out + 1] = tostring(v):lower() end
    end
    return out
end

test("learn_saves_no_names", function()
    local iNS, w = fresh()
    for i, text in ipairs(GEMS) do w.say(text .. " whisper Zanbro" .. i .. " or ZANBRO" .. i .. "-Samplerealm", "Zanbro" .. i) end
    for _ = 1, 5 do w.say("moonbright tavern open whisper zanbrox for harbor directions", "Zanbrox") end
    local all = w.look()
    assertEqual(#all, 2)
    iNS.Learn.Dismiss(all[2].id, true)
    for _, s in ipairs(strings(iNS.db.global.learned)) do
        assertFalse(s:find("zanbro", 1, true) ~= nil, "a sender's name was saved: " .. s)
        assertFalse(s:find("player%-") ~= nil, "a sender's id was saved: " .. s)
    end
    assertTrue(#all[1].examples > 0, "the examples are there without it")
end)

test("learn: each word of a two-word name is a name", function()
    local iNS, w = fresh()
    for _ = 1, 5 do w.say("wts moongem 2g whisper Zanbro", "Zanbro Mockquill") end
    for _ = 1, 5 do w.say("moonbright tavern open whisper MOCKQUILL for harbor", "Zanbro Mockquill") end
    for _ = 1, 5 do w.say("wtb sungem |cffffffffZanbro Mockquill|r or |Hplayer:Zanbro Mockquill|h[Zanbro Mockquill]|h", "Zanbro Mockquill") end
    local all = w.look()
    assertEqual(#all, 3)
    local examples = {}
    for _, s in ipairs(all) do examples[#examples + 1] = s.examples[1] end
    table.sort(examples)
    assertEqual(table.concat(examples, "\n"), "moonbright tavern open whisper ... for harbor\n"
        .. "wtb sungem |cffffffff...|r or |Hplayer:...|h[...]|h\nwts moongem 2g whisper ...")
    for _, s in ipairs(strings(iNS.db.global.learned)) do
        assertFalse(s:find("zanbro", 1, true) ~= nil or s:find("mockquill", 1, true) ~= nil, "a sender's name was saved: " .. s)
    end
end)

test("learn: a name inside a longer word takes the whole word out, and a rule for that word still ends the suggestion", function()
    local iNS, w = fresh()
    for _ = 1, 5 do w.say("wts portal to sampletown", "Port") end
    local all = w.look()
    assertEqual(#all, 1)
    assertEqual(all[1].examples[1], "wts ... to sampletown")
    iNS.Rules.Save("rules", { name = "Mine", tags = { "ware" }, cond = { any = { { "portal" } }, none = {} } })
    assertEqual(#w.look(), 0)
    -- a short name is only a name on its own
    local _, v = fresh()
    for _ = 1, 5 do v.say("wts portal to sampletown, ask Al", "Al") end
    assertEqual(v.look()[1].examples[1], "wts portal to sampletown, ask ...")
end)

test("learn: phrase counts and suggestions outlast the session, the people do not", function()
    local iNS, w = fresh()
    w.round({ GEMS[1], GEMS[2], GEMS[3] })
    for _ = 1, 4 do w.say("visit the moonbright tavern") end
    assertEqual(#w.look(), 1)
    local jNS, v = fresh({ before = function(new) new.db.global.learned = iNS.db.global.learned end })
    assertEqual(#v.look(), 1, "the suggestion is still there")
    v.round({ GEMS[4], GEMS[5] })
    assertEqual(#v.look(), 1, "five messages, but only two players this session")
    v.say(GEMS[1], "Mockz")
    assertEqual(#v.look(), 2)
    -- one that is as old as the ads are kept goes
    v.at = v.at + jNS.db.global.keep + 1
    assertEqual(jNS.Learn.Status().open, 2)
end)

test("learn: old suggestions go with the ads, at login and once a minute", function()
    local iNS, w, m = fresh()
    w.round(GEMS)
    w.look()
    w.at = w.at + iNS.db.global.keep + 10
    minute(iNS, m)()
    assertEqual(#iNS.Learn.Suggestions(), 0)
end)

test("learn: what is too old to be kept is not suggested anew, until it is said again", function()
    -- red under: a phrase counted over a day and ads kept for an hour, so that one suggestion goes and comes every minute
    local iNS, w, m = fresh()
    local run = minute(iNS, m)
    w.round(GEMS)
    assertEqual(#w.look(), 1)
    w.at = w.at + iNS.db.global.keep + 10
    for _ = 1, 3 do
        w.say("where is the harbor")
        run()
        assertEqual(#iNS.Learn.Suggestions(), 0)
    end
    w.say(GEMS[1])
    run()
    assertEqual(#iNS.Learn.Suggestions(), 1, "somebody sells it again")
    -- with "this session only" nothing is too old
    local jNS, v = fresh()
    jNS.db.global.keep = 0
    v.round(GEMS)
    v.at = v.at + 7200
    assertEqual(#v.look(), 1)
end)

test("learn: with ads kept for this session only, suggestions are not saved", function()
    local iNS, w = fresh()
    iNS.db.global.keep = 0
    w.round(GEMS)
    assertEqual(#w.look(), 1)
    assertEqual(#iNS.db.global.learned.open, 0)
    iNS.db.global.keep = 86400
    assertEqual(#iNS.Learn.Suggestions(), 1)
    assertEqual(#iNS.db.global.learned.open, 1)
end)

test("learn: a changed time to keep ads holds for the open suggestions at once", function()
    local iNS, w = fresh()
    w.round(GEMS)
    w.look()
    assertEqual(#iNS.db.global.learned.open, 1)
    -- red under: messages of other players that stay in the file until the next minute's look
    iNS.SetByPath("global.keep", 0)
    assertEqual(#iNS.db.global.learned.open, 0, "nothing is saved")
    assertEqual(iNS.Learn.Status().open, 1, "it is still there")
    iNS.SetByPath("global.keep", 86400)
    w.at = w.at + 2 * 3600
    iNS.SetByPath("global.keep", 3600)
    assertEqual(iNS.Learn.Status().open, 0, "older than ads are kept now")
end)

test("learn: during a demo the time to keep ads is about the player's own suggestions", function()
    local iNS, w = fresh()
    w.round(GEMS)
    w.look()
    iNS.World.Enter("test")
    iNS.SetByPath("global.keep", 0)
    assertEqual(#iNS.db.global.learned.open, 0)
    iNS.World.Leave()
    assertEqual(#iNS.Learn.Suggestions(), 1)
    assertEqual(#iNS.db.global.learned.open, 0)
end)

test("learn_off_clears", function()
    local iNS, w = fresh()
    w.round(GEMS)
    for _ = 1, 4 do w.say("visit the moonbright tavern") end
    local all = w.look()
    assertEqual(#all, 2)
    iNS.Learn.Dismiss(all[2].id, true)
    iNS.Learn.SetOn(false)
    local s = iNS.Learn.Status()
    assertEqual(("%s %d %d %d %d"):format(tostring(s.on), s.held, s.phrases, s.open, s.later), "false 0 0 0 0")
    assertEqual(next(iNS.db.global.learned.phrases), nil)
    assertEqual(s.never, 1, "the player's own list stays")
    w.round(GEMS)
    assertEqual(iNS.Learn.Status().held, 0, "and nothing is counted")
    assertEqual(#w.look(), 0)
    iNS.Learn.SetOn(true)
    w.round(GEMS)
    assertEqual(#w.look(), 1, "on again")
end)

test("learn_limits_from_settings", function()
    local iNS, w = fresh()
    local set = iNS.db.global.learn
    assertEqual(("%d %d %d %d %d"):format(set.adRepeats, set.adWithin, set.phraseMessages, set.phrasePlayers, set.phraseWithin), "4 3600 5 3 86400")
    set.adRepeats, set.adWithin, set.phraseMessages, set.phrasePlayers = 2, 600, 3, 2
    w.say("visit the moonbright tavern")
    w.at = w.at + 700
    w.say("visit the moonbright tavern")
    assertEqual(#w.look(), 0, "not within ten minutes")
    w.say("visit the moonbright tavern")
    assertEqual(#w.look(), 1)
    w.round({ GEMS[1], GEMS[2], GEMS[3] }, 2)
    assertEqual(#w.look(), 2)
    -- each is kept within its range
    set.adRepeats, set.adWithin, set.phraseMessages, set.phrasePlayers, set.phraseWithin = 1, 5, 900, 900, "x"
    local l = iNS.Learn.Limits()
    assertEqual(("%d %d %d %d %d"):format(l.adRepeats, l.adWithin, l.phraseMessages, l.phrasePlayers, l.phraseWithin), "2 600 50 20 86400")
end)

test("learn_limit_change_applies_to_counts", function()
    local iNS, w = fresh()
    local set = iNS.db.global.learn
    iNS.db.global.keep = 604800     -- so that the limits alone decide
    w.round({ GEMS[1], GEMS[2], GEMS[3] })
    w.say("visit the moonbright tavern")
    w.at = w.at + 7200
    w.say("visit the moonbright tavern")
    assertEqual(#w.look(), 0)
    set.phraseMessages = 3
    assertEqual(list(w.look()), "moongem", "what was counted before the change")
    set.adRepeats, set.adWithin = 2, 86400
    assertEqual(#w.look(), 2)
    -- a longer window reaches back past the old one
    local jNS, v = fresh()
    jNS.db.global.keep = 604800
    v.round(GEMS)
    v.at = v.at + 3 * 86400
    assertEqual(#v.look(), 0)
    jNS.db.global.learn.phraseWithin = 604800
    assertEqual(#v.look(), 1)
end)

test("learn: a changed limit, or one taken off the never list, starts a search although nothing new was said", function()
    local iNS, w, m = fresh()
    local tick = minute(iNS, m)
    w.round({ GEMS[1], GEMS[2], GEMS[3] })
    tick()
    assertEqual(#iNS.Learn.Suggestions(), 0)
    iNS.db.global.learn.phraseMessages = 3
    tick()
    local all = iNS.Learn.Suggestions()
    assertEqual(list(all), "moongem")
    iNS.Learn.Dismiss(all[1].id, true)
    tick()
    assertEqual(#iNS.Learn.Suggestions(), 0)
    iNS.Learn.Allow(all[1].id)
    tick()
    assertEqual(#iNS.Learn.Suggestions(), 1)
end)

test("learn: a limit changed while a search waits is used by the next one", function()
    local ms = 0
    local iNS, w, m = fresh({ mock = function(mock) mock.debugprofilestop = function() ms = ms + 0.3 return ms end end })
    local _, tick = minute(iNS, m)
    w.round({ GEMS[1], GEMS[2], GEMS[3] })
    tick()
    assertEqual(frames(m, 1), 1)
    w.combat = true
    assertEqual(frames(m), 1, "it takes more than one step, and waits in a fight")
    iNS.db.global.learn.phraseMessages = 3
    w.combat = false
    m.LibStub("LibKa0s-Stepper-1.0").__combatFrame:__fire("OnEvent", "PLAYER_REGEN_ENABLED")
    assertTrue(frames(m) > 0, "it goes on after the fight")
    tick()
    frames(m)
    assertEqual(list(iNS.Learn.Suggestions()), "moongem")
end)

test("learn_players_never_above_messages", function()
    local iNS = fresh()
    iNS.db.global.learn.phraseMessages, iNS.db.global.learn.phrasePlayers = 4, 15
    assertEqual(iNS.Learn.Limits().phrasePlayers, 4)
end)

test("learn: the search stops when its time is up and finds the same in small steps", function()
    local ms = 0
    local iNS, w = fresh({ mock = function(mock) mock.debugprofilestop = function() ms = ms + 0.1 return ms end end })
    w.round(GEMS)
    local steps = 1
    while not iNS.Learn.Step(0.35) do
        steps = steps + 1
        if steps == 5 then w.say("wts moongem in between", "Mockz") end
    end
    assertTrue(steps > 5, steps .. " steps")
    assertEqual(#iNS.Learn.Suggestions(), 1)
    -- turning it off or answering in the middle of a search is safe
    iNS.Learn.Step(0.35)
    iNS.Learn.Accept(iNS.Learn.Suggestions()[1].id)
    assertEqual(list(w.look()), "")
    iNS.Learn.Step(0.35)
    iNS.Learn.SetOn(false)
    assertTrue(iNS.Learn.Step(0.35))
end)

test("learn: the search runs from a timer once a minute, never in combat, and stops with the addon", function()
    local iNS, w, m = fresh()
    local tick = minute(iNS, m)
    local heard = {}
    local ear = iNS.NewBusTarget()
    ear:RegisterMessage(iNS.MSG.SUGGESTIONS_CHANGED, function(_, id) heard[#heard + 1] = tostring(id) end)
    w.round(GEMS)
    w.combat = true
    tick()
    assertEqual(#iNS.Learn.Suggestions(), 0)
    w.combat = false
    tick()
    assertEqual(#iNS.Learn.Suggestions(), 1)
    assertEqual(table.concat(heard, " "), iNS.Learn.Suggestions()[1].id, "announced once, by its id")
    local searches, real = 0, iNS.Learn.Step
    iNS.Learn.Step = function(...) searches = searches + 1 return real(...) end
    tick()
    assertEqual(searches, 0, "nothing new was said")
    iNS.SetByPath("enabled", false)
    w.round(GEMS)
    assertEqual(iNS.Learn.Status().held, 5, "nothing is read while the addon is off")
end)

test("learn: a slow pattern is not blamed again when held messages are looked at again", function()
    local iNS, w = fresh({ rules = {} })
    T.ownRule(iNS, { id = "ware", name = "Ware", cond = { regex = "(a+)+b" }, tags = { "ware" } })
    w.say(("a"):rep(40) .. " wts", "Mocka")
    for i = 1, 5 do
        iNS.Rules.Save("rules", { name = "Mine " .. i, tags = { "ware" }, cond = { any = { { "moongem" } }, none = {} } })
        w.look()
    end
    assertFalse(iNS.Rules.IsStopped("ware"))
end)

-- ── the language filter ─────────────────────────────────────────────────────────────────────

local AMBER = { "продам янтарь 2g", "wts янтарь дешево", "wtb янтарь быстро", "wts янтарь стопка 5g", "wtb янтарь сейчас" }

test("learn: what the filter takes is not learned, and what was held or suggested goes", function()
    local iNS, w = fresh({ filter = true })
    w.round(AMBER)
    assertEqual(iNS.Learn.Status().held, 0)
    assertEqual(iNS.Learn.Status().phrases, 0)
    assertEqual(#w.look(), 0)
    -- held and suggested while the script was off
    assertTrue(iNS.SetByPath("languages.cyrillic", false))
    w.round(AMBER)
    w.round(GEMS)
    assertEqual(#w.look(), 2)
    assertTrue(iNS.SetByPath("languages.cyrillic", true))
    assertEqual(list(w.look()), "moongem", "the one in Cyrillic went, the other stays")
    assertEqual(iNS.Learn.Status().held, #GEMS)
end)

test("learn: a change of the filter's settings, or its tag put back, is looked at within the minute", function()
    local iNS, w, m = fresh({ filter = true })
    local run = minute(iNS, m)
    assertTrue(iNS.SetByPath("languages.share", 1))
    w.round(AMBER)
    run()
    assertEqual(#iNS.Learn.Suggestions(), 1, "a few of the letters are Latin")
    -- red under: a minute that starts no search because no message came
    assertTrue(iNS.SetByPath("languages.share", 0.1))
    run()
    assertEqual(#iNS.Learn.Suggestions(), 0)
    assertEqual(iNS.Learn.Status().held, 0)
    iNS.Rules.Remove("tags", "languages")
    w.round(AMBER)
    run()
    assertEqual(#iNS.Learn.Suggestions(), 1, "without the tag the filter is off")
    iNS.Rules.Reset("tags", "languages")
    run()
    assertEqual(#iNS.Learn.Suggestions(), 0)
end)

test("learn: after a login a suggestion the filter covers goes by its examples", function()
    local iNS, w = fresh({ filter = true })
    iNS.SetByPath("languages.cyrillic", false)
    w.round(AMBER)
    assertEqual(#w.look(), 1)
    local saved = { global = { learned = iNS.db.global.learned } }
    local jNS, v = fresh({ filter = true, saved = saved })
    assertEqual(#jNS.Learn.Suggestions(), 1)
    assertEqual(#v.look(), 0)
end)

test("learn: an addon rule covers no player's message", function()
    local iNS, w = fresh()
    iNS.Rules.Save("rules", { name = "All", source = "addon", cond = { any = {}, none = {} }, tags = { "ride" } })
    iNS.Rules.Save("rules", { name = "Gems", source = "addon", cond = iNS.RuleText.Parse("moongem"), tags = { "ride" } })
    w.round(GEMS)
    local s = w.look()[1]
    -- red under: messages dropped as if a rule had them, or a tag guessed from words that are not about players
    assertEqual(terms(s), "moongem")
    assertEqual(s.tag, nil)
    assertEqual(#iNS.Store.Query(), 0)
end)
