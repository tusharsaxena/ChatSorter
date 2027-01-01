-- tests/test_judge.lua — modules/Judge.lua: one message in, a verdict out. Every line and name here is made up.
local T = _G.CS_TEST
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

local TAGS = { shown = "show", once = "once", hidden = "hide", blocked = "block" }

-- An addon with one tag for each chat setting and a rule for each tag that looks for the tag's id, under a seam the
-- case can change. `say` judges a line.
local function fresh(opts)
    local iNS = T.newAddon(opts)
    local S = iNS.SHIPPED
    S.shared, S.forever, S.retail = { tags = {}, lists = {}, rules = {} }, {}, {}
    for i, id in ipairs({ "shown", "once", "hidden", "blocked" }) do
        S.shared.tags[i] = { id = id, name = id, order = i, chat = TAGS[id] }
        S.shared.rules[i] = { id = id, name = id, when = id, tags = { id } }
    end
    if opts and opts.languages then S.shared.tags[5] = { id = "languages", name = "Other languages", order = 5, chat = "block" } end
    iNS.addon:OnInitialize()
    local seam = { at = 1000000, who = {}, off = {} }
    seam.watched = function(msg) return not seam.off[msg.channel] end
    seam.known = function(msg) return seam.who[msg.sender] end
    seam.now = function() return seam.at end
    iNS.Judge.SetSeam(seam)
    local line = 0
    local function say(raw, sender, more)
        line = line + 1
        local msg = { lineID = line, channel = "trade", sender = sender or "Mocka", raw = raw, kind = "chat" }
        for k, v in pairs(more or {}) do msg[k] = v end
        return iNS.Judge.Message(msg)
    end
    return iNS, say, seam
end

test("judge_block_always_wins", function()
    local _, say = fresh()
    local v = say("shown once hidden blocked")
    assertEqual(v.show, "block")
    assertEqual(v.hidden, true)
    assertEqual(table.concat(v.tags, ","), "shown,once,hidden,blocked")
    assertEqual(v.filed, true)
end)

test("judge_most_visible_wins", function()
    local iNS, say = fresh()
    for _, r in ipairs({
        { "hidden", "hide", true }, { "hidden once", "once", false }, { "once hidden shown", "show", false }, { "shown", "show", false },
    }) do
        local v = say(r[1], "Mock" .. r[1]:gsub(" ", ""))
        assertEqual(v.show, r[2], r[1])
        assertEqual(v.hidden, r[3], r[1])
    end
    -- the setting is the profile's own, and only a difference is saved
    assertEqual(iNS.Judge.SetTagChat("hidden", "show"), true)
    assertEqual(say("hidden").hidden, false)
    assertEqual(iNS.db.profile.tags.hidden.chat, "show")
    iNS.Judge.SetTagChat("hidden", "hide")
    assertEqual(iNS.db.profile.tags.hidden, nil)
    assertEqual(iNS.Judge.SetTagChat("hidden", "loud"), false)
    assertEqual(iNS.Judge.SetTagChat("nosuch", "hide"), false)
    iNS.Judge.SetTagChat("hidden", "block")
    iNS.db:ResetProfile()
    assertEqual(iNS.Judge.TagChat("hidden"), "hide")
end)

