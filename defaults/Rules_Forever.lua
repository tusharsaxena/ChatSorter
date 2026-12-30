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
        { id = "summon", words = { "summon", "summons", "summom", "summoms", "sumon", "sumons", "summnon", "sommon", "sommons", "summ", "summs", "sum", "sums" } },
        { id = "portal", words = { "portal", "portals", "port", "ports" } },
        { id = "food", words = { "mage water", "magewater", "mage food", "55 water", "55water", "lvl water", "level water", "conjured", "free water",
            "free food", "water food", "food water", "water and food", "food and water", "wts water", "wtb water", "lf water", "wts food", "wtb food",
            "lf food" } },
        { id = "lockbox", words = { "lockbox", "lockboxes", "lock box", "lock boxes", "locksmith", "lockpick", "lockpicker", "lockpickers",
            "lockpicking", "pick lock", "pick locks" } },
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
            "any premades", "running tonight", "reserved", "ms os", "sign up" } },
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
        { id = "summons", name = L["Summons for sale or wanted"], when = '{summon} + {selling} / {buying} / {looking} / {calls} / {place} / {city} / "any summon" / "any summons" / "doing summons" -{group calls} -"can summon" -"can you summon" -"sum of" -"sum up" -"else s" -elses -{talk}', tags = { "summons" } },
        { id = "portals", name = L["Mage portals"], when = '{portal} + {selling} / {buying} / {looking} / {calls} / {place} / {city} / "any port" / "any ports" / "any portal" / "any portals" / "every city" / "all cities" / "all major cities" / "any city" -{group calls} -{talk}', tags = { "portals" } },
        { id = "food", name = L["Food and water"], when = "{food} + {selling} / {buying} / {looking} / {calls} / mage / sharing -breathing -walking -{talk}", tags = { "food" } },
        { id = "food_mage", name = L["Water from a mage with more to give"], when = "water / waters + mage / {portal} + {selling} / {buying} / {looking} / {calls} -breathing -walking -{talk}", tags = { "food" } },
        { id = "lockboxes", name = L["Lockboxes opened"], when = '{lockbox} + open / opens / opening / unlock / unlocks / unlocking / pick / picks / picking / service / "any lockpick" / "any lockpicker" / "any lockpickers" / "can someone" / "can anyone" / {selling} / {buying} / {looking} / {calls} -found -rogues -{talk}', tags = { "lockboxes" } },
        { id = "goods", name = L["Things for sale or wanted"], when = 'wts / wtb / wtt / "for sale" / "want to sell" / "want to buy" / "looking to sell" / "looking to buy" -{summon} -{portal} -{food} -{enchanting} -{enchants} -{profession} -{boost}', tags = { "goods" } },
        { id = "goods_spoken", name = L["Things for sale, in plain words"], when = "selling / buying -{summon} -{portal} -{food} -{enchanting} -{enchants} -{profession} -{boost} -gold -prices -low -high -everything -{talk}", tags = { "goods" } },
        { id = "goods_craft", name = L["Patterns, recipes and materials"], when = "{craft goods} + {selling} / {buying}", tags = { "goods" } },
        { id = "groups", name = L["Dungeon groups"], when = "{looking} + {dungeon} -{selling} -{recruit} -{portal} -{enchanting} -{profession} -{talk}", tags = { "groups" } },
        { id = "group_calls", name = L["Any group looking for people"], when = "{group calls} -{selling} -{recruit} -spam -tool -channel -{talk}", tags = { "groups" } },
        { id = "group_raids", name = L["Raid and battleground groups"], when = '{raid} / {battleground} + {looking} / {group words} -{selling} -{buying} -{recruit} -{summon} -{portal} -{enchanting} -layer -buff -{talk}', tags = { "groups" } },
        { id = "group_roles", name = L["Tanks, healers and damage wanted"], when = '{role} + lf / {group calls} / "looking for tank" / "looking for a tank" / "looking for tanks" / "looking for healer" / "looking for a healer" / "looking for healers" / "looking for dps" / "looking for one more" -{selling} -{buying} -{recruit} -{enchanting} -{profession} -{talk}', tags = { "groups" } },
    },
}
