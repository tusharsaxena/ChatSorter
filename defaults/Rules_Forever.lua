local _, NS = ...
-- defaults/Rules_Forever.lua — what ships on WoW Forever only (clients-§5: one list per client, picked once by
-- modules/Rules.lua). Where the words come from, the shape and the rule about ids: defaults/Rules_Shared.lua.
local L = NS.L
local ICON = "Interface\\Icons\\"

NS.SHIPPED = NS.SHIPPED or {}
NS.SHIPPED.forever = {
    tags = {
        { id = "summons", name = L["Summons"], color = "b48cff", icon = ICON .. "Spell_Shadow_Twilight", order = 10, chat = "hide" },
        { id = "portals", name = L["Portals"], color = "6cc5ff", icon = ICON .. "Spell_Arcane_PortalStormWind", order = 20, chat = "hide" },
        { id = "food", name = L["Food & water"], color = "6fe0d0", icon = ICON .. "INV_Drink_18", order = 30, chat = "hide" },
        { id = "lockboxes", name = L["Lockboxes"], color = "c9d07a", icon = ICON .. "INV_Misc_Key_03", order = 40, chat = "hide" },
    },
    lists = {
        { id = "summon", words = { "summon", "summons", "summom", "summoms", "sumon", "sumons", "summnon", "sommon", "sommons", "summ", "summs" } },
        -- the summons to every place of the sleeping bag quest, one after the other
        { id = "bag tour", words = { "bag tour", "bag tours", "bag world tour" } },
        { id = "portal", words = { "portal", "portals", "port", "ports" } },
        { id = "food", words = { "mage water", "magewater", "mage food", "35 water", "45 water", "55 water", "55water", "lvl water", "level water", "conjured", "free water",
            "free food", "water food", "food water", "water and food", "food and water", "wts water", "wtb water", "lf water", "wts food", "wtb food",
            "lf food" } },
        -- goods that have a service's word in their name
        { id = "service goods", words = { "water breathing", "water walking", "rune of portals", "runes of portals", "portal rune", "portal runes",
            "port rune", "port runes" } },
        { id = "lockbox", words = { "lockbox", "lockboxes", "lock box", "lock boxes", "locksmith", "lockpick", "lockpicker", "lockpickers",
            "lockpicking", "pick lock", "pick locks" } },
        -- an enchanter's ad, by its beginning: the ports or the food at its end are an extra, not what it is about
        { id = "enchanter opens", first = true, words = { "enchanting", "enchanter", "300 enchanting", "300 enchanter", "lfw enchanting", "free enchanting" } },
        -- gold of this game for gold of another
        { id = "gold swap", words = { "forever gold", "my gold here", "gold for retail", "retail gold", "gold for era", "era gold" } },
        { id = "dungeon", words = { "rfc", "wc", "vc", "deadmines", "sfk", "bfd", "stocks", "stockades", "gnomer", "gnomeregan", "rfk", "rfd", "sm", "cath",
            "ulda", "uldaman", "zf", "mara", "maraudon", "st", "sunken temple", "sungken temple", "brd", "lbrs", "ubrs", "brs", "strat",
            "stratholme", "scholo", "scholomance", "dm", "dme", "dmw", "dmn", "dire maul", "hall of thanes", "halls of thanes" } },
        { id = "raid", words = { "ony", "onyxia", "mc", "molten core", "bwl", "zg", "aq20", "aq40", "naxx", "hyjal", "barrow", "barrows", "barow",
            "borrow deeps", "bd", "10man", "20man", "40man" } },
        { id = "battleground", words = { "wsg", "warsong", "ab", "arathi basin", "av", "alterac valley", "premade", "premades", "pre made" } },
        -- what a raid or battleground group says beside "lf" and its kin
        { id = "group words", words = { "need tank", "need a tank", "need heal", "need heals", "need healer", "need a healer", "need healers", "need dps",
            "need ranged", "need 1", "need 2", "need 3", "need one more", "need all", "healers needed", "healer needed", "heals needed", "dps needed", "tank needed",
            "keen to", "keen for", "wanna do", "wanna run", "anyone for", "anyone up for", "any group", "any groups", "any pug", "any pugs", "any premade",
            "any premades", "running tonight", "reserved", "ms os", "sign up", "forming", "for inv", "any pvp premade",
            "any pvp premades" } },
        { id = "city", words = { "stormwind", "sw", "ironforge", "iron forge", "darnassus", "darn", "darna", "orgrimmar", "ogrimmar", "org", "undercity",
            "uc", "thunder bluff", "tb", "dalaran", "dala" } },
        { id = "place", words = { "tanaris", "tannaris", "tann", "gadgetzan", "gatgetzan", "gadget", "winterspring", "wintersping", "everlook",
            "eastern plaguelands", "eastern plagues", "epl", "western plaguelands", "western plagues", "wpl", "lights hope", "light s hope",
            "chillwind", "hyjal", "silithus", "cenarion hold", "feralas", "feathermoon", "felwood", "moonglade", "azshara", "ungoro", "un goro",
            "burning steppes", "searing gorge", "kargath", "blasted lands", "swamp of sorrows", "stonard", "stranglethorn", "stv", "booty bay", "bb",
            "theramore", "dustwallow", "desolace", "stonetalon", "thousand needles", "southshore", "hillsbrad", "menethil", "wetlands",
            "arathi highlands", "hinterlands", "badlands", "duskwood", "redridge", "westfall", "darkshore", "ashenvale", "barrens", "ratchet",
            "crossroads", "lordaeron", "sleeping bag" } },
    },
    rules = {
        { id = "summons", name = L["Summons for sale or wanted"], when = '{summon} + selling / buying / {trade phrases} / {looking} / {calls} / {place} / {city} / "any summon" / "any summons" / "doing summons" -{group calls} -"can summon" -"can you summon" -"else s" -elses -{talk} -{talk opens}', tags = { "summons" } },
        { id = "summons_wts", name = L["Summons, with WTS or WTB"], when = "{summon} / sum / sums + {trade words}", tags = { "summons" } },
        { id = "summons_priced", name = L["Summons, in plain words with a price"], when = "{summon} / sum / sums + {trade phrases} + {price} -{price talk} -{talk opens}", tags = { "summons" } },
        -- "sum" is slang for some as well, so it needs a place and somebody who asks or answers
        { id = "summons_sum", name = L["Summons, written sum"], when = 'sum / sums + {place} / {city} + selling / buying / {trade phrases} / {looking} / inv / invite / pst -{group calls} -{role} -people -"sum of" -"sum up" -{talk} -{talk opens}', tags = { "summons" } },
        -- what only an ad says, so whatever else is in it does not matter
        { id = "summons_open", name = L["Summons you can take now"], when = '{summon} + {place} / {city} + "available now" / "inv for summon" / "inv for summons" -{group calls}', tags = { "summons" } },
        { id = "summons_tour", name = L["Sleeping bag tours"], when = "{bag tour} + selling / buying / {trade phrases} / {looking} / {calls} -{group calls} -{talk} -{talk opens}", tags = { "summons" } },
        { id = "summons_tour_wts", name = L["Sleeping bag tours, with WTS or WTB"], when = "{bag tour} + {trade words}", tags = { "summons" } },
        { id = "portals", name = L["Mage portals"], when = '{portal} + selling / buying / {trade phrases} / {looking} / {calls} / {place} / {city} / "any port" / "any ports" / "any portal" / "any portals" / "every city" / "all cities" / "all major cities" / "any city" -{group calls} -{service goods} -{enchanter opens} -"port to you" -{talk} -{talk opens}', tags = { "portals" } },
        { id = "portals_wts", name = L["Portals, with WTS or WTB"], when = "{portal} + {trade words} -{service goods}", tags = { "portals" } },
        { id = "portals_priced", name = L["Portals, in plain words with a price"], when = "{portal} + {trade phrases} + {price} -{service goods} -{price talk} -{talk opens}", tags = { "portals" } },
        { id = "food", name = L["Food and water"], when = "{food} + selling / buying / {trade phrases} / {looking} / {calls} / mage / sharing -breathing -walking -{enchanter opens} -{talk} -{talk opens}", tags = { "food" } },
        { id = "food_wts", name = L["Food and water, with WTS or WTB"], when = "{food} + {trade words} -{service goods}", tags = { "food" } },
        { id = "food_priced", name = L["Food and water, in plain words with a price"], when = "{food} + {trade phrases} + {price} -{service goods} -{price talk} -{talk opens}", tags = { "food" } },
        { id = "food_mage", name = L["Water from a mage with more to give"], when = "water / waters + mage / {portal} + {selling} / {buying} / {looking} / {calls} -breathing -walking -{enchanter opens} -{talk} -{talk opens}", tags = { "food" } },
        { id = "lockboxes", name = L["Lockboxes opened"], when = '{lockbox} + open / opens / opening / unlock / unlocks / unlocking / pick / picks / picking / service / "any lockpick" / "any lockpicker" / "any lockpickers" / "can someone" / "can anyone" / {selling} / {buying} / {looking} / {calls} -found -rogues -{talk} -{talk opens}', tags = { "lockboxes" } },
        { id = "lockboxes_free", name = L["Lockboxes opened for free"], when = '{lockbox} + "free opening" / "free unlocking" / "free lockpicking" / "opening for free"', tags = { "lockboxes" } },
        -- goods leave out {whose mats}, so what is made for somebody and opens with "wts" or "wtb" has a rule here
        { id = "crafting_mats_wts", name = L["Something made for you, with WTS or WTB"], when = "{whose mats} + {trade words} -{craft goods} -{enchanting} -{enchants} -{enchant short} -{summon} -{bag tour} -{portal} -{food} -{boost}", tags = { "crafting" } },
        { id = "goods", name = L["Things for sale or wanted"], when = "{trade words} -{summon} -{bag tour} -{whose mats} -sum -sums -{portal} -{food} -{enchanting} -{enchants} -{profession} -{boost} -{gold swap}", tags = { "goods" } },
        { id = "goods_spoken", name = L["Things for sale, in plain words"], when = 'selling / buying -{summon} -{bag tour} -sum -sums -{portal} -{food} -{enchanting} -{enchants} -{profession} -{boost} -gold -prices -low -high -everything -"a kiss" -"years kiss" -"year s kiss" -"year kiss" -{talk} -{talk opens}', tags = { "goods" } },
        { id = "goods_phrases", name = L["Things you want to buy or sell, in plain words"], when = '{opens with} / "looking to buy" / "looking to sell" / "for sale" -{summon} -{bag tour} -sum -sums -{portal} -{food} -{enchanting} -{enchants} -{profession} -{boost} -"to buy a" -"to buy an" -"to sell a" -"to sell an" -"to sell the" -{talk} -{talk opens}', tags = { "goods" } },
        -- "I want to buy sample ore, 5g each": a price makes an ad of what is talk without one.
        { id = "goods_priced", name = L["Things for sale, in plain words with a price"], when = "{trade phrases} + {price} -{summon} -{bag tour} -sum -sums -{portal} -{food} -{enchanting} -{enchants} -{profession} -{boost} -{price talk} -{talk opens}", tags = { "goods" } },
        { id = "goods_service", name = L["Runes and potions with a service's name"], when = "{service goods} + {trade words}", tags = { "goods" } },
        { id = "goods_service_spoken", name = L["Runes and potions, in plain words"], when = "{service goods} + selling / buying / {trade phrases} -{talk} -{talk opens}", tags = { "goods" } },
        { id = "goods_service_priced", name = L["Runes and potions, with a price"], when = "{service goods} + selling / buying / {trade phrases} + {price} -{price talk} -{talk opens}", tags = { "goods" } },
        { id = "groups", name = L["Dungeon groups"], when = "{looking} + {dungeon} -{selling} -{recruit} -{portal} -{enchanting} -{profession} -{talk} -{talk opens}", tags = { "groups" } },
        { id = "group_calls", name = L["Any group looking for people"], when = "lfm / lf1m / lf2m / lf3m / lf4m / lf5m / lf1 / lf2 / lf3 / lf4 -{selling} -{recruit} -spam -tool -channel", tags = { "groups" } },
        -- these stand in plain talk too
        { id = "group_lfg", name = L["Players looking for any group"], when = 'lfg / "lf more" / "looking for more" -{selling} -{recruit} -spam -tool -channel -{talk} -{talk opens}', tags = { "groups" } },
        { id = "group_raids", name = L["Raid and battleground groups"], when = '{raid} / {battleground} + {looking} / {group words} -{selling} -{buying} -{recruit} -{summon} -sum -sums -{portal} -{enchanting} -layer -buff -{talk} -{talk opens}', tags = { "groups" } },
        { id = "group_roles", name = L["Tanks, healers and damage wanted"], when = '{role} + lf / {group calls} / "looking for tank" / "looking for a tank" / "looking for tanks" / "looking for healer" / "looking for a healer" / "looking for healers" / "looking for dps" / "looking for one more" -{selling} -{buying} -{recruit} -{enchanting} -{profession} -{talk} -{talk opens}', tags = { "groups" } },
    },
}
