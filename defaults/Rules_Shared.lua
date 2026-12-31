local _, NS = ...
-- defaults/Rules_Shared.lua — the tags, lists and rules that ship on both clients. The words are what players write in
-- public chat, counted on WoW Forever; no message is kept here. Why the rules are cut this way: docs/data-flow.md,
-- "The shipped rules".
--
-- Data only; modules/Rules.lua reads it and docs/schema.md describes it. An id is for good: a player's changes are
-- saved under it, so it is never given to something else, and an item is retired with `enabled = false`, not deleted.
-- `order` leaves room for each client's own tags. `chat` is where the tag's chat setting starts.
local L = NS.L
local ICON = "Interface\\Icons\\"

NS.SHIPPED = NS.SHIPPED or {}
-- What a tag the player makes starts with.
NS.SHIPPED.newTag = { color = "a9b4c2", chat = "hide" }
NS.SHIPPED.shared = {
    tags = {
        { id = "enchanting", name = L["Enchanting"], color = "e08cff", icon = ICON .. "Trade_Engraving", order = 50, chat = "hide" },
        { id = "crafting", name = L["Crafting"], color = "d9b27c", icon = ICON .. "Trade_BlackSmithing", order = 60, chat = "hide" },
        { id = "goods", name = L["Goods"], color = "f0a940", icon = ICON .. "INV_Misc_Coin_01", order = 80, chat = "hide" },
        { id = "groups", name = L["Groups"], color = "7fdc7a", icon = ICON .. "INV_Misc_GroupNeedMore", order = 100, chat = "once" },
        { id = "recruiting", name = L["Recruiting"], color = "5fc98f", icon = ICON .. "INV_Letter_15", order = 130, chat = "hide" },
        { id = "boosts", name = L["Boosts"], color = "ff9a62", icon = ICON .. "Spell_Nature_Bloodlust", order = 140, chat = "hide" },
        { id = "junk", name = L["Junk"], color = "ff7a6b", icon = ICON .. "INV_Misc_Bone_HumanSkull_01", order = 150, chat = "block" },
        -- given by the language filter (modules/Judge.lua) and by no rule
        { id = "languages", name = L["Other languages"], color = "8fa3b8", icon = ICON .. "INV_Misc_Book_09", order = 155, chat = "block" },
        -- for what other addons print, by the last three rules
        { id = "addons", name = L["Addons"], color = "a9b4c2", icon = ICON .. "INV_Misc_Note_01", order = 160, chat = "hide" },
        { id = "addon_errors", name = L["Addon errors"], color = "ff7a6b", icon = ICON .. "INV_Misc_Bomb_05", order = 170, chat = "show" },
        { id = "addon_startup", name = L["Addon startup"], color = "8fa3b8", icon = ICON .. "INV_Misc_Gear_01", order = 180, chat = "hide" },
    },
    lists = {
        -- the opening words of the two sides of an ad, which modules/Side.lua reads; what follows "lf" it knows itself
        { id = "offers", words = { "wts", "selling", "for sale", "want to sell", "looking to sell", "lfw", "lfm", "recruiting", "recruits" } },
        { id = "wanted", words = { "wtb", "buying", "want to buy", "looking to buy", "lfg" } },
        -- what tells the side of an ad that has none of those
        { id = "offer hints", words = { "your mats", "ur mats", "your mat", "ur mat", "your materials", "tips welcome", "tips appreciated",
            "tip appreciated", "tips are welcome", "tips are appreciated", "tips are greatly appreciated", "for inv", "for invite", "inv for",
            "invite for", "inv me", "invite me", "whisper inv", "auto inv", "auto invite", "open trade", "free portals", "free ports",
            "free water", "free food", "free summons", "sign up", "anyone need", "healers needed", "healer needed", "heals needed",
            "dps needed", "tank needed", "tanks needed", "wisper inv", "per run", "loot trade" } },
        { id = "wanted hints", words = { "will tip", "can tip", "will pay", "can someone", "can anyone",
            "any enchanter", "any enchanters", "any mage", "any mages", "any warlock", "any warlocks", "any lock", "any locks", "any summon",
            "any summons", "any port", "any ports", "any portal", "any portals", "any group", "any groups", "any guild", "any guilds" } },
        { id = "selling", words = { "wts", "selling", "for sale", "want to sell", "looking to sell" } },
        { id = "buying", words = { "wtb", "buying", "want to buy", "looking to buy" } },
        -- the opening words nobody uses in plain talk: with one of them an ad is one, whatever else it says
        { id = "trade words", words = { "wts", "wtb", "wtt", "for sale", "want to sell", "want to buy", "looking to sell", "looking to buy" } },
        { id = "looking", words = { "lf", "lfm", "lfg", "lf1m", "lf2m", "lf3m", "lf4m", "lf5m", "lf1", "lf2", "lf3", "lf4", "looking for" } },
        { id = "group calls", words = { "lfm", "lfg", "lf1m", "lf2m", "lf3m", "lf4m", "lf5m", "lf1", "lf2", "lf3", "lf4", "lf more", "looking for more" } },
        { id = "role", words = { "tank", "tanks", "healer", "healers", "heal", "heals", "dps" } },
        { id = "class", words = { "warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid", "pally", "lock",
            "sham", "shammy", "spriest", "hpal", "rsham", "rshammy", "rdruid", "moonkin", "boomkin" } },
        { id = "profession", words = { "alchemist", "alchemy", "transmute", "transmutes", "xmute", "xmutes", "blacksmith", "blacksmithing", "bs",
            "weaponsmith", "armorsmith", "hammersmith", "swordsmith", "axesmith", "engineer", "engineering", "leatherworker",
            "leatherworking", "lw", "tailor", "tailoring" } },
        { id = "enchanting", words = { "enchanter", "enchanters", "enchanting", "enchant", "enchants", "ench", "enchs", "chanter",
            "enchangter", "enchater", "enchnater", "enchantment", "enchantments" } },
        -- enchants people name without the word
        { id = "enchants", words = { "crusader", "fiery weapon", "minor speed", "boot speed", "boots speed", "lifestealing", "spellblasting",
            "neck enchants", "chest stats", "riding skill", "to boots", "to bracer", "to bracers", "to gloves", "to cloak", "to chest", "to weapon", "to shield", "to helm",
            "to neck", "to 2h" } },
        -- goods that have a craft's or a service's word in their name
        { id = "craft goods", words = { "pattern", "patterns", "plans", "recipe", "recipes", "formula", "formulas", "schematic", "schematics",
            "enchanting mats", "enchant mats", "enchanting materials", "enchanting rod", "carry bag", "carry bags" } },
        { id = "mats", words = { "my mats", "your mats", "ur mats", "own mats", "my mat", "your mat", "ur mat", "my materials", "your materials",
            "have mats", "have materials", "got mats" } },
        -- how an ad asks to be answered, and what it says of its price
        { id = "calls", words = { "pst", "inv", "invite", "whisper", "w me", "msg me", "pm me", "open trade", "tip", "tips", "tipping", "cheap",
            "fast", "free" } },
        -- the same for a craft, which people ask questions about: "any tips" and "fast" tell nothing there
        { id = "craft calls", words = { "pst", "inv", "invite", "whisper", "w me", "msg me", "pm me", "open trade", "tipping", "tips welcome", "tips appreciated",
            "tip appreciated", "tips are welcome", "tips are appreciated", "for tips", "for a tip", "any tip", "will tip", "can tip", "for free",
            "free enchants", "free enchanting", "free crafts" } },
        { id = "recruit", words = { "recruiting", "recruits", "recruitment", "raid times", "raiding times", "raid days", "raid nights",
            "raiding days", "raiding nights",
            "seeking raiders", "seeking members", "additional raiders", "more raiders" } },
        { id = "boost", words = { "boost", "boosts", "boosting", "carry", "carries", "powerleveling", "power leveling" } },
        -- words of talk about a thing, which an ad for it seldom has
        { id = "talk", words = { "how do", "how does", "how much", "how many", "how long", "how can", "how to", "how about",
            "how come", "why", "what is", "what s", "whats", "what are", "what do", "what does", "what lvl", "what level", "when is", "when does", "when do",
            "where", "wheres", "who", "whos", "whose", "is", "isnt", "was", "wasnt", "were",
            "does", "doesnt", "did", "didnt", "dont", "do not", "don t", "he", "hes", "she", "shes", "they", "theyre", "them", "their", "his", "him", "her",
            "should", "would", "lol", "lmao", "lmfao", "rofl", "wtf", "omg", "because", "maybe", "probably", "think", "thought", "heard",
            "seems", "worth", "trust", "scam", "scammer", "scammed", "ignore", "reported", "stop", "stopped", "never", "literally", "thanks for", "thank you", "thats", "that s",
            "trainer", "vendor", "nobody", "everyone", "quit", "keep", "keeps", "i took", "i got", "i just", "i lost", "i made", "i was", "i saw",
            "i use", "i used", "i need to", "i want to", "anyone know", "anybody know", "somebody else s", "someone else s", "people are selling", "peeps are selling",
            "tips on", "tips about", "tips for leveling", "tips for level", "any tips for", "need tips", "looking for tips", "way to level", "ways to level",
            "fast way", "fastest way", "quickest way", "best way", "easiest way", "cheap way", "cheapest way" } },
    },
    rules = {
        { id = "enchanting", name = L["Enchanting offered or wanted"], when = '{enchanting} + selling / buying / {looking} / lfw / {mats} / {craft calls} / {enchants} / "any enchanter" / "any enchanters" -formula -formulas -recipe -recipes -"enchanting mats" -"enchant mats" -"enchanting materials" -"enchanting rod" -{talk}', tags = { "enchanting" } },
        -- a service with one of the {trade words} has a rule of its own: goods leave services out, so nothing else would have it
        { id = "enchanting_wts", name = L["Enchanting, with WTS or WTB"], when = '{enchanting} / {enchants} + {trade words} -formula -formulas -recipe -recipes -"enchanting mats" -"enchant mats" -"enchanting materials" -"enchanting rod"', tags = { "enchanting" } },
        { id = "enchants", name = L["An enchant by its name"], when = "{enchants} + selling / buying / {looking} / {mats} -{craft goods} -{profession} -{talk}", tags = { "enchanting" } },
        { id = "crafting", name = L["Crafting offered or wanted"], when = "{profession} + selling / buying / {looking} / lfw / {mats} / {craft calls} -{craft goods} -{talk}", tags = { "crafting" } },
        { id = "crafting_wts", name = L["Crafting, with WTS or WTB"], when = "{profession} + {trade words} -{craft goods}", tags = { "crafting" } },
        { id = "crafting_mats", name = L["Something made for you"], when = '{mats} / lfw / "can craft" / "doing crafting" + {selling} / {looking} / lfw / craft / crafting / tip / tips -{enchanting} -{enchants} -{talk}', tags = { "crafting" } },
        { id = "crafting_wanted", name = L["A crafter wanted"], when = 'craft / crafter / crafters / spurs / "shield spike" / "shield spikes" + {looking} -{enchanting} -{talk}', tags = { "crafting" } },
        { id = "goods_craft", name = L["Patterns, recipes, materials and bags"], when = "{craft goods} + {selling} / {buying}", tags = { "goods" } },
        { id = "recruiting", name = L["Guilds and players looking for one"], when = '{looking} + guild / guilds / raiders / members / "raid team" / "raiding team" -{group calls} -"guild run" -"guild clear" -"guild group" -"guild bank" -"guild vendor" -"what guild" -"my guild" -old -trainer -how -why -where', tags = { "recruiting" } },
        { id = "recruiting_words", name = L["Guilds recruiting"], when = '{recruit} -"my raid" -"for me"', tags = { "recruiting" } },
        { id = "boosts", name = L["Boosts for sale or wanted"], when = '{boost} + selling / buying / {looking} -{group calls} -"carry bag" -"carry bags" -{talk}', tags = { "boosts" } },
        { id = "boosts_wts", name = L["Boosts, with WTS or WTB"], when = '{boost} + {trade words} -"carry bag" -"carry bags"', tags = { "boosts" } },
        -- an ad that says neither, "Boost runs 20g"
        { id = "boost_runs", name = L["Boost runs"], when = '{boost} + runs / "per run" / {calls} -{selling} -{buying} -{looking} -"carry bag" -"carry bags" -"can carry" -{talk} -are', tags = { "boosts" } },
        -- Its tag blocks, so it asks for two signs, and what is sold or wanted in the usual words is never junk: "linen, cheap, gold only"
        { id = "junk", name = L["Gold sites"], when = '"cheap gold" / "cheapest gold" / "gold store" / "gold shop" / "wow gold" + "fast delivery" / "instant delivery" / "quick delivery" / "safe delivery" / "stock ready" / "gold here" / www / com / paypal -{trade words} -{talk}', tags = { "junk" } },
        -- WHAT OTHER ADDONS PRINT, which no other rule is asked about. The errors are the words of NS.Notify.LooksLikeError as far as words
        -- can say them: "lua" stands for ".lua:12", and a line that says "no errors" is left out whole.
        -- "out of date" is the rule's own: such a line stays in chat and raises no warning. "missing" is no word of it, since a
        -- buff check prints "Sampleton is missing a flask" for each player.
        -- "skipped 0, failed 3" does not say "0 failed" (NS.Clean.InOnePart)
        { id = "addon_all", name = L["Everything addons print"], source = "addon", tags = { "addons" } },
        { id = "addon_errors", name = L["Addon errors"], source = "addon", when = 'error / errors / failed / failure / failures / exception / "could not" / "couldn\'t" / "unable to" / "attempt to" / "nil value" / lua / "stack traceback" / "out of date" -"no error" -"no errors" -"0 error" -"0 errors" -"without error" -"without errors" -"without any error" -"without any errors" -"0 failed" -"no failure" -"no failures" -"0 failure" -"0 failures"', tags = { "addon_errors" } },
        -- "version" finds "new version" as well, and "for options" what comes after "type /sample"
        { id = "addon_startup", name = L["Loaded and version lines"], source = "addon", when = 'loaded / version / "update available" / "for options"', tags = { "addon_startup" } },
    },
}
