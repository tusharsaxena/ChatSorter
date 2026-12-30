-- tests/test_defaults.lua — what ships (defaults/Rules_*.lua): each rule against lines it has to match and lines it must not, both
-- clients in one run. Every line and name here is made up.
local T = _G.CS_TEST
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

-- An addon of its own with what one client ships.
local function shippedFor(client)
    local iNS = T.newAddon()
    iNS.Compat.ClientKey = function() return client end
    iNS.addon:OnInitialize()
    return iNS
end

-- The rules and the tags a line gets, each as " a b ".
local function judged(iNS, line)
    local rules, tags = {}, {}
    for _, hit in ipairs(iNS.Rules.Match(iNS.Clean.Text(line))) do
        rules[#rules + 1] = hit.rule.id
        for _, tag in ipairs(hit.rule.tags) do tags[tag] = true end
    end
    return " " .. table.concat(rules, " ") .. " ", tags
end

-- Every shipped rule has a row: { lines it matches, lines it does not }.
local function checkRules(iNS, rows)
    for _, rule in ipairs(iNS.Rules.All("rules")) do
        local row = rows[rule.id]
        assertTrue(row ~= nil and #row[1] > 0 and #row[2] > 0, rule.id .. " has no line to match, or none to leave alone")
        for i, lines in ipairs(row) do
            for _, line in ipairs(lines) do
                local got = judged(iNS, line)
                assertEqual(got:find(" " .. rule.id .. " ", 1, true) ~= nil, i == 1, rule.id .. ": " .. line .. " ->" .. got)
            end
        end
    end
    for id in pairs(rows) do assertTrue(iNS.Rules.Get("rules", id) ~= nil, id .. " is no rule") end
end

-- What people say on both clients, which no rule may touch: with a word some rule looks for, and no ad.
local TALK = {
    "does anyone know where the enchanting trainer is", "is crusader a good enchant for a rogue", "why is everyone selling that for 5g",
    "they were buying gold and got caught", "looking for the tailoring trainer", "how much do people pay for a boost these days",
    "he never gave my mats back", "I would not trust a blacksmith who says that", "lol nice enchant", "the vendor stopped selling it",
    "my guild is asleep", "where can I get a carry bag", "I need 3 more fish", "good morning everyone", "is it worth buying",
    "hunters are the worst", "what is the engineering trainer called", "thanks for the enchant", "I am an alchemist too",
    "bring your mats to the guild bank", "I got crusader on my blade and it looks cool", "looking for a good addon for healers", "carry on then",
    "looking for my old guild", "everyone is selling the same thing", "quit buying gold", "tailoring needs so much cloth", "raid times are bad for me",
    "cheap gold farm spot by the river", "free inv to party", "nobody is buying at these prices", "enchants cost too much now",
}

-- The rules both clients share, by id.
local SHARED = {
    enchanting = {
        { "Enchanter LFW, all the good ones", "LF enchanter, my mats", "Enchanting, your mats, tips welcome", "any enchanter in the city?",
          "Enchanting Crusader, Fiery and all neck enchants", "LF enchangter for a cloak, my mats", "wts ench +5 agi to cloak", "LF boots ench",
          "Enchanting LFW, all neck patterns, pst what you need" },
        { "WTS Formula: Enchant Sample - Sampling", "wts enchanting mats, all kinds", "wts Enchanted Sample Leather", "I am learning enchanting" },
    },
    enchants = {
        { "LF 3 sampling to gloves", "wtb +4 sampling to cloak", "WTS crusader, my mats 20g", "lf fiery weapon, tipping 2g", "looking for chest stats, 5g" },
        { "WTS Fiery Sample Axe", "crusader proc is great", "LF bs, sample spurs to boots", "WTS Formula: Crusader" },
    },
    crafting = {
        { "Tailor LFW, bags of every size", "LF blacksmith to make a Sample Blade", "wts alchemy transmute 5g", "LF lw, my mats", "wtb xmute",
          "Blacksmithing, your mats, pst", "lf bs" },
        { "WTS Tailoring Pattern: Sample Robe", "leatherworking is slow", "LFG Sample Deep", "any alchemist trainer here, looking for one" },
    },
    crafting_mats = {
        { "LF Sample Spikes on my shield, your mats", "LFW Sample Blade", "Crafting Sample Blade, ur mats and any tip", "can craft Sample Robe" },
        { "LF enchanter, my mats", "he took my mats", "good mats in that zone" },
    },
    crafting_wanted = {
        { "LF Sample Belt crafter", "LF Sample Hide craft", "looking for a crafter with Sample Robe",
          "LF Sample Spurs, paying well" },
        { "crafting is slow today", "is anyone looking for the craft trainer", "WTS Sample Hide" },
    },
    recruiting = {
        { "LF guild, 60 hunter", "Sample Guild LF raiders for two evenings", "looking for new members", "warlock lf raiding guild" },
        { "LF healer for a guild run", "my guild is full", "LFM guild clear, Sample Deep", "LF tank, Sample Deep" },
    },
    recruiting_words = {
        { "<Sample Guild> is recruiting healers", "<Mock Guild> friendly people wanted. Raid times: Wed and Sun 8pm", "Mock Guild recruits" },
        { "the guild bank is full", "what time is the raid", "<Sample Pugs> LFM Sample Deep" },
    },
    boosts = {
        { "WTS boost, any level", "wtb boost to 40", "selling quest carry", "LF boost" },
        { "LF a carry bag or two", "I got a boost once", "the xp boost is over" },
    },
    boost_runs = {
        { "Boost runs, 20g pst", "Sample Deep boosts, 5g per run", "powerleveling, whisper me" },
        { "LFM two boost runs", "are boost runs worth it", "that boost was long" },
    },
    junk = {
        { "cheap gold, fast delivery", "best gold store, stock ready", "buy wow gold here" },
        { "WTS cheap gold bars", "the gold is cheap to make", "I need gold" },
    },
}

local function with(own)
    local rows = {}
    for id, row in pairs(SHARED) do rows[id] = row end
    for id, row in pairs(own) do rows[id] = row end
    return rows
end

test("defaults_forever_table", function()
    local iNS = shippedFor("forever")
    checkRules(iNS, with({
        summons = {
            { "WTS summon to Sampletown", "wtb sum feralas", "LF Sample summon", "RATCHET SUMMON 5G, INV ME", "EPL summon?", "wtb Sampletown summnon", "warlock at the bank doing summons",
              "any summons to tanaris?", "Selling summom, whisper me", "SUMMON TANARIS / GADGETZAN READY", "summon to kargath?" },
            { "all this summoning gets on my nerves", "do not take his summon to tanaris", "LF1M Sample Deep, can summon",
              "can you summon me", "somebody else's winterspring summon was better, lol" },
        },
        portals = {
            { "Portals to every city, 1g, pst", "LF port, uc to org", "wtb portal", "FREE portals at the fountain", "any portals to stormwind" },
            { "where is the portal to stormwind", "that portal was closed", "I dont need any portal, pst me your recipe", "LFM, portal after" },
        },
        food = {
            { "WTB 55 water", "wtb magewater", "Free water and food at the fountain", "LF mage water 1g", "conjured food, tips welcome" },
            { "WTS Essence of Water", "the water is cold today", "wts water breathing elixirs", "food is cheap at the inn" },
        },
        food_mage = {
            { "selling ports, water too, whisper", "mage here, water for tips", "WTS portals / water", "LF mage with cold water" },
            { "WTS Globe of Water", "a mage fell in the water", "wts mage robe" },
        },
        lockboxes = {
            { "Opening all lockboxes, open trade", "LF locksmith", "rogue picks lock boxes for tips", "can someone open a lockbox", "any lockpickers near the bank?" },
            { "I found a lockbox", "where do the lockboxes drop", "LF rogue for Sample Deep" },
        },
        goods = {
            { "WTS Sample Blade 20g", "wtb sample ore, any amount", "wtt sample robe", "[Sample Axe] for sale", "WTSSample Blade" },
            { "WTS summon to tanaris 2g", "wtb port, uc side please", "WTS boost, any level", "wts enchant cloak", "wtb mage water, two stacks for my alt",
              "sample ore is up today" },
        },
        goods_spoken = {
            { "Selling old maps, 5g", "buying old books", "anyone selling sample ore?" },
            { "Selling summons to tanaris 2g", "selling portals", "why is he selling that", "they stopped buying it" },
        },
        goods_craft = {
            { "WTS Pattern: Sample Robe", "wtb plans for Sample Blade", "WTS Formula: Enchant Sample", "wts enchanting mats" },
            { "LF Pattern: Sample Robe crafter, my mats", "nice recipe", "WTS Sample Blade" },
        },
        groups = {
            { "LFM BRD, need a tank", "Holy priest LFG strat", "LF tank for ubrs", "LF2M SM lib", "lf mage dire maul" },
            { "wts strat boost", "brd is long", "LF enchanter in sw", "I love ulda" },
        },
        group_calls = {
            { "LFM, whisper me", "lf1m plate wearer", "LFG anything", "LF3M then go" },
            { "LFM for our guild, recruiting healers", "WTS runs, lfm", "LF tailor" },
        },
        group_raids = {
            { "LF heals for hyjal tonight", "naxx tonight, need 2 healers", "LF priest for naxx", "anyone keen for a wsg premade",
              "Barrow Deeps Sunday 8pm, 1SR MS > OS, sign up", "lf warlock barrow deeps", "looking for one mage for ony, pst" },
            { "wtb a summon near hyjal", "LF hyjal port", "WTS Head of Onyxia", "ony was fun", "how long is hyjal", "LF onyxia buff" },
        },
        group_roles = {
            { "LF tank, we are full after that", "LF 2 healers", "looking for one more dps", "lf heals" },
            { "Sample Guild is recruiting, LF tank and healers", "LF healing enchant", "our tank left", "the healer is asleep" },
        },
    }))
    for _, lines in ipairs({ TALK, { "a rogue summoned me by the portal", "so much summoning today", "that layer has no onyxia buff",
        "I walked to winterspring", "I took the portal to stormwind and got lost", "the port in booty bay is pretty",
        "I just use a summon to get to tanaris", "looking for tips on how to tank brd", "need a new weapon for hyjal", "any tips for hyjal", "any av today",
        "found a lockbox, can you pick it", "food and water on my table", "sum of it all, fast", "lfg channel is dead today", "my mats are in the mail", "how do I get to tanaris", "premades are everywhere", "a sack of gold for one bag, no way", "whose loom is this" } }) do
        for _, line in ipairs(lines) do assertEqual((judged(iNS, line)), "  ", line) end
    end
    -- one kind is one tag: what is sold as a service is not under Goods as well
    for line, want in pairs({ ["WTS summon to tanaris 2g"] = "summons", ["wtb enchant cloak"] = "enchanting", ["wts Sample Blade 2g"] = "goods",
        ["WTS alchemy transmute"] = "crafting", ["wtb boost"] = "boosts", ["WTS Pattern: Sample Robe"] = "goods", ["wtb port darn"] = "portals",
        ["LF healer for a guild run, ony"] = "groups", ["LF1M heals can summon, hyjal"] = "groups" }) do
        local _, tags = judged(iNS, line)
        assertEqual(next(tags), want, line)
        assertEqual(next(tags, want), nil, line)
    end
end)

test("defaults_retail_table", function()
    local iNS = shippedFor("retail")
    checkRules(iNS, with({
        orders = { { "LF crafting order for a Sample Blade", "work order, sample robe" }, { "in good order", "crafting is slow" } },
        mythic = { { "LF 2 dps for a +10 key", "tank LFG keystone", "wts mythic plus" }, { "I lost my key", "LFM sample raid" } },
        raids = { { "LFM normal raid, two healers", "wts heroic raid" }, { "the raid is long", "LFM +10 key" } },
        goods = { { "WTS Sample Blade 20g", "buying sample ore" }, { "sample ore is up today", "LF tank" } },
        groups = { { "LFM heroic dungeon", "Tank LFG, any dungeon" }, { "wts dungeon runs, lfm", "that dungeon is long" } },
    }))
end)

test("defaults_no_cross_client_content", function()
    -- red under: a list, a tag or a rule of one client named by what both share, or by the other client
    for client, foreign in pairs({ forever = "retail", retail = "forever" }) do
        local iNS = shippedFor(client)
        for _, rule in ipairs(iNS.Rules.All("rules")) do assertEqual(iNS.Rules.Problem(rule.id), nil, client .. ": " .. rule.id) end
        for _, kind in ipairs({ "tags", "lists", "rules" }) do
            local mine = {}
            for _, set in ipairs({ iNS.SHIPPED.shared, iNS.SHIPPED[client] }) do for _, item in ipairs(set[kind]) do mine[item.id] = true end end
            for _, item in ipairs(iNS.SHIPPED[foreign][kind]) do
                if not mine[item.id] then assertEqual(iNS.Rules.Get(kind, item.id), nil, client .. ": " .. kind .. " " .. item.id) end
            end
        end
    end
    -- the words only one client has are not in what both share
    local shared = T.NS.SHIPPED.shared
    local function hold(word)
        for _, list in ipairs(shared.lists) do for _, w in ipairs(list.words) do assertTrue(w ~= word, list.id .. ": " .. word) end end
        for _, rule in ipairs(shared.rules) do
            assertTrue(not (" " .. T.NS.Clean.Text(rule.when).text .. " "):find(" " .. word .. " ", 1, true), rule.id .. ": " .. word)
        end
    end
    for _, word in ipairs({ "summon", "portal", "water", "lockbox", "tanaris", "brd", "hyjal", "barrow", "wsg", "key", "keystone", "delve" }) do hold(word) end
end)
