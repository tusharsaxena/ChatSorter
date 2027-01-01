-- tests/test_store.lua — modules/Store.lua: the rows of the board and the mute list. Every line and name here is made up.
local T = _G.CS_TEST
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

local NOW, HOUR, DAY = 1000000, 3600, 86400

-- An addon of its own, on `db` as saved by an earlier session, and a way to file a line there.
local function fresh(db, opts)
    local iNS = T.newAddon(opts)
    if db then _G.ChatSorterDB = db end
    iNS.addon:OnInitialize()
    local function file(sender, raw, now, more)
        local msg = { sender = sender, raw = raw, channel = "trade", kind = "chat" }
        for k, v in pairs(more or {}) do msg[k] = v end
        return iNS.Store.File(msg, iNS.Clean.Text(raw), msg.tags or { "goods" }, now or NOW)
    end
    return iNS, file
end

-- What a query answers, as the messages joined.
local function shown(iNS, filter)
    local out = {}
    for i, row in ipairs(iNS.Store.Query(filter)) do out[i] = row.raw end
    return table.concat(out, "; ")
end

test("store_merges_80_percent", function()
    local iNS, file = fresh()
    local row, isNew, quiet = file("Mocka", "wts summon tanaris fast now", NOW, { guid = "Player-1" })
    assertEqual(isNew, true)
    assertEqual(quiet, nil)
    -- four words of five
    local again, second, since = file("Mocka", "WTS summon Tanaris fast 2g!", NOW + 60, { channel = "general" })
    assertTrue(again == row, "the same row")
    assertEqual(second, false)
    assertEqual(since, 60)
    assertEqual(row.count, 2)
    assertEqual(row.first, NOW)
    assertEqual(row.last, NOW + 60)
    assertTrue(row.channels.trade and row.channels.general, "both channels")
    -- the row says what was said last
    assertEqual(row.raw, "WTS summon Tanaris fast 2g!")
    assertEqual(row.price, "2g")
    assertEqual(row.guid, "Player-1")
    -- the order and number of the words do not count
    assertTrue(file("Mocka", "summon tanaris wts wts 2g fast", NOW + 61) == row)
    -- the realm written out is the same player
    assertTrue(file("Mocka-" .. iNS.db.keys.realm, "wts summon tanaris fast 2g", NOW + 62) == row)
    assertEqual(#iNS.Store.Query(), 1)
end)

test("store: a long ad worded anew is a repeat, a short one with another word is not", function()
    local iNS, file = fresh()
    local long = "wts saved run one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen"
    local row = file("Mocka", long)                  -- 18 words; 13 of 18 are left below
    assertTrue(file("Mocka", (long:gsub("eleven.*$", "aa bb cc dd ee"))) == row)
    assertTrue(select(2, file("Mocka", (long:gsub("eight.*$", "ff gg hh ii jj kk ll mm")))), "half of it is another ad")
    -- the other side, or other tags, is another ad
    assertTrue(select(2, file("Mockc", long)))
    assertTrue(select(2, file("Mockc", (long:gsub("^wts", "wtb"):gsub("twelve.*$", "aa bb cc dd")))))
    assertTrue(select(2, file("Mockd", long)))
    assertTrue(select(2, file("Mockd", (long:gsub("eleven.*$", "aa bb cc dd ee")), NOW, { tags = { "boosts" } })))
    -- the same share of a shorter ad
    assertTrue(select(2, file("Mockb", "wts a b c d e f g h i")))
    assertTrue(select(2, file("Mockb", "wts a b c d e f x y z")))
    assertEqual(#iNS.Store.Query(), 8)
end)

test("store_new_offer_new_row", function()
    local iNS, file = fresh()
    local row = file("Mocka", "wts summon tanaris 2g")
    -- three words of four
    assertTrue(select(2, file("Mocka", "wts summon winterspring 2g")))
    -- the shorter line's words all being there is not enough
    assertTrue(select(2, file("Mocka", "wts summon tanaris 2g and gems and herbs and more")))
    -- the same words from someone else, or on another realm
    assertTrue(select(2, file("Mockb", "wts summon tanaris 2g")))
    assertTrue(select(2, file("Mocka-Otherrealm", "wts summon tanaris 2g")))
    assertEqual(#iNS.Store.Query(), 5)
    assertEqual(row.count, 1)
    -- of two that would do, the closer one
    local far = file("Mockc", "a b c d e f g h i j")
    local near = file("Mockc", "a b c d e f g x y z")
    assertTrue(near ~= far)
    assertTrue(file("Mockc", "a b c d e f g h y z") == near)
end)

test("store_compares_the_latest_of_a_sender", function()
    -- red under: an addon with a thousand different lines compared with all of them on every line
    local iNS, file = fresh()
    local back = iNS.Store.LOOK_BACK
    local oldest = file("Mocka", "wts gem zero")
    for i = 1, back - 1 do file("Mocka", ("line%d word%d"):format(i, i)) end
    assertTrue(file("Mocka", "wts gem zero") == oldest, "the last one compared")
    -- being seen again made it the latest
    for i = back, back * 2 - 2 do file("Mocka", ("line%d word%d"):format(i, i)) end
    assertTrue(file("Mocka", "wts gem zero") == oldest)
    for i = back * 2, back * 3 do file("Mocka", ("line%d word%d"):format(i, i)) end
    assertTrue(file("Mocka", "wts gem zero") ~= oldest)
end)

test("store: an addon's line repeats only what is written the same, however far back", function()
    local iNS, file = fresh()
    local addon = { kind = "addon", addon = "SampleAddon" }
    local row = file("", "gem 1 of 9 done now ok", NOW, addon)
    assertTrue(file("", "gem 2 of 9 done now ok", NOW, addon) ~= row)
    for i = 1, iNS.Store.LOOK_BACK + 10 do file("", "line" .. i, NOW, addon) end
    assertTrue(file("", "gem 1 of 9 done now ok", NOW, addon) == row)
    assertEqual(row.count, 2)
end)

test("store: an addon that never says the same twice pushes out its own oldest lines, not the players' ads", function()
    local iNS, file = fresh()
    local ad = file("Mocka", "wts gem")
    local most = iNS.Store.MAX_ADDON_ROWS
    local ids = {}
    for i = 1, most + 2 do ids[i] = file("", "count " .. i, NOW + i, { kind = "addon", addon = "SampleAddon" }).id end
    assertEqual(iNS.Store.Addons().SampleAddon, most)
    assertEqual(iNS.Store.Get(ids[2]), nil)
    assertTrue(iNS.Store.Get(ids[3]) ~= nil)
    file("", "count 1", NOW, { kind = "addon", addon = "MockOther" })
    assertEqual(iNS.Store.Addons().SampleAddon, most, "each addon has room of its own")
    assertTrue(iNS.Store.Get(ad.id) ~= nil)
end)

test("store_lines_without_a_word", function()
    -- red under: a share of nothing (0/0), which would add a row for every repeat
    local iNS, file = fresh()
    local row = file("", "-----", NOW, { kind = "addon", addon = "SampleAddon" })
    assertTrue(file("", "-----", NOW, { kind = "addon", addon = "SampleAddon" }) == row)
    assertTrue(file("", "=====", NOW, { kind = "addon", addon = "SampleAddon" }) ~= row)
    -- an addon and a player of one name are two
    file("SampleAddon", "hello there")
    assertTrue(select(2, file("", "hello there", NOW, { kind = "addon", addon = "SampleAddon" })))
    assertEqual(#iNS.Store.Query(), 4)
end)

test("store_prunes_one_hour", function()
    local iNS, file = fresh()
    file("Mocka", "wts old gem")
    file("Mockb", "wts new gem", NOW + 600)
    file("Mockc", "wts seen again gem")
    file("Mockc", "wts seen again gem", NOW + 600)
    assertEqual(iNS.Store.Prune(NOW + HOUR), 0)
    assertEqual(iNS.Store.Prune(NOW + HOUR + 1), 1)
    assertEqual(shown(iNS), "wts seen again gem; wts new gem")
    -- a pruned ad that comes back is new
    assertTrue(select(2, file("Mocka", "wts old gem", NOW + HOUR + 2)))
    -- the player's own time
    iNS.db.global.keep = DAY
    assertEqual(iNS.Store.Prune(NOW + DAY + 600), 0)
    assertEqual(iNS.Store.Prune(NOW + DAY + 601), 2)
    assertEqual(shown(iNS), "wts old gem")
end)

test("store_this_session_only", function()
    local iNS, file = fresh()
    file("Mocka", "wts gem")
    iNS.db.global.keep = 0
    file("Mockb", "wts herb", NOW + 1)
    assertEqual(iNS.Store.Prune(NOW + 30 * DAY), 0)
    assertEqual(shown(iNS), "wts herb; wts gem")
    -- red under: rows left in the file for the next session
    assertEqual(next(iNS.db.factionrealm.rows), nil)
    -- and back again
    iNS.db.global.keep = DAY
    assertEqual(shown(iNS), "wts herb; wts gem")
    assertTrue(next(iNS.db.factionrealm.rows) ~= nil)
end)

test("store_cap_2000_oldest_first", function()
    local iNS, file = fresh()
    assertEqual(iNS.Store.MAX_ROWS, 2000)
    local first = file("Mock0", "wts gem 0").id
    local second = file("Mock1", "wts gem 1", NOW + 1).id
    for i = 2, 1999 do file("Mock" .. i, "wts gem " .. i, NOW + i) end
    -- the first was seen again, so the second is the oldest now
    file("Mock0", "wts gem 0", NOW + 2000)
    assertEqual(#iNS.Store.Query(), 2000)
    file("Mocknew", "wts gem new", NOW + 2001)
    assertEqual(#iNS.Store.Query(), 2000)
    assertEqual(iNS.Store.Get(second), nil)
    assertTrue(iNS.Store.Get(first) ~= nil)
    -- it is out of the matching too
    assertTrue(select(2, file("Mock1", "wts gem 1", NOW + 2002)))
end)

test("store_per_realm_and_faction", function()
    local iNS, file = fresh()
    local id = file("Mocka", "wts gem").id
    local saved = iNS.db.sv
    local function on(realm, faction)
        return fresh(saved, { mock = function(m)
            m.__context.realm, m.__faction = realm or m.__context.realm, faction
        end })
    end
    assertEqual(shown((on("Otherrealm"))), "")
    assertEqual(shown((on(nil, "Horde"))), "")
    -- the next session of the same side finds them and goes on where it was
    local again, fileAgain = on()
    assertEqual(shown(again), "wts gem")
    assertEqual(fileAgain("Mocka", "wts gem").count, 2)
    assertTrue(fileAgain("Mockb", "wts gem").id > id, "an id is not used twice")
    -- a profile reset leaves them
    again.db:ResetProfile()
    again.HideSkinPicker()      -- asked for again, over the made-up board of test mode
    assertEqual(#again.Store.Query(), 2)
end)

test("store_change_tags_stays_with_the_row", function()
    local iNS, file = fresh()
    local row = file("Mocka", "wts gem")
    local mine = { "crafting" }
    assertEqual(iNS.Store.SetTags(row.id, mine), true)
    mine[1] = "junk"
    assertEqual(row.tags[1], "crafting")
    file("Mocka", "wts gem", NOW + 1, { tags = { "goods" } })
    assertEqual(row.tags[1], "crafting", "a repeat keeps the player's tags")
    assertEqual(iNS.Store.SetTags(999, { "junk" }), false)
    -- without that, the tags are the ones the rules give now
    local other = file("Mockb", "wts gem")
    file("Mockb", "wts gem", NOW + 1, { tags = { "enchanting" } })
    assertEqual(other.tags[1], "enchanting")
end)

test("store_query_filters", function()
    local iNS, file = fresh()
    file("Mocka", "wts Épée |cff0070dd|Hitem:1|h[Sample Sword]|h|r 2g", NOW)
    file("Mockb", "enchanter here", NOW + 10, { tags = { "enchanting", "goods" }, channel = "general" })
    file("Mockc", "cheap gold", NOW + 20, { tags = { "junk", "goods" } })
    -- newest first; a blocked ad only when its own tag is asked for
    assertEqual(#iNS.Store.Query(), 2)
    assertEqual(shown(iNS, { tag = "goods" }):sub(1, 14), "enchanter here")
    assertEqual(#iNS.Store.Query({ tag = "goods" }), 2)
    assertEqual(shown(iNS, { tag = "junk" }), "cheap gold")
    assertEqual(shown(iNS, { channel = "general" }), "enchanter here")
    assertEqual(shown(iNS, { since = NOW + 5 }), "enchanter here")
    -- the player's name and the words, not the codes behind a link
    assertEqual(shown(iNS, { search = "MOCKB" }), "enchanter here")
    assertEqual(#iNS.Store.Query({ search = "sample swo" }), 1)
    assertEqual(#iNS.Store.Query({ search = "ÉPÉE" }), 1)
    assertEqual(#iNS.Store.Query({ search = "0070dd" }), 0)
    assertEqual(#iNS.Store.Query({ search = " " }), 2)
    -- red under: a search for the realm finding everybody
    assertEqual(#iNS.Store.Query({ search = iNS.db.keys.realm }), 0)
    assertEqual(shown(iNS, { side = "offer" }):sub(1, 3), "wts")
    assertEqual(#iNS.Store.Query({ side = "want" }), 0)
end)

test("store: an addon is found by its name, whatever signs are in it", function()
    -- red under: a cleaned search held against a name that is not
    local iNS, file = fresh()
    for _, name in ipairs({ "Mock_Talker", "Mock-Talker", "Mock.Talker", "Mock's Bags", "MockTalker_Core", "!MockTalker", "LFGuildMock" }) do
        local row = file("", "sample line of " .. #name, NOW, { kind = "addon", addon = name, tags = { "addons" } })
        for _, search in ipairs({ name, name:upper(), name:sub(1, 5) }) do
            local found = false
            for _, hit in ipairs(iNS.Store.Query({ search = search })) do found = found or hit == row end
            assertTrue(found, name .. " by " .. search)
        end
    end
    assertEqual(#iNS.Store.Query({ search = "MockOther" }), 0)
end)

test("store: a query counts what each tag would show beside what it answers", function()
    local iNS, file = fresh()
    file("Mocka", "wts sword", NOW)
    file("Mockb", "wtb sword", NOW + 10, { tags = { "enchanting", "goods" } })
    file("Mockc", "wts gem", NOW + 20)
    file("Mockd", "sword of gold", NOW + 30, { tags = { "junk", "goods" } })
    file("Mocke", "wts sword too", NOW + 40)
    iNS.Store.Mute("Mocke")
    local rows, counts, all = iNS.Store.Query({ tag = "enchanting", search = "sword" })
    -- red under: counts of what is listed alone, or with the muted and the blocked
    assertEqual(table.concat({ #rows, all, counts.goods, counts.enchanting, counts.junk }, " "), "1 2 2 1 1")
    counts = iNS.Store.TagCounts()
    assertEqual(counts.goods .. " " .. counts.junk, "3 1", "and alone, of the whole board")
end)

test("store_mutes", function()
    local iNS, file = fresh()
    local S = iNS.Store
    file("Mocka", "wts gem")
    assertEqual(S.IsMuted("Mocka"), false)
    assertTrue(S.Mute(" mocka "))
    assertTrue(S.Mute("Épée-Other Realm", true))
    assertEqual(S.Mute(" "), false)
    assertTrue(S.IsMuted("Mocka-" .. iNS.db.keys.realm) and S.IsMuted("épée-OtherRealm"))
    assertEqual(S.IsMuted("Épée"), false, "the same name on another realm")
    assertEqual(S.IsMuted(""), false)
    S.CountMuted("Mocka")
    S.CountMuted("Mocka")
    local list = S.Mutes()
    assertEqual(#list, 2)
    assertEqual(list[1].name, "mocka")
    assertEqual(list[1].stopped, 2)
    assertEqual(list[1].session, false)
    assertEqual(list[2].name, "Épée-Other Realm")
    assertEqual(list[2].session, true)
    -- the ads they had on the board are out of the way, not gone
    assertEqual(shown(iNS), "")
    -- the later choice holds, and the count goes along
    S.Mute("Mocka", true)
    assertEqual(next(iNS.db.global.mutes), nil)
    assertEqual(S.Mutes()[1].stopped, 2)
    S.Mute("Mocka")
    -- "always" is there next session, "this session" is not
    local again = fresh(iNS.db.sv)
    assertEqual(#again.Store.Mutes(), 1)
    assertTrue(again.Store.IsMuted("Mocka"))
    assertEqual(S.Unmute("Mocka"), true)
    assertEqual(S.Unmute("Mocka"), false)
    assertEqual(shown(iNS), "wts gem")
end)

-- Tags are one set for the account, the rows are not.
test("store_drops_a_tag_on_every_realm", function()
    local iNS, file = fresh(nil, { mock = function(m) m.__faction = "Horde" end })
    local row, both = file("Mocka", "wts gem"), file("Mockb", "enchanter here")
    iNS.Store.SetTags(row.id, { "p1" })
    iNS.Store.SetTags(both.id, { "p1", "goods" })
    local there = fresh(iNS.db.sv)
    assertEqual(there.Store.Count(), 0, "another faction has a board of its own")
    there.Store.DropTag("p1")
    local again, say = fresh(there.db.sv, { mock = function(m) m.__faction = "Horde" end })
    assertEqual(#again.Store.Get(row.id).tags, 0)
    assertEqual(table.concat(again.Store.Get(both.id).tags, " "), "goods")
    assertEqual(table.concat(say("Mocka", "wts gem").tags, " "), "goods", "it takes the rules' tags again")
end)

test("store: every change of what the board shows is announced, with the row it is about", function()
    local iNS, file = fresh()
    local heard = {}
    iNS.NewBusTarget():RegisterMessage(iNS.MSG.ROWS_CHANGED, function(_, id) heard[#heard + 1] = id or "many" end)
    local row = file("Mocka", "wts gem")
    file("Mocka", "wts gem")
    iNS.Store.SetTags(row.id, { "boosts" })
    iNS.Store.SetShown(row.id, true)      -- a note for show once, which the board does not draw
    iNS.Store.Mute("Mocka")
    iNS.Store.Unmute("Mocka")
    iNS.Store.Prune(NOW)                  -- nothing to take out
    iNS.Store.Prune(NOW + 2 * DAY)
    assertEqual(table.concat(heard, " "), table.concat({ row.id, row.id, row.id, "many", "many", "many" }, " "))
end)

test("store: a group call that asks for somebody else is a new row", function()
    local _, file = fresh()
    local row = file("Mocka", "LF1M tank for sample keep run then go")
    -- red under: likeness alone, with which the second call would be a repeat that show once hides
    assertTrue(select(2, file("Mocka", "LF1M healer for sample keep run then go")))
    assertTrue(file("Mocka", "LF1M tank for sample keep run then go now") == row, "the same call again")
    -- one word written another way asks for the same
    local tanks = file("Mockc", "LFM sample keep need tank then go right now fast")
    assertTrue(file("Mockc", "LFM sample keep need tanks then go right now fast") == tanks)
    -- no call: a seller who names another class still says the same
    local sale = file("Mockb", "wts one two three four five six mage robes")
    assertTrue(file("Mockb", "wts one two three four five six priest robes") == sale)
end)

test("store: an ad that is too old to be kept is no repeat, though nothing has taken it out yet", function()
    local iNS, file = fresh()
    local old = file("Mocka", "wts gem", NOW)
    assertTrue(select(2, file("Mocka", "wts gem", NOW + iNS.db.global.keep + 1)), "it is a new row")
    assertEqual(old.count, 1)
end)

test("store: a row that goes for a new one is told of as well", function()
    local iNS, file = fresh()
    iNS.Store.MAX_ROWS = 2
    local first = file("Mocka", "wts gem", NOW)
    file("Mockb", "wts ore", NOW + 1)
    local heard = {}
    iNS.NewBusTarget():RegisterMessage(iNS.MSG.ROWS_CHANGED, function(_, id, isNew) heard[#heard + 1] = tostring(id) .. " " .. tostring(isNew) end)
    local last = file("Mockc", "wts cloth", NOW + 2)
    assertEqual(table.concat(heard, ", "), ("%d nil, %d true"):format(first.id, last.id))
end)

test("store: at most 500 rows of the tag alone, and no ad goes for them", function()
    local iNS, file = fresh()
    local Store, plain = iNS.Store, { tags = { "languages" } }
    local most, id = Store.MAX_LANGUAGE_ROWS, nil
    assertEqual(most, 500)
    local ad = file("Mocka", "wts gem", NOW - 100)
    local both = file("Mockb", "wts sample ore", NOW - 100, { tags = { "goods", "languages" } })
    local ids = {}
    for i = 1, most + 2 do ids[i] = file("Mock" .. i, "sample talk " .. i, NOW + i, plain).id end
    assertEqual(#Store.Query({ tag = "languages" }), most + 1, "the one with a tag of a rule as well does not count")
    assertEqual(Store.Get(ids[2]), nil)
    assertTrue(Store.Get(ids[3]) ~= nil)
    assertTrue(Store.Get(ad.id) ~= nil and Store.Get(both.id) ~= nil)
    -- a repeat takes no other's place
    file("Mock3", "sample talk 3", NOW + most + 3, plain)
    assertEqual(Store.Count(), most + 2)
    -- red under: an ad that loses the rule's tag when it is said again, and is one too many
    file("Mockb", "wts sample ore", NOW + most + 4, plain)
    assertEqual(Store.Count(), most + 1)
    assertTrue(Store.Get(both.id) ~= nil and Store.Get(ids[4]) == nil, "the oldest of the others went for it")
    -- a full board of ads keeps every one, and the ads never push out the talk either
    local real = Store.MAX_ROWS
    Store.MAX_ROWS = 20
    for i = 1, 19 do id = file("Mockad" .. i, "wts sample gem " .. i, NOW + 1000 + i).id end
    file("Mocknew", "more sample talk", NOW + 2000, plain)
    assertTrue(Store.Get(ad.id) ~= nil, "no ad goes for it")
    assertEqual(Store.Count(), most + 20)
    file("Mockad20", "wts sample gem 20", NOW + 2001)
    assertEqual(Store.Get(ad.id), nil, "the oldest ad goes for an ad")
    assertEqual(Store.Count(), most + 20)
    assertTrue(Store.Get(id) ~= nil)
    Store.MAX_ROWS = real
end)

test("store: with the tag Other languages removed, no ad goes for the rows it had", function()
    local iNS, file = fresh()
    local Store = iNS.Store
    Store.MAX_ROWS, Store.MAX_LANGUAGE_ROWS = 4, 3
    local function talk(S, i, now)
        local raw = "sample talk " .. i
        return S.File({ sender = "Mock" .. i, raw = raw, channel = "trade", kind = "chat" }, iNS.Clean.Text(raw), { "languages" }, now, "cyrillic")
    end
    local ads = {}
    for i = 1, 4 do ads[i] = file("Mockad" .. i, "wts sample gem " .. i, NOW + i).id end
    for i = 1, 3 do talk(Store, i, NOW + 10 + i) end
    Store.DropTag("languages")
    assertEqual(Store.Count(), 7)
    file("Mocknew", "wts sample ore", NOW + 20)
    -- red under: as many ads gone as there were rows of the tag
    assertEqual(Store.Count(), 7)
    assertEqual(Store.Get(ads[1]), nil)
    assertTrue(Store.Get(ads[2]) ~= nil)
    -- the same next session, and with the tag back they share the room with what comes
    local again = fresh(iNS.db.sv)
    again.Store.MAX_ROWS, again.Store.MAX_LANGUAGE_ROWS = 4, 3
    talk(again.Store, 4, NOW + 30)
    assertEqual(again.Store.Count(), 7)
    assertEqual(#again.Store.Query({ tag = "goods" }), 4)
end)

test("store: when more than one row goes for a new one, each is told of", function()
    local iNS, file = fresh()
    local ids = {}
    for i = 1, 3 do ids[i] = file("Mock" .. i, "wts sample gem " .. i, NOW + i).id end
    iNS.Store.MAX_ROWS = 2
    local told = {}
    local ear = iNS.NewBusTarget()
    ear:RegisterMessage(iNS.MSG.ROWS_CHANGED, function(_, id, isNew) told[#told + 1] = tostring(id) .. " " .. tostring(isNew) end)
    local last = file("Mocknew", "wts sample ore", NOW + 10).id
    assertEqual(table.concat(told, ", "), ("%d nil, %d nil, %d true"):format(ids[1], ids[2], last))
end)

test("store: a row that goes for one in another script is told of", function()
    local iNS, file = fresh()
    iNS.Store.MAX_LANGUAGE_ROWS = 1
    local first = file("Mocka", "sample talk", NOW, { tags = { "languages" } }).id
    local told = {}
    local ear = iNS.NewBusTarget()
    ear:RegisterMessage(iNS.MSG.ROWS_CHANGED, function(_, id, isNew) told[#told + 1] = tostring(id) .. " " .. tostring(isNew) end)
    local second = file("Mockb", "more of it", NOW + 1, { tags = { "languages" } }).id
    assertEqual(table.concat(told, ", "), first .. " nil, " .. second .. " true")
end)

test("store: how many ads there are of each script", function()
    local iNS = fresh()
    local function file(sender, raw, script)
        return iNS.Store.File({ sender = sender, raw = raw, channel = "trade", kind = "chat" }, iNS.Clean.Text(raw), { "languages" }, NOW, script)
    end
    file("Mocka", "sample talk", "cyrillic")
    file("Mockb", "sample talk", "cyrillic")
    local row = file("Mockc", "sample talk", "korean")
    file("Mockd", "sample talk")
    local counts = iNS.Store.ScriptCounts()
    assertEqual(counts.cyrillic, 2)
    assertEqual(counts.korean, 1)
    assertEqual(counts.chinese, nil)
    -- a repeat says what was said last, and a muted player's is not on the board
    assertEqual(file("Mockc", "sample talk").script, nil)
    assertEqual(row.script, nil)
    iNS.Store.Mute("Mocka")
    counts = iNS.Store.ScriptCounts()
    assertEqual(counts.cyrillic, 1)
    assertEqual(counts.korean, nil)
end)

test("store: a message without a tag is under Unfiltered alone, and takes no tag from an ad it is like", function()
    local iNS, file = fresh()
    local Store = iNS.Store
    local function plain(raw, now) return file("Mocka", raw, now, { tags = {} }) end
    local ad = file("Mocka", "wts fine sample sword today", NOW)
    local talk = plain("wts fine sample sword today", NOW + 1)
    assertTrue(talk ~= ad, "a row of its own")
    assertEqual(table.concat(ad.tags, " "), "goods")
    assertEqual(#Store.Query() .. " " .. #Store.Query({ tag = Store.UNFILTERED }), "1 1")
    local _, counts, all = Store.Query()
    assertEqual(counts[Store.UNFILTERED] .. " " .. all, "1 1")
    assertTrue(plain("wts fine sample sword today", NOW + 2) == talk, "said again it is the same row")
    -- a tag given by hand holds for what is said again, also where no rule takes it
    Store.SetTags(talk.id, { "junk" })
    assertEqual(#Store.Query({ tag = Store.UNFILTERED }), 0)
    assertTrue(plain("wts fine sample sword today", NOW + 3) == talk)
    assertEqual(table.concat(talk.tags, " "), "junk")
end)

test("store: a message that gets its tag when it is said again moves from Unfiltered to the tag", function()
    local iNS, file = fresh()
    local row = file("Mocka", "sample words here", NOW, { tags = {} })
    assertTrue(file("Mocka", "sample words here", NOW + 5) == row)
    assertEqual(#iNS.Store.Query({ tag = iNS.Store.UNFILTERED }) .. " " .. #iNS.Store.Query({ tag = "goods" }), "0 1")
end)

test("store: of the messages without a tag one that was said again is not the oldest any more", function()
    local iNS, file = fresh()
    local Store = iNS.Store
    Store.MAX_LOOSE_ROWS = 3
    local function talk(i, at) return file("Talker" .. ("z"):rep(i), "good morning", NOW + at, { tags = {} }).id end
    local ids = {}
    for i = 1, 4 do ids[i] = talk(i, i) end
    assertEqual(Store.Get(ids[1]), nil)
    talk(2, 10)
    ids[5] = talk(5, 11)
    assertTrue(Store.Get(ids[2]) ~= nil and Store.Get(ids[3]) == nil)
    ids[6] = talk(6, 12)
    ids[7] = talk(7, 13)
    assertTrue(Store.Get(ids[4]) == nil and Store.Get(ids[2]) == nil and Store.Get(ids[5]) ~= nil and Store.Count() == 3)
end)

test("store: an ad that lost its tag takes its place by age among the messages without one", function()
    local iNS, file = fresh()
    local Store = iNS.Store
    Store.MAX_LOOSE_ROWS = 2
    local ad = file("Mocka", "wts sword", NOW)
    local function talk(i) return file("Talker" .. ("z"):rep(i), "good morning", NOW + i, { tags = {} }).id end
    local ids = {}
    for i = 1, 3 do ids[i] = talk(i) end
    Store.SetTags(ad.id, {})
    talk(4)
    assertTrue(Store.Get(ad.id) == nil and Store.Get(ids[2]) == nil and Store.Get(ids[3]) ~= nil, "the two oldest went")
end)

test("store: a player's talk does not come between an ad and its repeat", function()
    local iNS, file = fresh()
    local ad = file("Mocka", "wts fine sample sword today", NOW)
    for i = 1, iNS.Store.LOOK_BACK + 5 do file("Mocka", ("x"):rep(i) .. " " .. ("y"):rep(i), NOW + i, { tags = {} }) end
    assertTrue(file("Mocka", "wts fine sample sword today", NOW + 99) == ad)
end)

test("store: messages without a tag have room of their own, and the oldest of them goes", function()
    local iNS, file = fresh()
    local Store = iNS.Store
    assertEqual(Store.MAX_LOOSE_ROWS, 1000)
    Store.MAX_LOOSE_ROWS, Store.MAX_ROWS = 3, 2
    local first = file("Mocka", "wts sword", NOW)
    file("Mockb", "wts shield", NOW + 1)
    local ids = {}
    for i = 1, 5 do ids[i] = file("Talker" .. ("z"):rep(i), "good morning", NOW + 10 + i, { tags = {} }).id end
    assertEqual(#Store.Query() .. " " .. #Store.Query({ tag = Store.UNFILTERED }), "2 3", "no ad goes for them")
    assertTrue(Store.Get(first.id) ~= nil and Store.Get(ids[2]) == nil and Store.Get(ids[3]) ~= nil)
    file("Mockc", "wts helmet", NOW + 20)
    assertEqual(#Store.Query() .. " " .. #Store.Query({ tag = Store.UNFILTERED }), "2 3", "and none of them for an ad")
    assertEqual(Store.Get(first.id), nil)
end)
