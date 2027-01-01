local _, NS = ...
-- modules/Demo.lua — NS.Demo: the made-up ads test mode shows, and the words the simulator (modules/SimScenario.lua) says
-- them with. They go on the board of core/World.lua's demo, never on the player's own.
--
-- WHAT IS HERE IS DATA, as a line in chat is: it is not translated, since the shipped rules look for English words. The tags
-- are written beside each ad, so that the board looks the same whatever the player did to their rules; tests/test_demo.lua
-- holds them against the shipped ones. The people are the library's (core/SimSetup.lua), and without it the ads have no
-- name. The one item is a real one that both clients have.
local Demo = {}
NS.Demo = Demo

local MINUTE, HOUR = 60, 3600
local CLOTH = "|cffffffff|Hitem:2589::::::::::::|h[Linen Cloth]|h|r"
local ADDON = "SampleAddon"

-- { text, its tags, seconds ago, where, how often }
local SHARED = {
    { "WTS " .. CLOTH .. " x20, 2g a stack, more in the bank", { "goods" }, 20, "trade", 3 },
    { "WTB copper bars, paying 5g for 40", { "goods" }, MINUTE, "trade" },
    { "LF enchanter, my mats, tips for a quick one", { "enchanting" }, 2 * MINUTE, "trade", 2 },
    { "Warrior looking for a guild that raids on weekends", { "recruiting" }, 11 * MINUTE, "general" },
    { "Anyone selling a big moon pearl?", { "goods" }, 6 * MINUTE, "trade" },
    { "Anyone selling or buying old maps?", { "goods" }, 14 * MINUTE, "trade" },
    { "{star} Enchanter by the bank, your mats, tips welcome {star}", { "enchanting" }, 3 * MINUTE, "trade", 12 },
    { "Tailor LFW, bags of every size", { "crafting" }, 9 * MINUTE, "trade" },
    { "<Sample Guild> is recruiting healers and raiders. Two evenings a week, no drama, a bank full of flasks, and everybody gets a place sooner or later. Ask any of our members about it.",
        { "recruiting" }, 12 * MINUTE, "general", 5 },
    { "WTS boost runs, any level, 50g each", { "boosts" }, 16 * MINUTE, "lfg", 2 },
    { "LFW enchanting and tailoring, your mats", { "enchanting", "crafting" }, 13 * MINUTE, "trade", 2 },
    { "cheap gold, fast delivery, sample gold site", { "junk" }, 18 * MINUTE, "trade", 40 },
    { "Selling bags with 16 slots, 3g", { "goods" }, 25 * MINUTE, "#samplemarket" },
    { "WTS herbs and ore, all of it must go", { "goods" }, 2 * HOUR, "trade", 7 },
    { "Buying old books, any amount", { "goods" }, 26 * HOUR, "trade" },
    -- "Selling cloth, cheap": the language filter gives the tag
    { "Продам ткань, дешево", { "languages" }, 15 * MINUTE, "general", 3 },
    -- plain talk, which no rule takes
    { "has the fountain always been this loud", {}, 2 * MINUTE, "general" },
    { "good evening everyone, how was your day", {}, 8 * MINUTE, "say" },
}
local OWN = {
    forever = {
        { "LFM BRD, need a tank and a healer", { "groups" }, 40, "lfg", 4 },
        { "LF mage dire maul, last spot", { "groups" }, MINUTE, "lfg", 2 },
        { "Barrow Deeps Sunday 8pm, 1SR MS > OS, sign up", { "groups" }, 8 * MINUTE, "lfg", 3 },
        { "Holy priest LFG strat or scholo", { "groups" }, 3 * MINUTE, "lfg", 2 },
        { "WTB summon to the snow, paying 3g", { "summons" }, 4 * MINUTE, "general" },
        { "RATCHET SUMMON 5G, INV ME", { "summons" }, 2 * MINUTE, "general", 6 },
        { "Any summons to Winterspring?", { "summons" }, 10 * MINUTE, "general" },
        { "Portals to every city, 1g", { "portals" }, 5 * MINUTE, "trade", 9 },
        { "Free water and food from the mage at the bank", { "food" }, 7 * MINUTE, "say" },
        { "Rogue at the bank opens lockboxes, tips welcome", { "lockboxes" }, 90 * MINUTE, "trade" },
    },
    retail = {
        { "LFM heroic dungeon, need a healer", { "groups" }, 40, "lfg", 4 },
        { "Tank LFG, any dungeon", { "groups" }, 3 * MINUTE, "lfg", 2 },
        { "LF 2 dps for a +10 key, 2.8k io", { "mythic" }, 2 * MINUTE, "lfg", 2 },
        { "LFM normal raid, two more healers", { "raids" }, 5 * MINUTE, "lfg", 3 },
        { "Taking crafting orders, all plate and weapons", { "orders" }, 7 * MINUTE, "services", 6 },
    },
}
-- { text, its tags, seconds ago, how often }, the error last: the warning is about it
local PRINTED = {
    { "SampleAddon: 12 samples sorted", { "addons" }, 4 * MINUTE, 3 },
    { "SampleAddon 2.1 loaded, type /sample for options", { "addons", "addon_startup" }, 30 * MINUTE },
    { "SampleAddon: could not read the list of samples", { "addons", "addon_errors" }, 6 * MINUTE },
}

