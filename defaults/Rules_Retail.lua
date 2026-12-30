local _, NS = ...
-- defaults/Rules_Retail.lua — what ships on Retail only (clients-§5: one list per client, picked once by
-- modules/Rules.lua). The runs for sale and the crafters wanted come from a small Retail chat log. That log had next to no groups, orders or goods,
-- so the words for those are common ones, not counted ones. The shape and the rule about ids: defaults/Rules_Shared.lua.
local L = NS.L
local ICON = "Interface\\Icons\\"
local priced = NS.SHIPPED.priced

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
        { id = "runs", words = { "mythic runs", "mythic plus runs", "wts mythic plus", "wtb mythic plus", "selling mythic plus", "buying mythic plus", "mythic m",
            "keystones for", "wts keystone", "wts keystones", "wtb keystone", "wtb keystones", "ksm", "ksh", "ksl", "timed run", "timed runs", "timed key",
            "timed keys", "armor stack", "afk leveling", "key run", "key runs" } },
        { id = "dungeon", words = { "dungeon", "dungeons", "heroic dungeon", "timewalking" } },
        { id = "city", words = { "stormwind", "sw", "orgrimmar", "org", "dornogal", "silvermoon" } },
    },
    rules = {
        { id = "goods", name = L["Things for sale or wanted"], when = '{trade words} -{boost} -{runs} -{raid runs} -"saved heroic"', tags = { "goods" } },
        { id = "goods_spoken", name = L["Things for sale, in plain words"], when = 'selling / buying -{boost} -{runs} -{raid runs} -"saved heroic" -"are you" -"done selling" -"done buying" -{talk}', tags = { "goods" } },
        { id = "goods_phrases", name = L["Things you want to buy or sell, in plain words"], regex = [[^((hi|hey|hello|still|also|anyone|anybody) )*(want to buy|want to sell)\b|\b(looking to buy|looking to sell|for sale)\b]],
            when = '-{boost} -{runs} -{raid runs} -"saved heroic" -"to buy a" -"to buy an" -"to sell a" -"to sell an" -"to sell the" -{talk}', tags = { "goods" } },
        -- "I want to buy sample ore, 5g each": a price makes an ad of what is talk without one.
        { id = "goods_priced", name = L["Things for sale, in plain words with a price"], regex = [[\b(want to buy|want to sell|looking to buy|looking to sell)\b.*\b\d+\.?\d* ?(g|k|gold)\b|\bfor sale (at |only |for |just )?\d+\.?\d* ?(g|k|gold)\b]],
            when = '-{boost} -{runs} -{raid runs} -"saved heroic" -{price talk}', tags = { "goods" } },
        -- "lf" and "lfm" are an ad whatever else is said; "looking for" is plain talk as well
        { id = "groups", name = L["Dungeon groups"], when = "{dungeon} + lf / {group calls} -{selling}", tags = { "groups" } },
        { id = "groups_spoken", name = L["Dungeon groups, in plain words"], when = '{dungeon} + "looking for" + {company} / {class} -{selling} -{talk}', tags = { "groups" } },
        { id = "orders", name = L["Crafting orders wanted or taken"], when = '"crafting order" / "crafting orders" / "work order" / "work orders" -{talk}', tags = { "orders" } },
        { id = "mythic", name = L["Mythic+ groups"], when = '{keystone} + lf / {group calls} -{selling} -{recruit} -guild -guilds -raiders -"raid team"', tags = { "mythic" } },
        { id = "mythic_spoken", name = L["Mythic+ groups, in plain words"], when = '{keystone} + "looking for" + {company} / {class} -{selling} -{recruit} -guild -guilds -raiders -"raid team" -{talk}', tags = { "mythic" } },
        { id = "raids", name = L["Raid and delve groups"], when = '{raid} + lf / {group calls} -{selling} -{recruit} -guild -guilds -raiders -"raid team"', tags = { "raids" } },
        { id = "raids_spoken", name = L["Raid and delve groups, in plain words"], when = '{raid} + "looking for" + {company} / {class} -{selling} -{recruit} -guild -guilds -raiders -"raid team" -{talk}', tags = { "raids" } },
        -- Neither takes a guild that recruits for its raids: that is Recruiting, which is hidden.
        -- A run that is sold is a boost alone. Groups show once and boosts are hidden, and of a row's tags the one that shows more wins.
        { id = "raid_sales", name = L["Raid runs for sale"], when = '{raid sales} + selling / buying / {trade phrases} / offers / "gold only" -{group calls} -{talk}', tags = { "boosts" } },
        { id = "raid_runs", name = L["Raid runs for sale, in plain words"], when = "{raid runs} + selling / buying / {trade phrases} -{group calls} -{talk}", tags = { "boosts" } },
        { id = "raid_sales_wts", name = L["Raid runs, with WTS or WTB"], when = "{raid sales} / {raid runs} + {trade words}", tags = { "boosts" } },
        -- goods leave these out, so both the plain words and the opening words have a rule
        { id = "runs", name = L["Mythic+ and leveling runs"], when = "{runs} + selling / buying / {trade phrases} -{talk}", tags = { "boosts" } },
        { id = "runs_wts", name = L["Mythic+ and leveling runs, with WTS or WTB"], when = "{runs} + {trade words}", tags = { "boosts" } },
        { id = "runs_priced", name = L["Runs for sale, in plain words with a price"],
            regex = priced("ksm|ksh|ksl|mythic( plus)? runs?|timed (runs?|keys?)|key runs?|(normal|heroic) raid|raid runs?|delve runs?|saved heroic|armor stack|afk leveling"),
            when = "-{group calls} -{price talk}", tags = { "boosts" } },
        { id = "crafting_lfc", name = L["LFC, a crafter wanted"], when = 'lfc / lfrc -won -win -wins -lost -match -game -watching -fan -fans -{talk}', tags = { "crafting" } },
        { id = "crafting_recraft", name = L["Something made anew"], when = 'recraft / "re craft" + {looking} / "can help" / "someone recraft" / "anyone recraft" / "someone re craft" / "anyone re craft" -{talk}', tags = { "crafting" } },
    },
}
