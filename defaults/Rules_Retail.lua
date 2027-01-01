local _, NS = ...
-- defaults/Rules_Retail.lua — what ships on Retail only (clients-§5: one list per client, picked once by
-- modules/Rules.lua). The runs for sale and the crafters wanted come from a small Retail chat log. That log had next to no groups, orders or goods.
-- The group rules and "my mats" are those of WoW Forever, with Retail's words; the words for the rest are common ones, not counted ones. The shape and the rule about ids: defaults/Rules_Shared.lua.
local L = NS.L
local ICON = "Interface\\Icons\\"

NS.SHIPPED = NS.SHIPPED or {}
NS.SHIPPED.retail = {
    tags = {
        { id = "orders", name = L["Crafting orders"], color = "c7a06a", icon = ICON .. "INV_Hammer_05", order = 70, chat = "hide" },
        { id = "mythic", name = L["Mythic+"], color = "6cc5ff", icon = ICON .. "INV_Relics_Hourglass", order = 110, chat = "once" },
        { id = "raids", name = L["Raids & delves"], color = "b48cff", icon = ICON .. "Achievement_Boss_Ragnaros", order = 120, chat = "once" },
    },
    lists = {
        { id = "keystone", words = { "keystone", "keystones", "key", "keys", "mythic plus", "mplus" } },
        { id = "raid", words = { "raid", "normal raid", "heroic raid", "saved heroic", "delve", "delves" } },
        { id = "raid runs", words = { "normal raid", "heroic raid", "raid run", "raid runs", "delve run", "delve runs" } },
        -- whom or what a group asks for: "looking for" stands in plain talk too, and needs one of these
        { id = "company", words = { "group", "groups", "party", "people", "players", "more", "tank", "tanks", "healer", "healers",
            "heal", "heals", "dps" } },
        -- how sellers of raid runs write, also those who never say "wts"
        { id = "raid sales", words = { "saved heroic", "pay in raid", "trade in raid", "loot trade" } },
        -- what sellers of Mythic+ and leveling runs name. "timed", "keystone" and "mythic plus" alone also stand in ads for goods
        { id = "runs", words = { "mythic run", "mythic runs", "mythic plus run", "mythic plus runs", "wts mythic plus", "wtb mythic plus", "selling mythic plus", "buying mythic plus", "mythic m",
            "keystones for", "wts keystone", "wts keystones", "wtb keystone", "wtb keystones", "ksm", "ksh", "ksl", "timed run", "timed runs", "timed key",
            "timed keys", "armor stack", "armor stacking", "afk leveling", "key run", "key runs",
            -- Mythic 0 under its short names. "m0" alone also says where an item drops
            "m0s", "m0 s", "m0 run", "m0 runs", "m 0 run", "m 0 runs", "myth 0", "mythic 0", "mythic zero", "specific key", "specific keys" } },
        { id = "dungeon", words = { "dungeon", "dungeons", "heroic dungeon", "timewalking" } },
        -- with "lf" or a group call only, since most of these stand in plain talk
        { id = "battleground", words = { "rbg", "rbgs", "bg", "bgs", "battleground", "battlegrounds", "epic bg", "epic bgs", "blitz", "arena", "arenas", "2s", "3s", "2v2", "3v3",
            "skirmish", "skirmishes", "premade", "premades", "wsg" } },
        -- crafts that WoW Forever does not have
        { id = "retail craft", words = { "jewelcrafting", "jewelcrafter", "jewelcrafters", "jc", "inscription", "scribe", "scribes" } },
        { id = "city", words = { "stormwind", "sw", "orgrimmar", "org", "dornogal", "silvermoon" } },
    },
    rules = {
        { id = "goods", name = L["Things for sale or wanted"], when = '{trade words} -{whose mats} -{enchanting} -{enchants} -{profession} -{retail craft} -{boost} -{runs} -{raid runs} -"saved heroic"', tags = { "goods" } },
        { id = "goods_spoken", name = L["Things for sale, in plain words"], when = 'selling / buying -{enchanting} -{enchants} -{profession} -{retail craft} -{boost} -{runs} -{raid runs} -"saved heroic" -"are you" -"done selling" -"done buying" -{talk} -{talk opens}', tags = { "goods" } },
        { id = "goods_phrases", name = L["Things you want to buy or sell, in plain words"], when = '{opens with} / "looking to buy" / "looking to sell" / "for sale" -{enchanting} -{enchants} -{profession} -{retail craft} -{boost} -{runs} -{raid runs} -"saved heroic" -"to buy a" -"to buy an" -"to sell a" -"to sell an" -"to sell the" -{talk} -{talk opens}', tags = { "goods" } },
        -- "I want to buy sample ore, 5g each": a price makes an ad of what is talk without one.
        { id = "goods_priced", name = L["Things for sale, in plain words with a price"], when = '{trade phrases} + {price} -{enchanting} -{enchants} -{profession} -{retail craft} -{boost} -{runs} -{raid runs} -"saved heroic" -{price talk} -{talk opens}', tags = { "goods" } },
        -- "lf" and "lfm" are an ad whatever else is said; "looking for" is plain talk as well
        { id = "groups", name = L["Dungeon groups"], when = "{dungeon} + lf / {group calls} -{selling} -{recruit}", tags = { "groups" } },
        { id = "groups_spoken", name = L["Dungeon groups, in plain words"], when = '{dungeon} + "looking for" + {company} / {class} -{selling} -{recruit} -guild -guilds -{talk} -{talk opens}', tags = { "groups" } },
        -- as on WoW Forever, but a group for a key or a raid has a tag of its own here
        { id = "group_calls", name = L["Any group looking for people"], when = "lfm / lf1m / lf2m / lf3m / lf4m / lf5m / lf1 / lf2 / lf3 / lf4 -{selling} -{recruit} -{keystone} -{raid} -spam -tool -channel", tags = { "groups" } },
        { id = "group_lfg", name = L["Players looking for any group"], when = 'lfg / "lf more" / "looking for more" -{selling} -{recruit} -guild -guilds -{keystone} -{raid} -spam -tool -channel -{talk} -{talk opens}', tags = { "groups" } },
        { id = "group_roles", name = L["Tanks, healers and damage wanted"], when = '{role} + lf / {group calls} / "looking for tank" / "looking for a tank" / "looking for tanks" / "looking for healer" / "looking for a healer" / "looking for healers" / "looking for dps" / "looking for one more" -{selling} -{buying} -{recruit} -guild -guilds -raiders -"raid team" -{keystone} -{raid} -{enchanting} -{profession} -{retail craft} -{talk} -{talk opens}', tags = { "groups" } },
        { id = "group_pvp", name = L["Battleground and arena groups"], when = '{battleground} + lf / {group calls} -{selling} -{buying} -{recruit} -guild -guilds -{talk} -{talk opens}', tags = { "groups" } },
        { id = "orders", name = L["Crafting orders wanted or taken"], when = '"crafting order" / "crafting orders" / "work order" / "work orders" -{talk} -{talk opens}', tags = { "orders" } },
        { id = "mythic", name = L["Mythic+ groups"], when = '{keystone} + lf / {group calls} -{selling} -{recruit} -guild -guilds -raiders -"raid team"', tags = { "mythic" } },
        { id = "mythic_spoken", name = L["Mythic+ groups, in plain words"], when = '{keystone} + "looking for" + {company} / {class} -{selling} -{recruit} -guild -guilds -raiders -"raid team" -{talk} -{talk opens}', tags = { "mythic" } },
        { id = "raids", name = L["Raid and delve groups"], when = '{raid} + lf / {group calls} -{selling} -{recruit} -guild -guilds -raiders -"raid team"', tags = { "raids" } },
        { id = "raids_spoken", name = L["Raid and delve groups, in plain words"], when = '{raid} + "looking for" + {company} / {class} -{selling} -{recruit} -guild -guilds -raiders -"raid team" -{talk} -{talk opens}', tags = { "raids" } },
        -- Neither takes a guild that recruits for its raids: that is Recruiting, which is hidden.
        -- A run that is sold is a boost alone. Groups show once and boosts are hidden, and of a row's tags the one that shows more wins.
        { id = "raid_sales", name = L["Raid runs for sale"], when = '{raid sales} + selling / buying / {trade phrases} / offers / "gold only" -{group calls} -{talk} -{talk opens}', tags = { "boosts" } },
        { id = "raid_runs", name = L["Raid runs for sale, in plain words"], when = "{raid runs} + selling / buying / {trade phrases} -{group calls} -{talk} -{talk opens}", tags = { "boosts" } },
        { id = "raid_sales_wts", name = L["Raid runs, with WTS or WTB"], when = "{raid sales} / {raid runs} + {trade words}", tags = { "boosts" } },
        -- goods leave these out, so both the plain words and the opening words have a rule
        { id = "runs", name = L["Mythic+ and leveling runs"], when = "{runs} + selling / buying / {trade phrases} -{talk} -{talk opens}", tags = { "boosts" } },
        { id = "runs_wts", name = L["Mythic+ and leveling runs, with WTS or WTB"], when = "{runs} + {trade words}", tags = { "boosts" } },
        { id = "runs_priced", name = L["Runs for sale, in plain words with a price"], when = "{runs} / {raid runs} / {raid sales} + {trade phrases} + {price} -{group calls} -{price talk} -{talk opens}", tags = { "boosts" } },
        -- goods leave out {whose mats} and the crafts, so what is made for somebody and opens with "wts" or "wtb" has a rule here
        { id = "crafting_mats_wts", name = L["Something made for you, with WTS or WTB"], when = "{whose mats} + {trade words} -{craft goods} -{enchanting} -{enchants} -{enchant short} -{boost} -{runs} -{raid runs}", tags = { "crafting" } },
        { id = "crafting_retail", name = L["Jewelcrafting and inscription"], when = "{retail craft} + selling / buying / {trade phrases} / {looking} / lfw / {mats} / {craft calls} -{craft goods} -{talk} -{talk opens}", tags = { "crafting" } },
        { id = "crafting_retail_wts", name = L["Jewelcrafting and inscription, with WTS or WTB"], when = "{retail craft} + {trade words} -{craft goods}", tags = { "crafting" } },
        { id = "crafting_retail_priced", name = L["Jewelcrafting and inscription, in plain words with a price"], when = "{retail craft} + {trade phrases} + {price} -{craft goods} -{price talk} -{talk opens}", tags = { "crafting" } },
        { id = "crafting_lfc", name = L["LFC, a crafter wanted"], when = 'lfc / lfrc -won -win -wins -lost -match -game -watching -fan -fans -{talk} -{talk opens}', tags = { "crafting" } },
        { id = "crafting_recraft", name = L["Something made anew"], when = 'recraft / "re craft" + {looking} / "can help" / "someone recraft" / "anyone recraft" / "someone re craft" / "anyone re craft" -{talk} -{talk opens}', tags = { "crafting" } },
    },
}