test("judge_no_tags_not_filed", function()
    local iNS, say, seam = fresh()
    local v, cleaned = say("good Morning all")
    assertEqual(#v.tags, 0)
    assertEqual(v.show, "show")
    assertEqual(v.hidden, false)
    assertEqual(v.filed, false)
    assertEqual(cleaned.text, "good morning all", "the clean text comes along, for the learning")
    -- a chat that is not watched is not read at all
    seam.off.guild = true
    v, cleaned = say("hidden", nil, { channel = "guild" })
    assertEqual(v.hidden, false)
    assertEqual(cleaned, nil)
    assertEqual(#iNS.Store.Query(), 0)
end)

test("judge_passes_before_it_is_wired", function()
    -- red under: hiding what a friend says because nobody can tell yet who is one
    local iNS, say = fresh()
    iNS.Judge.SetSeam(nil)
    assertEqual(say("blocked").hidden, false)
    assertEqual(#iNS.Store.Query(), 0)
end)

test("judge_secret_untouched", function()
    local iNS = fresh({ mock = T.kit.installSecretValue })
    for _, field in ipairs({ "lineID", "channel", "sender", "guid", "raw" }) do
        local msg = { lineID = 1, channel = "trade", sender = "Mocka", guid = "Player-1", raw = "hidden", kind = "chat" }
        msg[field] = T.secret(msg[field])
        local v, cleaned = iNS.Judge.Message(msg)
        assertEqual(v.hidden, false, field)
        assertEqual(cleaned, nil, field)
    end
    assertEqual(#iNS.Store.Query(), 0)
end)

test("judge_friends_guild_group_self_never_hidden", function()
    local iNS, say, seam = fresh()
    for _, kind in ipairs({ "friend", "guild", "group", "self" }) do
        seam.who["Mock" .. kind] = kind
        for _, tag in ipairs({ "hidden", "blocked" }) do
            local v = say(tag, "Mock" .. kind)
            assertEqual(v.hidden, false, kind .. " " .. tag)
            assertEqual(v.filed, true, kind .. " " .. tag)
            assertEqual(v.known, kind)
        end
        -- what is shown once is shown every time
        say("once", "Mock" .. kind)
        assertEqual(say("once", "Mock" .. kind).hidden, false, kind .. " once")
    end
    assertEqual(say("hidden").hidden, true)
    assertEqual(#iNS.Store.Query({ tag = "hidden" }), 5)
end)

test("judge_muted_not_filed_counted", function()
    local iNS, say, seam = fresh()
    iNS.Store.Mute("Mocka")
    local v, cleaned = say("good morning")
    assertEqual(v.muted, true)
    assertEqual(v.hidden, true)
    assertEqual(v.filed, false)
    assertEqual(cleaned, nil)
    say("hidden")
    iNS.Judge.Message({ lineID = 2, channel = "trade", sender = "Mocka", raw = "hidden", kind = "chat" })
    assertEqual(iNS.Store.Mutes()[1].stopped, 2, "the same line again is not counted twice")
    assertEqual(#iNS.Store.Query(), 0)
    iNS.Store.Unmute("Mocka")
    assertEqual(say("good morning").hidden, false)
    -- a mute is the player's own choice, so it holds for a friend; never for what they say themselves
    iNS.Store.Mute("Mocka")
    seam.who.Mocka = "friend"
    assertEqual(say("good morning").muted, true)
    seam.who.Mocka = "self"
    assertEqual(say("good morning").hidden, false)
end)

test("judge_show_once_after_30_min", function()
    local iNS, say, seam = fresh()
    local function at(minutes)
        seam.at = 1000000 + minutes * 60
        return say("once sample dungeon group").hidden
    end
    assertEqual(at(0), false)
    assertEqual(at(10), true)
    -- quiet since the last one, not since the first
    assertEqual(at(35), true)
    assertEqual(at(65), false)
    assertEqual(at(66), true)
    assertEqual(iNS.Store.Query()[1].count, 5)
    -- another ad of the same player is another row
    assertEqual(say("once other raid tonight").hidden, false)
end)

test("judge_show_once_needs_to_have_been_shown", function()
    -- red under: an ad hidden from its first line on never appearing, because it is not new
    local iNS, say, seam = fresh()
    local function at(minutes, raw, sender)
        seam.at = 1000000 + minutes * 60
        return say(raw or "hidden sample gems", sender).hidden
    end
    assertEqual(at(0), true)
    iNS.Judge.SetTagChat("hidden", "once")
    assertEqual(at(10), false, "chat has not shown it yet")
    assertEqual(at(20), true)
    -- hidden again, then said after a long silence: that showing is over
    iNS.Judge.SetTagChat("hidden", "hide")
    assertEqual(at(60), true)
    iNS.Judge.SetTagChat("hidden", "once")
    assertEqual(at(70), false)
    assertEqual(at(80), true)
    -- a showing under another setting counts
    assertEqual(at(80, "shown sample herbs", "Mockb"), false)
    iNS.Judge.SetTagChat("shown", "once")
    assertEqual(at(90, "shown sample herbs", "Mockb"), true)
    -- the same for one row the player moves to another tag
    assertEqual(at(90, "blocked sample ore", "Mockc"), true)
    iNS.Store.SetTags(iNS.Store.Query({ tag = "blocked" })[1].id, { "once" })
    assertEqual(at(95, "blocked sample ore", "Mockc"), false)
    assertEqual(at(96, "blocked sample ore", "Mockc"), true)
end)

test("judge_remembered_by_line", function()
    local iNS, say, seam = fresh()
    local v = say("once", nil, { lineID = 77 })
    seam.at = seam.at + 5
    local again, cleaned = say("once", nil, { lineID = 77 })
    -- red under: the second chat window hiding what the first one shows
    assertTrue(again == v)
    assertEqual(again.hidden, false)
    assertEqual(cleaned, nil, "nothing new to learn from")
    assertEqual(iNS.Store.Query()[1].count, 1)
    -- hundreds of lines later it is let go
    for i = 78, 77 + iNS.Judge.REMEMBERED do say("good morning", nil, { lineID = i }) end
    assertTrue(say("once", nil, { lineID = 77 }) ~= v)
    -- a line without an id (0, as the client gives one an addon made up) is judged each time
    say("shown", nil, { lineID = 0 })
    say("shown", nil, { lineID = 0 })
    assertEqual(iNS.Store.Query({ tag = "shown" })[1].count, 2)
end)

test("judge_uses_the_players_tags_for_a_row", function()
    local iNS, say = fresh()
    local v = say("hidden sample thing")
    iNS.Store.SetTags(v.row, { "shown" })
    v = say("hidden sample thing")
    assertEqual(v.tags[1], "shown")
    assertEqual(v.hidden, false)
end)

test("judge_no_match_no_garbage", function()
    local iNS = fresh({ languages = true })
    local msg = { lineID = 0, channel = "trade", sender = "Mocka", raw = "good morning all of you", kind = "chat" }
    local cleaned = iNS.Clean.Text("")
    local function grown(fn)
        -- the lines it remembers fill their table once
        for i = 1, 600 do
            msg.lineID = i
            fn()
        end
        collectgarbage("collect")
        collectgarbage("stop")
        local before = collectgarbage("count")
        for i = 1, 500 do
            msg.lineID = i
            fn()
        end
        local kb = collectgarbage("count") - before
        collectgarbage("restart")
        return kb
    end
    -- red under: a table for each message. The cleaning's own strings are the only cost
    local own = grown(function() iNS.Judge.Message(msg) end) - grown(function() iNS.Clean.Text(msg.raw, cleaned) end)
    assertTrue(own < 1, ("500 messages left %.1f KB behind"):format(own))
end)

-- ── the language filter ─────────────────────────────────────────────────────────────────────

local RUSSIAN, CHINESE = "продам ткань дешево", "出售布料便宜"

-- How often the script of a message was looked for while `fn` ran.
local function reads(iNS, fn)
    local n, real = 0, iNS.Script.Of
    iNS.Script.Of = function(...)
        n = n + 1
        return real(...)
    end
    fn()
    iNS.Script.Of = real
    return n
end

test("judge: a message in another script gets the tag and is blocked", function()
    local iNS, say = fresh({ languages = true })
    local v, cleaned = say(RUSSIAN)
    assertEqual(table.concat(v.tags, ","), iNS.Judge.LANGUAGE_TAG)
    assertEqual(v.show, "block")
    assertEqual(v.hidden, true)
    assertEqual(v.filed, true)
    assertTrue(cleaned ~= nil)
    assertEqual(iNS.Store.Get(v.row).script, "cyrillic")
    assertEqual(iNS.Store.Get(say(CHINESE, "Mockb").row).script, "chinese")
    -- English stays in chat and has no tag, with a link of a Chinese client in it too
    assertEqual(say("good morning all").filed, false)
    assertEqual(say("WTS |cffa335ee|Hitem:2589::::::::::::|h[亚麻布卷]|h|r cheap, whisper me").filed, false)
    assertEqual(#iNS.Store.Query({ tag = "languages" }) .. " " .. #iNS.Store.Query({ tag = iNS.Store.UNFILTERED }), "2 2")
    -- red under: an ad in English that its link takes out of chat
    local v2 = say("shown |cffa335ee|Hitem:2589::::::::::::|h[亚麻布卷]|h|r pst", "Mockd")
    assertEqual(table.concat(v2.tags, ","), "shown")
    assertEqual(v2.hidden, false)
    -- a change works on the next message
    iNS.db.profile.languages.cyrillic = false
    assertEqual(say("куплю руду и камни", "Mockc").filed, false)
    iNS.db.profile.languages.cyrillic, iNS.db.profile.languages.share = true, 1
    assertEqual(say("куплю руду cheap", "Mockc").filed, false)
    iNS.db.profile.languages.share = 0.5
    assertEqual(say("куплю руду cheap", "Mockc").filed, true)
end)

test("judge: with a rule's tag as well it has both, and block wins", function()
    local iNS, say = fresh({ languages = true })
    local v = say("shown " .. RUSSIAN)
    assertEqual(table.concat(v.tags, ","), "shown,languages")
    assertEqual(v.show, "block")
    assertEqual(v.hidden, true)
    assertEqual(#iNS.Store.Query({ tag = "shown" }), 0, "listed only under the tag that blocks")
    assertEqual(#iNS.Store.Query({ tag = "languages" }), 1)
    -- on hide the more visible tag wins, as with any two
    iNS.Judge.SetTagChat("languages", "hide")
    v = say("shown " .. RUSSIAN)
    assertEqual(v.show, "show")
    assertEqual(v.hidden, false)
end)

test("judge: a friend's, a guild member's and the player's own stay in chat", function()
    -- red under: a friend who writes Russian vanishing from chat
    local iNS, say, seam = fresh({ languages = true })
    for _, kind in ipairs({ "friend", "guild", "group", "self", "unsure" }) do
        seam.who["Mock" .. kind] = kind
        local v = say(RUSSIAN, "Mock" .. kind, { channel = "general" })
        assertEqual(v.hidden, false, kind)
        assertEqual(v.filed, true, kind)
    end
    assertEqual(#iNS.Store.Query({ tag = "languages" }), 5)
    -- chat that is not watched is not looked at
    seam.off.guild = true
    assertEqual(reads(iNS, function() assertEqual(say(RUSSIAN, nil, { channel = "guild" }).filed, false) end), 0)
end)

test("judge: a muted player is muted first", function()
    local iNS, say = fresh({ languages = true })
    iNS.Store.Mute("Mocka")
    local v
    assertEqual(reads(iNS, function() v = say(RUSSIAN) end), 0)
    assertEqual(v.muted, true)
    assertEqual(v.filed, false)
    assertEqual(iNS.Store.Count(), 0)
end)

test("judge: with the tag removed or every script off nothing is read", function()
    local iNS, say = fresh({ languages = true })
    local conf = iNS.db.profile.languages
    assertEqual(reads(iNS, function() say(RUSSIAN) end), 1)
    for _, key in ipairs(iNS.Script.KEYS) do conf[key] = false end
    assertEqual(reads(iNS, function() assertEqual(say(RUSSIAN).filed, false) end), 0, "every script off")
    conf.korean = true
    assertEqual(reads(iNS, function() say(RUSSIAN) end), 1, "one is on")
    conf.cyrillic = true
    iNS.Rules.Remove("tags", "languages")
    assertEqual(reads(iNS, function() assertEqual(say(RUSSIAN).filed, false) end), 0, "the tag removed")
    iNS.Rules.Reset("tags", "languages")
    assertEqual(say(RUSSIAN).filed, true, "and put back")
end)

test("judge: a hidden value is never read", function()
    local iNS = fresh({ languages = true, mock = T.kit.installSecretValue })
    for _, field in ipairs({ "lineID", "channel", "sender", "guid", "raw" }) do
        local msg = { lineID = 1, channel = "trade", sender = "Mocka", guid = "Player-1", raw = RUSSIAN, kind = "chat" }
        msg[field] = T.secret(msg[field])
        assertEqual(reads(iNS, function() assertEqual(iNS.Judge.Message(msg).hidden, false, field) end), 0, field)
    end
    assertEqual(iNS.Store.Count(), 0)
end)

test("judge: what another addon prints is not looked at", function()
    local iNS = fresh({ languages = true })
    iNS.Rules.Save("tags", { name = "Sample" })
    assertEqual(reads(iNS, function() iNS.Judge.AddonLine({ kind = "addon", addon = "SampleAddon", raw = RUSSIAN }) end), 0)
end)

-- ── what other addons print ─────────────────────────────────────────────────────────────────

-- The addon with a rule for all that addons print, one for errors and one that blocks. `say` judges a line of MockTalker.
local function freshAddons(opts)
    local iNS = T.newAddon(opts)
    local S = iNS.SHIPPED
    S.shared, S.forever, S.retail = {
        tags = { { id = "addons", name = "Addons", order = 1, chat = "hide" }, { id = "errors", name = "Errors", order = 2, chat = "show" },
                 { id = "noise", name = "Noise", order = 3, chat = "block" } },
        lists = {},
        rules = { { id = "all", name = "All", source = "addon", tags = { "addons" } },
                  { id = "errors", name = "Errors", source = "addon", when = "error / failed", tags = { "errors" } },
                  { id = "noise", name = "Noise", source = "addon", when = "noise", tags = { "noise" } },
                  { id = "said", name = "Said", when = "error / report", tags = { "noise" } } },
    }, {}, {}
    iNS.addon:OnInitialize()
    iNS.Judge.SetSeam({ watched = function() return true end, known = function() end, now = function() return 1000000 end })
    return iNS, function(raw, keep) return iNS.Judge.AddonLine({ kind = "addon", addon = "MockTalker", raw = raw }, keep) end
end

test("judge: an error stays in chat and has both tags", function()
    local iNS, say = freshAddons()
    local v = say("sample error")
    assertEqual(table.concat(v.tags, ","), "addons,errors")
    assertEqual(v.show .. " " .. tostring(v.hidden) .. " " .. tostring(v.filed), "show false true")
    assertEqual(iNS.Store.Get(v.row).shown, true)
    v = say("sample report")
    assertEqual(table.concat(v.tags, ","), "addons")
    assertEqual(v.show .. " " .. tostring(v.hidden), "hide true")
    assertEqual(say("sample report again", true).hidden, false, "one that is to be kept")
end)

test("judge: a line no rule matches is left alone and not filed", function()
    local iNS, say = freshAddons()
    iNS.Rules.Remove("rules", "all")
    local v = say("sample report")
    assertEqual(tostring(v.hidden) .. " " .. tostring(v.filed), "false false")
    assertEqual(iNS.Store.Count(), 0)
    -- the other rules go on, also without the Addons tag
    iNS.Rules.Reset("rules", "all")
    iNS.Rules.Remove("tags", "addons")
    assertEqual(say("sample report").filed, false)
    assertEqual(table.concat(say("sample error").tags, ","), "errors")
    iNS.Rules.Reset("tags", "addons")
    assertEqual(say("sample report").hidden, true)
end)

test("judge: a tag on block wins over an addon set to show, and show wins over hide", function()
    local iNS, say = freshAddons()
    iNS.AddonLines.SetChat("MockTalker", "show")
    local v = say("sample report")
    assertEqual(v.show .. " " .. tostring(v.hidden) .. " " .. table.concat(v.tags, ","), "show false addons")
    v = say("sample noise")
    assertEqual(v.show .. " " .. tostring(v.hidden), "block true")
    iNS.Judge.SetTagChat("addons", "once")
    assertEqual(say("sample report").hidden, false, "shown every time, not once")
    assertEqual(say("sample noise", true).hidden, false, "unless it cannot be taken out")
    assertEqual(iNS.Judge.AddonLine({ kind = "addon", addon = "MockOther", raw = "sample two" }).show, "once", "only that addon's lines")
end)

test("judge: a hidden value of an addon's line is never read", function()
    local iNS = freshAddons({ mock = T.kit.installSecretValue })
    local asked, real = 0, iNS.Rules.MatchAddon
    iNS.Rules.MatchAddon = function(...) asked = asked + 1 return real(...) end
    for _, field in ipairs({ "addon", "raw" }) do
        local msg = { kind = "addon", addon = "MockTalker", raw = "sample noise" }
        msg[field] = T.secret(msg[field])
        assertEqual(iNS.Judge.AddonLine(msg).hidden, false, field)
    end
    assertEqual(asked, 0)
    assertEqual(iNS.Store.Count(), 0)
end)

test("judge: a player's message is asked of no addon rule", function()
    local iNS = freshAddons()
    local function said(raw) return iNS.Judge.Message({ lineID = 0, channel = "trade", sender = "Mocka", raw = raw, kind = "chat" }) end
    assertEqual(said("good morning, much noise").filed, false)
    assertEqual(table.concat(said("sample report").tags, ","), "noise")
end)