--- What the simulator says, by its steps (modules/SimScenario.lua). `unknown` are lines no rule knows, all about one thing.
Demo.SAID = {
    ads = { "WTS " .. CLOTH .. " x20, 2g a stack", "WTB copper bars, paying 5g for 40", "Tailor LFW, bags of every size" },
    group = NS.SAMPLE_CLIENT == "forever" and "LFM BRD, need a tank and a healer" or "LFM heroic dungeon, need a healer",
    friend = "WTS a stack of herbs, 1g",
    junk = "cheap gold, fast delivery, sample gold site",
    wanted = "Enchanter by the bank, your mats, tips welcome",
    muted = "Selling bags with 16 slots, 3g",
    addon = { { ADDON, "SampleAddon: 12 samples sorted" }, { ADDON, "SampleAddon: could not read the list of samples" } },
    unknown = {
        "LF moonmoss 3g a stack by the fountain", "looking for fresh moonmoss 3g each", "LF moonmoss 4g, picked today",
        "still looking for moonmoss 3g a stack", "LF some moonmoss 2g for one", "LF moonmoss 3g at the gate until dawn",
    },
}

--- The people, `n` of them: the library's five and then its crowd, each { name, fullName, ... }; none without the library.
function Demo.People(n)
    local people = NS.SampleCharacters()
    for _, p in ipairs(#people > 0 and n > #people and NS.SampleCrowd(n - #people) or {}) do people[#people + 1] = p end
    return people
end

-- The tags of `ids` that are there: the player may have removed one.
local function present(ids)
    local out = {}
    for _, id in ipairs(ids) do if NS.Rules.Get("tags", id) then out[#out + 1] = id end end
    return out
end

-- File an ad as often as it was said, a minute apart, the last time `ago` seconds from `now`. Answers its row.
local function file(msg, tags, ago, times, now)
    local cleaned, script, row = NS.Clean.Text(msg.raw), NS.Judge.ScriptOf(msg.raw), nil
    tags = present(tags)
    for i = times - 1, 0, -1 do row = NS.Store.File(msg, cleaned, tags, now - ago - i * MINUTE, script) end
    return row
end

-- Somebody muted for good and somebody for this session, each with an ad that is not listed.
local function muteTwo(people, now)
    for i, stopped in ipairs({ 4, 1 }) do
        local who = people[#people - i + 1]
        if who then
            file({ kind = "chat", channel = "trade", sender = who.fullName, class = who.classFile, raw = Demo.SAID.muted }, { "goods" }, HOUR, 1, now)
            NS.Store.Mute(who.fullName, i == 2)
            for _ = 1, stopped do NS.Store.CountMuted(who.fullName) end
        end
    end
end

--- What learning makes of `unknown`.
Demo.SUGGESTED = { any = { { "moonmoss" } }, none = {}, side = "want" }

local function suggestion(now)
    local said = Demo.SAID.unknown
    return { id = "s1", name = "moonmoss", cond = Demo.SUGGESTED, caught = 6, players = 4, alsoCatches = 0,
             examples = { said[1], said[2], said[3] }, last = now }
end

-- The Rules tab: a rule of the player's own that is off, one with a change that is not saved, and one open with a message it catches.
local function showRules()
    NS.Rules.Save("rules", { name = "Old maps", enabled = false, cond = { any = { { "old maps" } }, none = {} }, tags = present({ "goods" }) })
    local d = NS.Draft.Open("rules", "enchanting")
    if d and d.view == "builder" then NS.Draft.AddWord(d, "none", "sample") end
    NS.RulesTab.Preset(NS.Rules.Get("rules", "goods") and "goods", Demo.SAID.ads[1])
end

--- Fill test mode's board, its Muted tab, its suggestions, its Rules tab and its notifications. `db` is the demo's (core/World.lua).
function Demo.Fill(db)
    local now, rows = NS.Compat.ServerTime(), {}
    local ads = {}
    for _, list in ipairs({ OWN[NS.SAMPLE_CLIENT], SHARED }) do for _, ad in ipairs(list) do ads[#ads + 1] = ad end end
    local people = Demo.People(#ads + 2)
    for i, ad in ipairs(ads) do
        local msg = { kind = "chat", channel = ad[4], sender = people[i] and people[i].fullName, class = people[i] and people[i].classFile, raw = ad[1] }
        rows[ad[2][1] or "none"] = file(msg, ad[2], ad[3], ad[5] or 1, now)
    end
    muteTwo(people, now)
    local line
    for _, said in ipairs(PRINTED) do line = file({ kind = "addon", addon = ADDON, raw = said[1] }, said[2], said[3], said[4] or 1, now) end
    db.global.learned.open[1], db.global.learned.lastId = suggestion(now), 1
    showRules()

    NS.Notify.Raise("warning", { row = line.id })
    NS.Notify.Raise("wanted", { row = rows.enchanting.id, tag = "enchanting" })
    NS.Notify.Raise("addon", { key = ADDON, addon = ADDON, n = 3 })
    NS.Notify.Raise("suggestion", { key = "s1", suggestion = "s1" })
end
