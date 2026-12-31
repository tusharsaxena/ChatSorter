local _, NS = ...
-- defaults/Rules_Shared.lua — the tags, lists and rules that ship on both clients. The words are what players write in
-- public chat, counted on WoW Forever; no message is kept here. Why the rules are cut this way: docs/data-flow.md,
-- "The shipped rules".
--
-- Data only; modules/Rules.lua reads it and docs/schema.md describes it. An id is for good: a player's changes are
-- saved under it, so it is never given to something else, and an item is retired with `enabled = false`, not deleted.
-- A rule is written in words, never as a pattern: a long message can make a pattern slow, and then the rule would be switched off.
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
        -- what nobody uses in plain talk: with one of these an ad is one, whatever else it says
        { id = "trade words", words = { "wts", "wtb", "wtt", "for sale pst", "for sale whisper", "for sale w me",
            "pst if you want to buy", "pst if you want to sell", "pst me if you want to buy", "pst me if you want to sell",
            "whisper if you want to buy", "whisper if you want to sell", "whisper me if you want to buy", "whisper me if you want to sell",
            "w me if you want to buy", "w me if you want to sell", "msg me if you want to buy", "msg me if you want to sell",
            "pm me if you want to buy", "pm me if you want to sell", "message me if you want to buy", "message me if you want to sell",
            "dm me if you want to buy", "dm me if you want to sell" } },
        -- the same in plain words, which people do use when they talk: a rule that reads these leaves out {talk}
        { id = "trade phrases", words = { "for sale", "want to sell", "want to buy", "looking to sell", "looking to buy" } },
        -- the same at the beginning, where "the kids want to buy pizza" has none: a list with `first` counts nowhere else
        { id = "opens with", first = true, words = { "want to buy", "want to sell", "hi want to buy", "hi want to sell", "hey want to buy", "hey want to sell",
            "hello want to buy", "hello want to sell", "still want to buy", "still want to sell", "also want to buy", "also want to sell",
            "anyone want to buy", "anyone want to sell", "anybody want to buy", "anybody want to sell", "hi anyone want to buy", "hi anyone want to sell",
            "hey anyone want to buy", "hey anyone want to sell", "hello anyone want to buy", "hello anyone want to sell", "hi still want to buy",
            "hi still want to sell", "hey still want to buy", "hey still want to sell" } },
        { id = "looking", words = { "lf", "lfm", "lfg", "lf1m", "lf2m", "lf3m", "lf4m", "lf5m", "lf1", "lf2", "lf3", "lf4", "looking for" } },
        { id = "group calls", words = { "lfm", "lfg", "lf1m", "lf2m", "lf3m", "lf4m", "lf5m", "lf1", "lf2", "lf3", "lf4", "lf more", "looking for more" } },
        { id = "role", words = { "tank", "tanks", "healer", "healers", "heal", "heals", "dps" } },
        { id = "class", words = { "warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid", "pally", "lock",
            "sham", "shammy", "spriest", "hpal", "rsham", "rshammy", "rdruid", "moonkin", "boomkin" } },
        { id = "profession", words = { "alchemist", "alchemy", "transmute", "transmutes", "trasnmute", "xmute", "xmutes", "blacksmith", "blacksmithing", "bs",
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
        -- enchants by a short name that stands in the name of an item too: they count only beside {whose mats}
        { id = "enchant short", words = { "fiery", "str gloves", "agi gloves", "str bracer", "str bracers", "agi bracer", "agi bracers", "stam bracer",
            "stam bracers" } },
        -- of {mats}, what says that something is made for somebody
        { id = "whose mats", words = { "my mats", "your mats", "ur mats", "my mat", "your mat", "ur mat" } },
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
        { id = "boost", words = { "boost", "boosts", "boosting", "carry", "carries", "powerleveling", "power leveling", "aoe leveling", "quick leveling" } },
        -- words of talk about a thing, which an ad for it seldom has
        { id = "talk", words = { "how do", "how does", "how much", "how many", "how long", "how can", "how to", "how about",
            "how come", "why", "what is", "what s", "whats", "what are", "what do", "what does", "what lvl", "what level", "when is", "when does", "when do",
            "where", "wheres", "who", "whos", "whose", "is", "isnt", "isn t", "was", "wasnt", "wasn t", "were", "werent", "weren t", "arent", "aren t",
            "does", "doesnt", "doesn t", "did", "didnt", "didn t", "dont", "do not", "don t", "he", "hes", "she", "shes", "they", "theyre", "they re", "them", "their", "his", "him", "her",
            "should", "would", "lol", "lmao", "lmfao", "rofl", "wtf", "omg", "because", "maybe", "probably", "think", "thought", "heard",
            "seems", "worth", "trust", "scam", "scammer", "scammed", "ignore", "reported", "stop", "stopped", "never", "literally", "thanks for", "thank you", "thats", "that s",
            "trainer", "vendor", "nobody", "everyone", "quit", "keep", "keeps", "i took", "i got", "i just", "i lost", "i made", "i was", "i saw",
            "i use", "i used", "i need to", "i want to", "anyone know", "anybody know", "somebody else s", "someone else s", "people are selling", "peeps are selling",
            "tips on", "tips about", "tips for leveling", "tips for level", "any tips for", "need tips", "looking for tips", "way to level", "ways to level",
            "fast way", "fastest way", "quickest way", "best way", "easiest way", "cheap way", "cheapest way",
            -- around the {trade phrases}
            "do you want", "did you want", "you want to", "u want to", "you looking to", "you still want", "we want to", "you re looking to",
            "youre looking to", "people want to", "people looking to", "guy looking to", "guys looking to", "not looking to", "if looking to",
            "if i want", "are you looking to", "are you selling", "are you buying", "are you still", "are these", "are those", "are people",
            "there are", "there s", "theres", "there will", "not for sale", "nothing for sale", "nothing good", "nothing to", "nothing left", "nothing here", "nothing but", "buy nothing", "anything for sale", "something for sale",
            "stuff for sale", "one for sale", "some for sale", "none for sale", "it for sale", "that for sale", "this for sale", "these for sale",
            "those for sale", "it still for sale", "that still for sale", "for sale in the", "for sale on the", "for sale at the", "for sale again",
            "for sale or", "to buy it", "to buy that", "to buy this", "want to buy the", "to buy my", "want to buy one", "want to buy some",
            "want to buy more", "to buy something", "to buy anything", "to buy everything", "to buy stuff", "to buy from", "to buy back",
            "to sell it", "to sell that", "want to sell one", "to sell something", "to sell anything", "to sell everything", "to sell stuff",
            "to sell junk", "to sell my junk", "someday", "some day", "yesterday", "really want to", "only want to",
            "just want to", "always want to", "time to", "tired of", "thinking of", "thinking about", "guys want to", "been looking to", "only looking to",
            "to sell me on", "to sell me a", "to buy me", "auction house has", "to the auction house", "from the auction house", "we have no", "have no idea",
            "have no clue", "have no gold", "have no money", "have no luck", "for myself", "by myself", "run it myself", "do it myself", "farm it myself", "make it myself",
            "for yourself", "run it yourself", "do it yourself", "farm it yourself", "make it yourself", "for ourselves", "run it ourselves", "do it ourselves",
            "farm it ourselves", "make it ourselves", "i wish", "we wish", "wish i", "wish we", "wish you", "wish people", "wish someone", "wish there",
            "i remember", "cant remember", "can t remember", "remember when", "remember to", "remember that", "i guess", "guess i", "guess we", "guess you",
            "guess what", "guess it", "guess so", "i hate", "we hate", "hate it", "hate that", "hate when", "hate people", "might want", "may want", "will want", "ll want", "ill want", "i ll want", "youll want", "you ll want", "theyll want", "they ll want", "youd", "you d", "d want", "id want", "i d want",
            "theyd want", "they d want", "wont want", "won t want", "gonna want", "wouldnt want", "wouldn t want", "couldnt want", "couldn t want", "no one want",
            "no one wants", "no one needs", "no one buys", "no one will", "noone want", "noone wants", "noone needs", "noone buys", "noone will",
            "are for sale", "too many people", "so many people", "too many ads", "so many ads", "are too many", "are so many", "see too many",
            "see so many", "seeing too many", "seeing so many", "man so many", "says" } },
        -- the same at the beginning only: "so many boosts for sale", but not "patterns for sale, so many to pick from"
        { id = "talk opens", first = true, words = { "too many", "so many", "way too many", "wow so many", "wow too many", "no one", "noone", "nobody",
            "nothing", "remember", "guess", "hate", "wish", "paid", "spent", "saw a", "saw an", "saw the",
            "saw this", "saw that", "saw one", "saw two", "saw three", "saw 2", "saw 3", "saw 4", "saw 5", "saw some", "saw someone", "saw people",
            "farmed all", "farmed enough", "farmed for", "looted my", "earned my", "dropped my" } },
        -- what says that a price is only talked about: {talk} is too much to leave out where an ad names its price. A word that stands in the name
        -- of a thing or in an ad as well ("elixir of might", "short sword", "just dropped") is only here with the words beside it
        { id = "price talk", words = { "why", "how", "is", "isnt", "isn t", "was", "wasnt", "wasn t", "were", "werent", "weren t", "did", "didnt", "didn t",
            "doesnt want", "doesn t want", "arent looking", "aren t looking", "arent for sale", "aren t for sale", "he", "she", "they", "them", "him", "her", "his", "told", "said", "i saw",
            "we saw", "just saw", "saw it", "saw a", "saw an", "saw the", "saw this", "saw that", "saw one", "saw some", "saw someone", "saw people",
            "seen", "bought", "lol", "lmao", "lmfao", "rofl", "wtf", "omg", "but", "should", "would", "could", "think", "thought", "heard", "worth",
            "if i", "if we", "if it", "if its", "if the", "if that", "if this", "if there", "if people", "if you want to", "if only", "if my", "if not", "as if",
            "even if", "what if", "or a", "or an", "or the", "or not", "or keep", "or just", "or maybe", "or should", "or what", "or is", "or do", "or nah", "or something", "or wait",
            "need", "enough", "i save", "to save", "save up", "save for", "save my", "save some", "saving", "saved up", "im short", "i m short", "short on", "short of", "short and",
            "short lol", "bit short", "still short", "until i", "until we", "until the", "until it", "until my", "until then", "until next", "cost", "costs",
            "someday", "some day", "one day i", "one day we", "yesterday", "never want", "never buy", "never sell", "never for", "never again", "never had",
            "never have", "never going", "never gonna", "never get", "never got", "never pay", "never paid", "never been", "i never", "dont want", "don t want", "not want", "not for sale",
            "cant", "can t", "vendor", "trainer", "a mount", "my mount", "the mount", "epic mount", "new mount", "first mount", "own mount", "40 mount", "60 mount",
            "do you", "it for sale", "that for sale", "at level", "i want to buy it", "i want to buy that", "i want to buy this", "i want to buy the",
            "i want to buy my", "i want to sell it", "i want to sell that", "i might", "you might", "we might", "might want", "might buy", "might sell",
            "might be", "might have", "might need", "might get", "might as well", "may want", "will want", "ll want", "ill want", "i ll want", "youll want", "you ll want",
            "theyll want", "they ll want", "d want", "id want", "i d want", "youd want", "you d want", "theyd want", "they d want", "wont want", "won t want", "gonna want", "wouldnt", "wouldn t",
            "couldnt", "couldn t", "no one want", "no one wants", "no one needs", "no one buys", "no one will", "noone want", "noone wants", "noone needs",
            "noone buys", "noone will", "nobody want", "nobody wants", "nobody needs", "nobody buys", "nobody will", "not sure", "no way", "no chance",
            "too many people", "so many people", "are too many", "are so many", "people are", "people want", "people selling", "people looking",
            "from ah", "from the ah", "from the auction house", "brb", "and level",
            "now i want", "so i want", "then i want", "and i want", "when i", "once i", "as soon as", "i farmed", "we farmed", "just farmed", "i looted", "we looted", "i just looted", "i earned", "we earned", "earned my",
            "spent", "i dropped", "boss dropped", "dropped me", "i paid", "we paid", "just paid", "already paid", "got paid", "paid for", "paid too", "i lost", "we lost",
            "just lost", "lost my", "lost all", "buy nothing", "gave me", "im at", "i m at", "to buy everything", "to buy anything", "still want to buy more", "buy an epic", "i keep", "we keep",
            "people keep", "to keep", "keep it", "keep buying", "keep selling", "keep getting", "stop buying", "stop selling", "stop trying", "please stop", "recommend",
            "scammed", "finally", "at the mall" } },
    },
    rules = {
        { id = "enchanting", name = L["Enchanting offered or wanted"], when = '{enchanting} + selling / buying / {trade phrases} / {looking} / lfw / {mats} / {craft calls} / {enchants} / "any enchanter" / "any enchanters" -formula -formulas -recipe -recipes -"enchanting mats" -"enchant mats" -"enchanting materials" -"enchanting rod" -{talk} -{talk opens}', tags = { "enchanting" } },
        -- who asks for an enchanter may name the recipe they must know, which the rule above takes for a recipe on sale
        { id = "enchanting_wanted", name = L["An enchanter wanted"], when = '"lf enchanter" / "lf an enchanter" / "lf enchanters" / "looking for enchanter" / "looking for an enchanter" -{talk} -{talk opens}', tags = { "enchanting" } },
        -- a service with one of the {trade words} has a rule of its own: goods leave services out, so nothing else would have it
        { id = "enchanting_wts", name = L["Enchanting, with WTS or WTB"], when = '{enchanting} / {enchants} + {trade words} -formula -formulas -recipe -recipes -"enchanting mats" -"enchant mats" -"enchanting materials" -"enchanting rod"', tags = { "enchanting" } },
        { id = "enchanting_priced", name = L["Enchanting, in plain words with a price"], when = "{enchanting} / {enchants} + {trade phrases} + {price} -{craft goods} -{price talk} -{talk opens}", tags = { "enchanting" } },
        { id = "enchants", name = L["An enchant by its name"], when = "{enchants} + selling / buying / {trade phrases} / {looking} / {mats} -{craft goods} -{profession} -{talk} -{talk opens}", tags = { "enchanting" } },
        { id = "enchants_mats", name = L["An enchant by a short name"], when = "{enchant short} + {whose mats} + selling / buying / {trade phrases} / {looking} -{craft goods} -{profession} -{talk} -{talk opens}", tags = { "enchanting" } },
        { id = "enchants_mats_wts", name = L["An enchant by a short name, with WTS or WTB"], when = "{enchant short} + {whose mats} + {trade words} -{craft goods}", tags = { "enchanting" } },
        { id = "crafting", name = L["Crafting offered or wanted"], when = "{profession} + selling / buying / {trade phrases} / {looking} / lfw / {mats} / {craft calls} -{craft goods} -{talk} -{talk opens}", tags = { "crafting" } },
        { id = "crafting_wts", name = L["Crafting, with WTS or WTB"], when = "{profession} + {trade words} -{craft goods}", tags = { "crafting" } },
        { id = "crafting_priced", name = L["Crafting, in plain words with a price"], when = "{profession} + {trade phrases} + {price} -{craft goods} -{price talk} -{talk opens}", tags = { "crafting" } },
        { id = "crafting_mats", name = L["Something made for you"], when = '{mats} / lfw / "can craft" / "doing crafting" + {selling} / {looking} / lfw / craft / crafting / tip / tips -{enchanting} -{enchants} -{enchant short} -{talk} -{talk opens}', tags = { "crafting" } },
        { id = "crafting_wanted", name = L["A crafter wanted"], when = 'craft / crafter / crafters / spurs / "shield spike" / "shield spikes" + {looking} -{enchanting} -{talk} -{talk opens}', tags = { "crafting" } },
        { id = "goods_craft", name = L["Patterns, recipes, materials and bags"], when = "{craft goods} + {trade words}", tags = { "goods" } },
        { id = "goods_craft_spoken", name = L["Patterns, recipes and materials, in plain words"], when = "{craft goods} + selling / buying / {trade phrases} -{talk} -{talk opens}", tags = { "goods" } },
        { id = "goods_craft_priced", name = L["Patterns, recipes and materials, with a price"], when = "{craft goods} + selling / buying / {trade phrases} + {price} -{price talk} -{talk opens}", tags = { "goods" } },
        { id = "recruiting", name = L["Guilds and players looking for one"], when = '{looking} + guild / guilds / raiders / members / "raid team" / "raiding team" / "progression focused" -{group calls} -"guild run" -"guild clear" -"guild group" -"guild bank" -"guild vendor" -"what guild" -"my guild" -old -trainer -how -why -where', tags = { "recruiting" } },
        { id = "recruiting_words", name = L["Guilds recruiting"], when = '{recruit} -"my raid" -"for me"', tags = { "recruiting" } },
        { id = "boosts", name = L["Boosts for sale or wanted"], when = '{boost} + selling / buying / {trade phrases} / {looking} -{group calls} -"carry bag" -"carry bags" -{talk} -{talk opens}', tags = { "boosts" } },
        { id = "boosts_wts", name = L["Boosts, with WTS or WTB"], when = '{boost} + {trade words} -"carry bag" -"carry bags"', tags = { "boosts" } },
        { id = "boosts_priced", name = L["Boosts, in plain words with a price"], when = '{boost} + {trade phrases} + {price} -"carry bag" -"carry bags" -{price talk} -{talk opens}', tags = { "boosts" } },
        -- an ad that says neither, "Boost runs 20g"
        { id = "boost_runs", name = L["Boost runs"], when = '{boost} + runs / "per run" / {calls} -{selling} -{buying} -{looking} -"carry bag" -"carry bags" -"can carry" -{talk} -{talk opens} -are', tags = { "boosts" } },
        -- Its tag blocks, so it asks for two signs, and what is sold or wanted in the usual words is never junk: "linen, cheap, gold only"
        { id = "junk", name = L["Gold sites"], when = '"cheap gold" / "cheapest gold" / "gold store" / "gold shop" / "wow gold" + "fast delivery" / "instant delivery" / "quick delivery" / "safe delivery" / "stock ready" / "gold here" / www / com / paypal -{trade words} -{trade phrases} -{talk} -{talk opens}', tags = { "junk" } },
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
