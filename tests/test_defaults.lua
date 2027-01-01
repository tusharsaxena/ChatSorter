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

-- The rules and the tags a line gets, each as " a b ": what a player says, or with `printed` what an addon prints.
local function judged(iNS, line, printed)
    local ask = printed and iNS.Rules.MatchAddon or iNS.Rules.Match
    local rules, tags = {}, {}
    for _, hit in ipairs(ask(iNS.Clean.Text(line))) do
        rules[#rules + 1] = hit.rule.id
        for _, tag in ipairs(hit.rule.tags) do tags[tag] = true end
    end
    return " " .. table.concat(rules, " ") .. " ", tags
end

-- Every shipped rule has a row: { lines it matches, lines it does not }.
local function checkRules(iNS, rows)
    for _, rule in ipairs(iNS.Rules.All("rules")) do
        local row = rows[rule.id]
        assertTrue(row ~= nil and #row[1] > 0 and (#row[2] > 0 or rule.id == "addon_all"), rule.id .. " has no line to match, or none to leave alone")
        for i, lines in ipairs(row) do
            for _, line in ipairs(lines) do
                local got = judged(iNS, line, rule.source == "addon")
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
    "seeking more dps for heroic raid", "anyone seeking more linen cloth", "looking for my old guild", "everyone is selling the same thing", "quit buying gold", "tailoring needs so much cloth", "raid times are bad for me",
    "cheap gold farm spot by the river", "free inv to party", "nobody is buying at these prices", "enchants cost too much now",
    -- questions about a craft, not an ad for one
    "any tips for leveling tailoring", "need tips for leveling engineering", "fast way to level blacksmithing?", "any tips on leveling enchanting?",
    "looking for tips on leveling engineering", "looking for a cheap way to level tailoring", "tips on boosting an alt?", "free time went into my alchemy",
    -- gold in plain talk, which must never be blocked
    "any cheap gold tips", "that gold shop in the city is a fun name", "people who buy wow gold get banned", "arrows are cheap, gold is not",
    -- a trading phrase in plain talk. red under: one of the five phrases in {trade words}
    "do you want to buy a boost or run it ourselves", "is that portal for sale or free", "i want to buy a house someday",
    "my mage friend is looking to buy food", "why do people keep looking to buy boosts", "we want to buy a guild tab next week",
    "if you want to sell stuff go to the auction house", "brb want to sell my junk", "the new mount for sale in the shop looks cool",
    "nothing good for sale today", "there are some patterns for sale by the inn", "not looking to buy anything right now",
    "you want to buy it from the auction house", "i want to sell my old boat", "people want to buy everything for free here",
    "dont want to buy a boost", "they had a recipe for sale at the inn", "i want to buy a house for 50g someday",
    "do you want to buy that for 50g or not", "i saw it for sale for 50g", "how is that for sale for 50g",
    "i want to buy the mount but i need 40g more", "want to buy it but im 5g short lol", "is that still for sale", "are those for sale",
    "did you want to buy that enchant", "guess i want to buy a cloak too", "my guild wants to sell the bank stuff",
    "one of them was for sale yesterday", "looking to buy a new chair for my desk", "time to go looking to sell this stuff",
    "we are looking to sell the guild", "you looking to sell your alt lol", "who would want to buy a summon here",
    "i want to buy food before the raid", "i want to buy a summon next time", "cant wait, want to buy the new pack",
    "did he want to buy a portal or not", "the house for sale down the road is haunted", "do you want to sell your recipe to the vendor",
    "people looking to sell boosts are everywhere", "why are people selling patterns so cheap", "is he selling that recipe",
    "saw a formula for sale at the vendor", "every time i want to sell runes of portals the price drops",
    "do you want to buy a keystone run or push it ourselves", "always want to buy more bags than i can carry",
    "no idea why anyone would want to buy that enchant", "never want to buy a boost again", "want to buy a coffee, back in 5",
    "some day i want to buy an epic mount for 900g", "my friend said want to buy a boost lol", "just want to sell my trash and log off",
    "people always want to buy cheap and sell high", "i really want to buy a carry bag", "the kids want to buy pizza",
    "got any more of those for sale", "soul for sale, slightly used lol", "i'd want to buy that too", "we don't want to sell our spot",
    "anyone want to buy me a drink", "nobody wants to sell a blacksmith their ore", "all i want to buy is a horse",
    "would you want to sell that recipe", "told him i want to sell the enchant for 20g", "i only want to buy a stack",
    "maybe later, looking to sell my stuff first", "thinking of looking to buy a boost", "is there a portal for sale here",
    "my brother is looking to buy a delve run from some guy", "do they want to sell keys now", "mage here and my cat want to buy fish",
    "is 50g enough, i want to buy that sword", "told her i want to buy the sword for 50g",
    "do you guys want to buy a boost with me", "hey, want to sell me on this class", "been looking to buy a carry for ages", "the auction house has sample ore for sale",
    "we have no portals for sale", "do you want to sell that for 5g", "who has that for sale for 20g", "i want to buy a horse for 80g at level 40",
    "not sure if i want to sell it for 5g or keep it", "the recipe for sale in the harbor is gone", "want to buy or sell, thats all people do",
    -- a pattern or a rune somebody talks about
    "that carry bag recipe is what he is selling", "why sell runes of portals when the vendor is selling them",
    -- a wish that is not one yet, somebody else's, or none
    "you might want to buy an enchant for that blade", "you will want to buy an enchant for that blade", "i'll want to buy an enchant after this",
    "gonna want to buy a boost at this rate", "i wouldn't want to buy a boost", "i wouldnt want to buy a boost for 50g", "no one want to buy your boost",
    "we may want to buy a summon after this", "you might want to buy a boost for 50g", "i couldn't want to buy that enchant less",
    "too many boosts for sale in this chat", "every message here says boosts for sale", "the portals are for sale now", "what gems are for sale",
    "new plots are for sale", "not sure i want to buy a boost for 50g", "no way i want to buy a boost for 50g", "no chance i want to buy an enchant for 20g",
    "so many patterns for sale for 5g", "people are selling patterns for 5g", "nobody want to sell a recipe for 5g",
    "i want to buy mats for 100g and level enchanting", "i want to buy enchanting recipe from ah 20g brb",
    -- gold somebody has, before a wish
    "made 20g farming, now i want to buy a new bag", "spent 50g already and still looking to buy a cloak", "the boss dropped 2g, i want to buy some ore",
    "im at 40g and want to buy my first horse", "when i have 40g i want to buy sample sword", "got 50g from that quest, i want to buy everything",
    "farmed 100g, looking to buy an epic soon", "that raid gave me 12g and i want to buy gems",
    -- words that stand in ads and in names as well, where they are talk
    "i never have 50g when i want to buy something", "i might sell it, want to buy a better one for 50g", "dropped 50g, still want to buy more",
    "i dropped 50g on a new cloak and still want to buy more", "i just looted 50g, want to buy a cape", "paid 50g and still want to buy more", "i lost 50g and want to sell my stuff",
    "so many capes for sale", "wow so many capes for sale for 50g", "there are too many capes for sale for 50g", "i see too many enchants for sale", "seeing so many boosts for sale lately",
    "no one looking to buy ore today", "i hate looking to buy ore", "wish ore was for sale", "nothing but boosts for sale here", "remember looking to buy ore for hours",
    "guess im looking to buy ore then", "the auction house is full of ore for sale", "saw 3 capes for sale for 50g", "i want to buy a cape or a hat for 5g, cannot pick",
    "i want to buy a cape after i save 50g", "i want to buy a cape one day for 50g if i can", "i want to buy level 40 mount 90g", "i want to buy a cape, 5g short of it",
    -- a price beside a thing of real life, and talk about trading
    "i keep buying recipes for 5g", "people keep selling patterns for 5g", "stop buying recipes for 20g on the ah", "do not recommend buying recipes for 5g",
    "finally hit 100g i want to buy a boost", "finally farmed 50g and want to buy a cape", "i got scammed for 50g by a boost for sale guy", "4k tv for sale at the mall",
    "5g phone for sale at the mall",
    -- with an apostrophe or without one. red under: only one of the two forms in the lists
    "i didn't want to buy a boost", "my mate doesn't want to buy a boost", "my mate doesnt want to buy a boost", "people aren't looking to buy boosts", "that enchant wasn't for sale",
    "i won't want to buy a boost", "i wont want to buy a boost", "you'd want to buy an enchant for that", "youd want to buy an enchant for that", "that enchant isn't for sale",
    "i didn't want to buy a boost for 50g", "i didnt want to buy a boost for 50g", "my mate doesn't want to buy a boost for 50g", "that boost isn't for sale for 50g",
    "people aren't looking to buy boosts for 50g", "you'd want to buy an enchant for 20g", "i won't want to buy a boost for 50g", "they're looking to buy a boost for 50g",
}

-- Ads in plain words, with a price or in the form of one: { line, its tag on WoW Forever, on Retail when that is another }.
local SPOKEN_ADS = {
    { "[Sample Axe] for sale, 50 gold", "goods" }, { "Sample Axe for sale, great stats, 50g", "goods" }, { "FOR SALE: [Sample Blade]", "goods" },
    { "Sample Blade for sale 20g, dont be shy", "goods" }, { "want to sell Sample Blade 50g, who needs it", "goods" },
    { "sample ore for sale pst", "goods" }, { "any sample ore for sale?", "goods" }, { "want to sell sample ore 5g each", "goods" },
    { "want to buy sample ore", "goods" }, { "looking to buy sample ore, any amount", "goods" }, { "looking to buy some linen cloth", "goods" },
    { "im looking to buy sample ore, 3g each", "goods" }, { "hi, looking to buy a sample robe, will pay 40g", "goods" },
    { "I want to buy sample ore, 5g each", "goods" }, { "I want to sell Sample Blade 1.5k", "goods" }, { "we want to buy linen cloth, 2 g a stack", "goods" },
    { "mage here, want to buy sample ore, 3g each", "goods" }, { "whisper me if you want to buy sample ore", "goods" },
    { "anyone want to buy sample ore? 5g each", "goods" }, { "still looking to buy sample ore", "goods" },
    { "want to buy a boost to 40, 50g", "boosts" }, { "boost for sale, 20g an hour", "boosts" }, { "pst if you want to buy a boost", "boosts" },
    { "want to buy Formula: Enchant Sample", "goods" }, { "recipes for sale, whisper me", "goods" }, { "want to buy carry bags, 5g each", "goods" },
    { "want to sell alchemy transmute 5g", "crafting" }, { "looking to buy an enchant for my cloak, my mats", "enchanting" },
    { "want to sell summon to tanaris 2g", "summons", "goods" }, { "looking to buy a port to org, 1g", "portals", "goods" },
    { "portals for sale, every city, 1g", "portals", "goods" }, { "want to buy mage water, 2g", "food", "goods" },
    { "water walking potions for sale", "goods" }, { "lockbox opening for sale 1g", "lockboxes", "goods" },
    { "lvl 60 mage looking to buy sample robe", "goods" }, { "got 3 sample blades for sale, 40g each", "goods" }, { "selling sample ore, its cheap", "goods" },
    { "looking to buy sample ore, paying more than the sample guild", "goods" }, { "want to buy: 40 sample ore for 5g", "goods" },
    { "want to sell mythic plus runs, any key", "goods", "boosts" }, { "looking to buy heroic raid run", "goods", "boosts" },
    { "want to sell saved heroic, 100k gold", "goods", "boosts" }, { "KSM for sale, 50k", "goods", "boosts" },
    -- a price in silver
    { "i want to buy sample sword 50s", "goods" }, { "i want to buy sample sword 50 silver", "goods" }, { "i want to buy sample sword 2g50s", "goods" },
    { "i want to buy a summon, 50 silver", "summons", "goods" }, { "i want to sell a boost 2g 50s", "boosts" },
    -- goods with a word of a craft or of a service
    { "i want to buy enchanting mats 5g each", "goods" }, { "i want to sell runes of portals, 1g each", "goods" }, { "i want to buy a tailor made bag 5g", "crafting" },
    { "i want to buy 15 agi to gloves 20g", "enchanting" }, { "selling pattern sample robe 50g, who needs it", "goods" },
    { "selling plans sample axe 10g, who wants it", "goods" },
    -- a word of talk that is a part of the thing's name, or that an ad has too. red under: the bare word among those to leave out
    { "i want to buy elixir of sample might 5g", "goods" }, { "i want to sell bracers of might 50g", "goods" }, { "Mock Might for sale 20g", "goods" },
    { "i want to sell gauntlets of the lost sample 20g", "goods" }, { "Lost Sample Blade for sale 20g", "goods" }, { "i want to sell sample short sword 5g", "goods" },
    { "looking to sell robe of sample hate", "goods" }, { "i want to sell Mock's Wish 20g", "goods" }, { "i want to sell band of never mock 5g", "goods" },
    { "want to sell ring of sample remembrance, cheaper than the auction house", "goods" },
    { "i want to sell sample blade 20g, freshly looted", "goods" }, { "i want to sell sample blade 20g, just dropped", "goods" },
    { "i want to buy farmed sample ore 5g", "goods" }, { "want to buy sample ore 5g, no one selling at ah", "goods" }, { "sample ore for sale, 5g, too many in my bags", "goods" },
    { "enchants for sale 5g, so many to pick from", "enchanting" }, { "patterns for sale, too many to list 5g each", "goods" }, { "recipes for sale, too many to list", "goods" },
    { "farmed sample ore for sale", "goods" }, { "farmed sample ore for sale 5g", "goods" }, { "looted sample blade for sale 20g", "goods" },
    { "dropped sample blade for sale 20g", "goods" }, { "earned sample tokens for sale 5g", "goods" }, { "saw blade for sale 20g", "goods" },
    { "i want to sell loot from Sample Keep 20g", "goods" }, { "i want to sell sample robe 20g, last stop before the bank", "goods" },
    { "i want to sell sample robe 20g, crafted it myself", "goods" }, { "sample robe for sale, crafted it myself", "goods" }, { "sample blade for sale, have no use for it", "goods" },
    { "i want to sell sample blade 20g or best offer", "goods" }, { "i want to buy sample ore 5g each, pst if you have a stack", "goods" },
    { "i want to sell sample blade 20g, up until 10pm", "goods" }, { "i want to sell a boost, 40 in one day, 50g", "boosts" }, { "i want to sell sample whistle, a rare mount, 90g", "goods" },
}

local function checkSpokenAds(iNS, column)
    for _, ad in ipairs(SPOKEN_ADS) do
        local rules, tags = judged(iNS, ad[1])
        assertTrue(tags[ad[column] or ad[2]], ad[1] .. " ->" .. rules)
    end
end

-- What addons print: an error, and what only sounds like one.
local ERRORS = { "Sample: 3 errors", "failed to read the samples", "Sample failure", "exception in the sample", "could not find it", "couldn't open the list",
    "unable to load samples", "core.lua:12: attempt to index a nil value", "stack traceback: sample", "samples.lua:4: bad thing" }
local FINE = { "scan done, no errors found", "scan done: 0 errors", "finished without errors", "finished without any errors", "12 read, 0 failed", "no failures",
    "12 read, 0 failed, 2 skipped", "scan done (0 errors)", "|cff00ff000|r errors" }
-- What the rule for errors knows besides, which raises no warning.
local AMISS = { "Sample is out of date", "Sample: your version is out of date, please update" }
-- The 0 or the "no" that ends one part of a line says nothing of the error in the next.
local JOINED = { "SampleAddon: 12 updated, skipped 0, failed 3", "SampleAddon: sent 0, errors 4", "[0] Error: sample list is broken", "Step 0: error in module",
    "Phase 0 - failed to load data", "Errors:0 failed:3", "Saved: no, errors: 4", "Saved: no. Failed: 3", "read 0 \226\128\148 failed 3", "10 errors", "piano failed" }

-- The rules both clients share, by id.
local SHARED = {
    addon_all = { { "Sample: 12 samples sorted", "-----", ERRORS[1] }, {} },
    addon_errors = { ERRORS, FINE },
    addon_startup = {
        { "Sample v2.1 loaded", "Sample version 2.1", "Sample: a new version is out", "Sample: update available", "Type /sample for options" },
        { "Sample: 12 samples sorted", "downloading samples", "three options left" },
    },
    enchanting = {
        { "Enchanter LFW, all the good ones", "LF enchanter, my mats", "Enchanting, your mats, tips welcome", "any enchanter in the city?",
          "Enchanting Crusader, Fiery and all neck enchants", "LF enchangter for a cloak, my mats", "selling ench +5 agi to cloak", "LF boots ench",
          "Enchanting LFW, all neck patterns, pst what you need", "free enchants at the bank", "Enchanter at the bank, tips welcome" },
        { "WTS Formula: Enchant Sample - Sampling", "wts enchanting mats, all kinds", "wts Enchanted Sample Leather", "I am learning enchanting" },
    },
    enchanting_wts = {
        { "WTS enchanting, your mats, is anyone interested", "wts ench +5 agi to cloak", "WTS crusader, my mats, who needs it", "wtb an enchant, where is everyone" },
        { "WTS Formula: Enchant Sample - Sampling", "wts enchanting mats, all kinds", "wts Enchanted Sample Leather", "LF enchanter, my mats" },
    },
    enchants = {
        { "LF 3 sampling to gloves", "buying +4 sampling to cloak", "selling crusader, my mats 20g", "lf fiery weapon, tipping 2g", "looking for chest stats, 5g" },
        { "WTS Fiery Sample Axe", "crusader proc is great", "LF bs, sample spurs to boots", "WTS Formula: Crusader" },
    },
    enchants_mats = {
        { "LF fiery, my mats", "selling agi gloves, your mats" },
        { "LF fiery sample blade", "why is he looking for fiery with my mats", "LF Sample Robe, my mats" },
    },
    enchants_mats_wts = {
        { "wts fiery, ur mats", "WTB 7 agi gloves my mats, where are you all" },
        { "WTS Sample Sword w fiery", "wtb sample agi gloves", "I put fiery on it with my mats", "WTS Sample Robe, your mats" },
    },
    crafting = {
        { "LF blacksmith, pst if you know Sample Blade", "Tailor LFW, bags of every size", "LF blacksmith to make a Sample Blade", "selling alchemy transmutes 5g", "LF lw, my mats", "buying xmutes", "selling sample trasnmute 10g",
          "Blacksmithing, your mats, pst", "lf bs", "Tailoring for tips by the bank" },
        { "WTS Tailoring Pattern: Sample Robe", "leatherworking is slow", "LFG Sample Deep", "any alchemist trainer here, looking for one" },
    },
    crafting_wts = {
        { "wts alchemy transmute 5g", "wtb xmute", "WTS tailoring, dont be shy", "wtb a blacksmith, where are they" },
        { "WTS Tailoring Pattern: Sample Robe", "LF tailor", "WTS Sample Blade" },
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
        { "LF guild, 60 hunter", "Sample Guild LF raiders for two evenings", "looking for new members", "warlock lf raiding guild",
          "<Sample Raiders> looking for healers, progression-focused, two evenings" },
        { "LF healer for a guild run", "my guild is full", "LFM guild clear, Sample Deep", "LF tank, Sample Deep", "we are progression focused" },
    },
    recruiting_words = {
        { "Mock Guild, seeking raiders for Sample Deep", "<Sample Guild> is recruiting healers", "<Mock Guild> friendly people wanted. Raid times: Wed and Sun 8pm", "Mock Guild recruits" },
        { "the guild bank is full", "what time is the raid", "<Sample Pugs> LFM Sample Deep" },
    },
    boosts = {
        { "selling a boost, any level", "buying boost to 40", "selling quest carry", "LF boost" },
        { "LF a carry bag or two", "selling carry bags", "I got a boost once", "the xp boost is over" },
    },
    enchanting_wanted = {
        { "LF enchanter with the sample recipe, my mats", "looking for an enchanter, formula: sample cloak" },
        { "why is he looking for an enchanter", "does anyone know where the enchanting trainer is", "LF enchanting recipe" },
    },
    enchanting_priced = {
        { "I want to buy an enchant, 20g", "looking to buy enchant for my cloak 20g, who can do it", "Enchanting for sale, dont be shy, 5g" },
        { "I want to buy an enchant", "told him i want to sell the enchant for 20g", "want to buy enchanting mats 20g", "WTS enchanting 5g" },
    },
    crafting_priced = {
        { "I want to sell alchemy transmute, 5g", "want to buy tailoring 5g, who has time" },
        { "I want to buy tailoring", "want to buy Tailoring Pattern 5g", "why would he want to buy an xmute for 5g" },
    },
    boosts_priced = {
        { "I want to buy a boost to 40, 50g", "want to sell boost 50g, who needs it", "boost for sale, dont be shy, 20g an hour" },
        { "I want to buy a boost", "I want to buy a boost, 5 people", "do you want to buy a boost for 50g or run it ourselves", "want to buy carry bags 5g", "a boost is for sale for 50g" },
    },
    boosts_wts = {
        { "WTS boost, any level", "wtb boost to 40", "WTS boost, any level, dont be shy", "WTB a carry, who has time", "WTS quick leveling, whisper for info", "wts aoe leveling" },
        { "WTB carry bags", "WTS [Carry Bag] 5g", "LF boost", "quick leveling is a myth" },
    },
    goods_craft = {
        { "WTS Pattern: Sample Robe", "wtb plans for Sample Blade", "WTS Formula: Enchant Sample", "wts enchanting mats", "WTB carry bags",
          "WTS [Carry Bag] 5g", "WTT formula enchant cloak" },
        { "LF Pattern: Sample Robe crafter, my mats", "nice recipe", "WTS Sample Blade", "selling a carry bag" },
    },
    goods_craft_priced = {
        { "selling pattern sample robe 50g, who needs it", "I want to buy enchanting mats, 5g each", "buying recipes 80 silver, who has some" },
        { "selling pattern sample robe, who needs it", "why is he selling that pattern for 50g", "WTS Pattern: Sample Robe 5g", "saw them selling plans for 10g" },
    },
    goods_craft_spoken = {
        { "selling a carry bag", "want to buy Formula: Enchant Sample", "recipes for sale", "buying enchanting mats 2g each" },
        { "why are people selling patterns so cheap", "do you want to sell your recipe", "WTS Pattern: Sample Robe" },
    },
    goods_phrases = {
        { "[Sample Axe] for sale", "looking to buy sample ore", "Hey, want to sell linen cloth" },
        { "my cat want to buy fish", "looking to buy a new chair for my desk", "want to buy a boost", "do you want to buy that", "WTS Sample Blade" },
    },
    goods_priced = {
        { "I want to buy sample ore, 5g each", "Sample Blade for sale 20g, dont be shy", "want to sell Sample Blade 1.5k gold, who needs it" },
        { "I want to buy sample ore", "want to buy it but im 5g short", "told her i want to buy the sword for 50g", "want to buy a boost, 50g" },
    },
    boost_runs = {
        { "Boost runs, 20g pst", "Sample Deep boosts, 5g per run", "powerleveling, whisper me" },
        { "LFM two boost runs", "are boost runs worth it", "that boost was long" },
    },
    junk = {
        { "cheap gold, fast delivery", "best gold store, stock ready", "buy wow gold here", "cheapest gold at www sample com" },
        { "WTS cheap gold bars", "the gold is cheap to make", "I need gold", "WTS linen cloth, cheap, gold only", "WTB silk cheap, gold ready",
          "linen, very cheap, gold on delivery", "alchemy or tailoring for cheap gold?", "WTS linen cheap, gold only, fast delivery" },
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
            { "selling summon to Sampletown", "LF Sample summon", "RATCHET SUMMON 5G, INV ME", "EPL summon?", "buying a Sampletown summnon", "warlock at the bank doing summons",
              "any summons to tanaris?", "Selling summom, whisper me", "SUMMON TANARIS / GADGETZAN READY", "summon to kargath?" },
            { "all this summoning gets on my nerves", "do not take his summon to tanaris", "LF1M Sample Deep, can summon",
              "can you summon me", "somebody else's winterspring summon was better, lol" },
        },
        summons_wts = {
            { "WTS summon to Sampletown", "WTS summon to tanaris 2g, why walk", "wtb Sampletown summnon", "wtb sum feralas", "WTS SUMS, is anyone stuck", "WTS summons, LFM after" },
            { "LF Sample summon", "WTS Sample Blade", "sum of it all" },
        },
        summons_sum = {
            { "LF sum tanaris", "sum ratchet 5g, inv me" },
            { "sum lvl 60 in stv ganking me", "sum people in org are crazy", "sum of us are in org, pst", "LF sum tank" },
        },
        summons_priced = {
            { "I want to buy a summon to tanaris, 2g", "want to sell sums 2g, who needs one" },
            { "i want to buy a summon next time", "is he looking to sell a summon for 2g", "WTS summon 2g" },
        },
        portals_priced = {
            { "I want to buy a portal to org, 1g", "portals for sale, who needs one, 1g" },
            { "I want to buy a portal", "want to buy rune of portals 1g", "that portal for sale for 1g was a joke" },
        },
        food_priced = {
            { "I want to buy mage water, 2g", "want to sell 55 water 1g, dont be shy" },
            { "i want to buy food before the raid", "want to buy water walking potion 2g", "wtb mage water 2g" },
        },
        portals_wts = {
            { "wtb portal", "WTS portals to every city, who needs one?", "WTB port to darnassus, where are the mages" },
            { "WTS [Rune of Portals] x20", "wtb runes of portals", "LF port", "WTS Sample Blade" },
        },
        portals = {
            { "Portals to every city, 1g, pst", "LF port, uc to org", "buying a portal", "FREE portals at the fountain", "any portals to stormwind" },
            { "where is the portal to stormwind", "that portal was closed", "I dont need any portal, pst me your recipe", "LFM, portal after", "selling runes of portals",
              "Mock crafts, pst, I port to you" },
        },
        food_wts = {
            { "WTB 55 water", "wtb magewater", "wtb mage water, is there a mage in sw", "wts water, who is thirsty" },
            { "wts water breathing elixirs", "WTB water walking potion", "WTS Globe of Water", "LF mage water 1g" },
        },
        goods_service = {
            { "wts water breathing elixirs", "WTB water walking potion", "WTS [Rune of Portals] x20", "WTT water breathing elixirs", "WTT rune of portals" },
            { "LF water breathing", "WTS portals", "WTS Sample Blade", "selling runes of portals" },
        },
        goods_service_spoken = {
            { "selling runes of portals", "water walking potions for sale", "want to buy portal runes" },
            { "why is he selling runes of portals", "every time i want to sell runes of portals", "WTS [Rune of Portals] x20" },
        },
        goods_service_priced = {
            { "I want to sell runes of portals, 1g each", "selling water walking potions 50s, who needs one" },
            { "I want to sell runes of portals", "is the vendor selling runes of portals for 1g", "WTS runes of portals 1g" },
        },
        summons_open = {
            { "sample summons, feralas and more, available now, never walk again", "FERALAS SUMMON 9G, inv for summon, why would they walk" },
            { "is there a summon to feralas", "why is no summon to feralas up", "LFM feralas, inv for summon", "summons available now" },
        },
        lockboxes_free = {
            { "free opening today, lockboxes of everyone here", "free lockpicking, any lockbox, never pay again" },
            { "why does nobody open my lockbox for free", "opening my first lockbox" },
        },
        summons_tour = {
            { "LF a bag tour for my alt", "bag world tour, whisper me", "selling a bag tour" },
            { "is the sleeping bag tour worth it", "the sleeping bag tour took me all night", "why is he selling a sleeping bag tour" },
        },
        summons_tour_wts = {
            { "WTB bag tour, dont be shy", "wts one bag world tour" },
            { "LF a bag tour", "WTB sleeping bag" },
        },
        crafting_mats_wts = {
            { "WTB Sample Blade, my mats", "WTS Sample Robe, your mats, who needs one" },
            { "WTB Sample Blade", "wts fiery, ur mats", "WTS crusader, your mats", "WTS Pattern: Sample Robe, your mats", "my mats are in the mail" },
        },
        food = {
            { "buying 55 water", "Free water and food at the fountain", "LF mage water 1g", "conjured food, tips welcome" },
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
            { "WTS Sample Blade 20g", "wtb sample ore, any amount", "wtt sample robe", "whisper me if you want to buy sample ore", "WTSSample Blade" },
            { "WTS summon to tanaris 2g", "wtb port, uc side please", "WTS boost, any level", "wts enchant cloak", "wtb mage water, two stacks for my alt",
              "sample ore is up today" },
        },
        goods_spoken = {
            { "Selling old maps, 5g", "buying old books", "anyone selling sample ore?" },
            { "Selling summons to tanaris 2g", "selling portals", "why is he selling that", "they stopped buying it" },
        },
        groups = {
            { "LFM BRD, need a tank", "Holy priest LFG strat", "LF tank for ubrs", "LF2M SM lib", "lf mage dire maul" },
            { "wts strat boost", "brd is long", "LF enchanter in sw", "I love ulda" },
        },
        group_calls = {
            { "LFM, whisper me", "lf1m plate wearer", "LF3M then go", "LFM UBRS, need healer, who is up", "LFM strat live, orb is reserved" },
            { "LFM for our guild, recruiting healers", "WTS runs, lfm", "LF tailor", "LFG anything", "stop the LFM spam" },
        },
        group_lfg = {
            { "LFG anything", "looking for more, whisper me" },
            { "how does lfg work", "is LFG down", "LFM, whisper me" },
        },
        group_raids = {
            { "LF heals for hyjal tonight", "naxx tonight, need 2 healers", "LF priest for naxx", "anyone keen for a wsg premade",
              "Barrow Deeps Sunday 8pm, 1SR MS > OS, sign up", "forming a premade for sample island", "any pvp premade?", "sample premade, pst for inv", "lf warlock barrow deeps", "looking for one mage for ony, pst" },
            { "wtb a summon near hyjal", "LF hyjal port", "WTS Head of Onyxia", "ony was fun", "how long is hyjal", "LF onyxia buff", "LF sum hyjal",
              "they are forming a premade again", "that pvp premade was rude", "lost to a premade group" },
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
    checkSpokenAds(iNS, 2)
    -- no ad for goods: gold for another game's, and a joke
    for _, line in ipairs({ "wtt sample pile of forever gold", "WTT era gold, sample rate", "buying a kiss", "buying one sample year's kiss" }) do
        assertEqual((judged(iNS, line)), "  ", line)
    end
    -- a mage who enchants too has every tag
    local _, both = judged(iNS, "Mage: portals, free water and enchanting, tips welcome")
    assertTrue(both.portals and both.food and both.enchanting)
    -- one kind is one tag: what is sold as a service is not under Goods as well
    for line, want in pairs({ ["WTS summon to tanaris 2g"] = "summons", ["wtb enchant cloak"] = "enchanting", ["wts Sample Blade 2g"] = "goods",
        ["WTS alchemy transmute"] = "crafting", ["wtb boost"] = "boosts", ["WTS Pattern: Sample Robe"] = "goods", ["wtb port darn"] = "portals",
        ["LF healer for a guild run, ony"] = "groups", ["LF1M heals can summon, hyjal"] = "groups",
        ["WTS linen cloth, cheap, gold only"] = "goods", ["WTS [Rune of Portals] x20"] = "goods", ["WTB carry bags"] = "goods",
        ["300 Enchanting, speed boots, your mats, FREE food & water!"] = "enchanting", ["Enchanting LFW, all necks, your mats, tips + PORTALS"] = "enchanting",
        ["{star} 300 ENCHANTING - SW {star} crusader, free food and water"] = "enchanting",
        -- the client's log writes this without the brackets, "LF WorkEnchanting"; chat does not
        ["LF Work|cffffd000|Htrade:1|h[Enchanting]|h|r crusader, pst"] = "enchanting",
        ["selling a sample kiss"] = "goods",
        ["WTS boost, any level, dont be shy"] = "boosts", ["LFM strat live, orb is reserved"] = "groups", ["wtb sum feralas"] = "summons",
        ["LF sum tanaris"] = "summons", ["wtb a bag tour"] = "summons", ["WTS fiery, 2g, ur mats"] = "enchanting", ["LF fiery, my mats"] = "enchanting",
        ["WTB Sample Blade, my mats"] = "crafting", ["WTS quick leveling, any class"] = "boosts",
        ["selling sample trasnmute 10g"] = "crafting", ["WTS sample trasnmute"] = "crafting",
        ["Enchanting, your mats, pst, I port to you"] = "enchanting" }) do
        local _, tags = judged(iNS, line)
        assertEqual(next(tags), want, line)
        assertEqual(next(tags, want), nil, line)
    end
end)

-- Cleaning makes "didn t" of "didn't", so a word the two lists of talk know has to stand there both ways.
test("defaults_talk_with_and_without_an_apostrophe", function()
    local FORMS = {}
    for _, form in ipairs({ "is nt", "was nt", "were nt", "are nt", "does nt", "did nt", "do nt", "would nt", "could nt", "should nt", "has nt", "have nt", "had nt", "wo nt", "ca nt",
        "i d", "you d", "they d", "you re", "they re", "i ll", "you ll", "they ll" }) do
        local word, rest = form:match("^(%S+) (%S+)$")
        if rest == "nt" then word, rest = word .. "n", "t" end
        FORMS[word .. rest] = word .. " " .. rest
    end
    for _, list in ipairs(T.NS.SHIPPED.shared.lists) do
        if list.id == "talk" or list.id == "price talk" then
            local has, seen = {}, 0
            for _, words in ipairs(list.words) do has[words] = true end
            for _, words in ipairs(list.words) do
                for joined, split in pairs(FORMS) do
                    for from, to in pairs({ [joined] = split, [split] = joined }) do
                        local other, n = (" " .. words .. " "):gsub(" " .. from .. " ", " " .. to .. " ")
                        if n > 0 then
                            seen = seen + 1
                            assertTrue(has[other:sub(2, -2)], ("%s: %q without %q"):format(list.id, words, other:sub(2, -2)))
                        end
                    end
                end
            end
            assertTrue(seen > 20, list.id .. " has such words")
        end
    end
end)

-- What anybody says in chat must not be able to switch a shipped rule off, as a pattern that is too slow is: they are all words.
test("defaults_no_rule_is_a_pattern", function()
    -- a long ad with a service's word again and again, three ways
    local LONG = "looking to %s enchants, your mats: enchant boots 7 agi, enchant cloak 3 agi, enchant bracer 9 str, enchant chest 4 stats, enchant gloves "
        .. "5 agi, enchant shield 7 sta, enchant blade 5 dmg, boost 11 11 11, tips welcome, at the bank %d"
    for _, client in ipairs({ "forever", "retail" }) do
        local iNS = shippedFor(client)
        for _, rule in ipairs(iNS.Rules.All("rules")) do assertEqual(rule.cond.regex, nil, client .. ": " .. rule.id) end
        for i, word in ipairs({ "sell", "buy", "sell or buy", "sell again" }) do iNS.Rules.Match(iNS.Clean.Text(LONG:format(word, i))) end
        for _, rule in ipairs(iNS.Rules.All("rules")) do assertEqual(iNS.Rules.IsStopped(rule.id), false, client .. ": " .. rule.id) end
        assertEqual(iNS.Rules.Crowded(), 0, client)
        local _, tags = judged(iNS, "i want to buy a boost, 50g")
        assertTrue(tags.boosts, client)
    end
end)

-- Goods leaves out every service, so a service somebody opens with "wts" has to have its own rule, whatever else is said.
test("defaults_opening_word_is_never_lost", function()
    local LISTS = { shared = { "enchanting", "enchants", "profession", "craft goods", "boost" },
        forever = { "bag tour", "summon", "portal", "food", "lockbox", "service goods", "dungeon", "raid" }, retail = { "runs", "raid", "raid sales", "keystone", "battleground", "retail craft" } }
    for _, client in ipairs({ "forever", "retail" }) do
        local iNS = shippedFor(client)
        for _, set in ipairs({ LISTS.shared, LISTS[client] }) do
            for _, id in ipairs(set) do
                for _, word in ipairs(iNS.Rules.Get("lists", id).words) do
                    for _, form in ipairs({ "WTS %s 5g", "wtb %s, where is everyone", "wtt %s, dont be shy", "%s for sale 5g", "looking to buy %s, 5g" }) do
                        local line = form:format(word)
                        local _, tags = judged(iNS, line)
                        assertTrue(next(tags) ~= nil, client .. ": " .. line)
                        assertEqual(tags.junk, nil, client .. ": " .. line)
                    end
                end
            end
        end
    end
end)

test("defaults_retail_table", function()
    local iNS = shippedFor("retail")
    checkRules(iNS, with({
        orders = { { "LF crafting order for a Sample Blade", "work order, sample robe" }, { "my work order is stuck", "in good order", "crafting is slow" } },
        mythic = { { "LF 2 dps for a +10 key", "tank LFG keystone", "LFM +10 key, who wants to come", "LF1M dps keystone, keep it chill" }, { "LF healer for mythic plus and raid guild", "I lost my key", "you know keystones are bad when everyone is selling them", "LFM sample raid", "my keystones are low", "wts mythic plus", "looking for a key to that door" } },
        mythic_spoken = { { "looking for a healer, +10 key", "looking for group, any keystone", "looking for a ret pally for +10 key" }, { "looking for a key to that door", "selling mythic plus, any week", "why is he looking for a group for his key" } },
        raids = { { "LFM normal raid, two healers", "lf1m tank heroic raid" }, { "LF raiders for heroic raid Tue 8pm", "Mock Guild is recruiting healers, lfm heroic raid", "LF guild heroic raid", "looking for the raid entrance", "wts heroic raid", "WTS saved heroic, Sample Keep", "WTB raid flasks", "the raid is long", "LFM +10 key", "my lockout is a saved heroic" } },
        raids_spoken = { { "looking for two healers, normal raid", "looking for people for delves", "looking for warlock for heroic raid" }, { "looking for the raid entrance", "why is everyone looking for raiders for this raid" } },
        raid_runs = { { "selling heroic raid spots, gold only", "we are selling heroic raid runs, whisper for price", "buying heroic raid run" }, { "why is he selling heroic raid runs", "LFM heroic raid, not selling anything" } },
        goods_spoken = { { "buying sample ore", "Selling old maps, 5g" }, { "why is he selling that", "thanks for buying lunch", "are you buying that", "I am done selling for today", "selling mythic plus" } },
        groups_spoken = { { "looking for a tank, any dungeon" }, { "looking for the dungeon entrance", "selling dungeon runs, looking for more", "Mock Guild, looking for people to do dungeons with" } },
        goods = { { "WTS Sample Blade 20g", "WTS linen cloth, cheap, gold only", "WTS Sample Robe, afk 5 min", "WTS Sample Robe, timed auction ends soon", "WTS flasks for mythic plus", "WTB raid flasks" },
            { "sample ore is up today", "LF tank", "WTS KSM", "buying sample ore", "WTS heroic raid", "WTS saved heroic, Sample Keep" } },
        groups = { { "LFM heroic dungeon", "Tank LFG, any dungeon" }, { "wts dungeon runs, lfm", "that dungeon is long", "Mock Guild recruits, any dungeon, lf healers" } },
        runs = { { "Selling KSM, any week", "buying a timed run" }, { "why is he selling KSM", "I got KSM today", "selling a sample robe" } },
        runs_wts = { { "WTS Mythic+ Runs, ask Samplename", "WTS AFK Leveling in Sample Keep", "wtb ksh, who can", "WTS sample timed runs", "WTS keystones, any week", "WTS armor stack", "WTB M0 runs", "wtb m 0 run", "WTS Myth 0-12", "WTB a few M0's", "WTS M0s, specific keys" },
            { "WTS Sample Robe, timed auction ends soon", "WTS flasks for mythic plus", "KSL done at last", "LFM +10 key", "WTS Sample Robe, afk 5 min" } },
        runs_priced = { { "I want to buy a mythic plus run, 50k", "KSM for sale, dont be shy, 100k gold", "want to sell saved heroic 100k, who wants it" },
            { "I want to buy a heroic raid run", "why would anyone want to buy KSM for 100k", "want to buy flasks for mythic plus 5k" } },
        raid_sales = { { "Join: the Mock team offers normal and heroic raids, loot trade", "selling full spots, saved heroic",
            "saved heroic, Sample Hall, gold only" }, { "my lockout is a saved heroic", "LFM heroic raid", "do they offer a loot trade", "Mock Guild offers heroic raids, full prio for raiders", "LFM heroic raid, loot trade ok, not selling anything" } },
        raid_sales_wts = { { "WTS saved heroic, Sample Keep, pay in raid", "wts heroic raid", "wtb saved heroic, who has one" }, { "LFM heroic raid", "WTS Sample Robe", "my lockout is a saved heroic" } },
        group_calls = { { "LFM, whisper me", "lf1m plate wearer", "LF3M then go, who is up" }, { "LFM +10 key", "LFM normal raid", "LFM for our guild, recruiting healers", "WTS runs, lfm", "stop the LFM spam" } },
        group_lfg = { { "LFG anything", "looking for more, whisper me" }, { "how does lfg work", "is LFG down", "LFG +10 key", "LFM, whisper me" } },
        group_roles = { { "LF tank, we are full after that", "looking for one more dps", "lf heals" },
            { "Mock Guild is recruiting, LF tank and healers", "LF healer for our guild", "LF tank +10 key", "LF healer normal raid", "LF healing enchant", "our tank left" } },
        group_pvp = { { "LF healer 3s", "LFM rbgs", "lf partner for 2v2 arena", "LFG epic bg premade" }, { "that arena was long", "LF pvp guild for rbgs", "WTS arena carry, lf buyers", "why do they lf 3s in trade" } },
        crafting_mats_wts = { { "WTB Sample Blade, my mats", "WTS Sample Robe, your mats, who needs one" }, { "WTB Sample Blade", "WTS crusader, your mats", "WTS Pattern: Sample Robe, your mats", "my mats are in the mail" } },
        crafting_retail = { { "LF jewelcrafter for a sample ring", "JC lfw, all rings", "Inscription, your mats, pst" }, { "where is the jewelcrafting trainer", "WTS jewelcrafting recipe", "jc is slow to level" } },
        crafting_retail_wts = { { "WTB jc, who is up", "WTS inscription, any contract" }, { "LF jewelcrafter", "WTS jewelcrafting recipes" } },
        crafting_retail_priced = { { "I want to buy a jewelcrafting cut, 5k, who can" }, { "I want to buy a jewelcrafting cut", "told them I want to buy inscription for 5g" } },
        crafting_recraft = { { "LF recraft Sample Blade, r5 mats", "LF for recraft Sample Robe", "can someone re-craft a Sample Belt?" },
            { "can anyone tell me if recraft needs sparks", "can someone link the recraft cost", "that recraft was costly", "how does a recraft work", "LF tank" } },
        crafting_lfc = { { "LFC Sample Blade", "LFC [Sample Robe] r5", "lfrc sample belt" }, { "LFC won again today", "anyone watching LFC tonight", "where do I find an lfc channel", "Sample Blade is nice", "LF tank" } },
    }))
    checkSpokenAds(iNS, 3)
    -- a sold run is not under Goods as well
    for line, want in pairs({ ["WTS KSM and armor stack, gold only"] = "boosts", ["wtb afk leveling"] = "boosts", ["WTS +10 key run 100k gold"] = "boosts",
        ["selling heroic raid spots, gold only"] = "boosts", ["LF raiders for heroic raid Tue 8pm"] = "recruiting", ["Mock Guild recruits, looking for players, sample dungeons too"] = "recruiting",
        ["WTS Sample Robe"] = "goods", ["LFC Sample Blade"] = "crafting", ["WTB M0 runs, armor stack"] = "boosts", ["WTS Sample Blade, drops in M0"] = "goods",
        ["WTB R5 Sample Tailoring: Sample Belt"] = "crafting", ["WTB Sample Blade, my mats"] = "crafting", ["WTS Sample Inscription: Sample Card"] = "crafting",
        ["wtb enchant cloak"] = "enchanting", ["WTS Pattern: Sample Robe"] = "goods",
        -- a group for a key or a raid is not under Groups as well
        ["LFM +10 key, need tank"] = "mythic", ["LF healer, normal raid"] = "raids", ["LF tank and dps"] = "groups", ["LFM 3s"] = "groups" }) do
        local _, tags = judged(iNS, line)
        assertEqual(next(tags), want, line)
        assertEqual(next(tags, want), nil, line)
    end
    local _, sale = judged(iNS, "WTS saved heroic, pay in raid")
    -- red under: a tag that shows once beside the one that hides: the ad would be in chat again
    assertTrue(sale.boosts and not sale.raids and not sale.goods, "a sold raid is a boost alone")
    local _, talk = judged(iNS, "a key is dull when people are selling mythic plus carries")
    assertEqual(talk.mythic or talk.boosts, nil, "talk about sold runs is no ad")
    for _, line in ipairs(TALK) do
        local _, tags = judged(iNS, line)
        assertEqual(next(tags), nil, line)
    end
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

test("defaults: the rules for addon lines know the errors NS.Notify.LooksLikeError knows, and say what chat does", function()
    local iNS = shippedFor("retail")
    local function inChat(line)
        local tags = {}
        for tag in pairs(select(2, judged(iNS, line, true))) do tags[#tags + 1] = tag end
        return iNS.Judge.Decide(tags)
    end
    for _, line in ipairs(ERRORS) do
        assertTrue(iNS.Notify.LooksLikeError(line), line)
        assertEqual(inChat(line), "show", line)
    end
    -- red under: "0 failed" and the like left out by the cleaned words, which hold no comma
    for _, line in ipairs(JOINED) do
        assertTrue(iNS.Notify.LooksLikeError(line), line)
        assertEqual(inChat(line), "show", line)
    end
    for _, line in ipairs(FINE) do
        assertTrue(not iNS.Notify.LooksLikeError(line), line)
        assertEqual(inChat(line), "hide", line)
    end
    -- red under: the words of LooksLikeError alone
    for _, line in ipairs(AMISS) do
        assertTrue(not iNS.Notify.LooksLikeError(line), line)
        assertEqual(inChat(line), "show", line)
    end
    -- a part that ends without a sign, which raises no warning. red under: a line without one taken for one part
    for _, line in ipairs({ "skipped=0 failed=3", "read:0 failed:3" }) do assertEqual(inChat(line), "show", line) end
    assertEqual(inChat("Sampleton is missing a flask"), "hide")
    assertEqual(inChat("Sample v2.1 loaded"), "hide")
    assertEqual(inChat("Sample could not be loaded"), "show", "an error although it is a startup line too")
    -- plain talk that a rule for addons would take is nobody's
    for _, line in ipairs({ "my addon failed, any error?", "new version of the addon is out" }) do assertEqual((judged(iNS, line)), "  ", line) end
end)
