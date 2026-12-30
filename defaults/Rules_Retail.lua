local _, NS = ...
-- defaults/Rules_Retail.lua — what ships on Retail only (clients-§5: one list per client, picked once by
-- modules/Rules.lua). The runs for sale and the crafters wanted come from a small Retail chat log; the rest are PLACEHOLDERS, with made-up words
-- (CS-LOGS). The shape and the rule about ids: defaults/Rules_Shared.lua.
local L = NS.L
local ICON = "Interface\\Icons\\"

NS.SHIPPED = NS.SHIPPED or {}
NS.SHIPPED.retail = {
    tags = {
        { id = "orders", name = L["Crafting orders"], color = "c7a06a", icon = ICON .. "INV_Hammer_05", order = 70, chat = "hide" },
        { id = "mythic", name = L["Mythic+"], color = "6cc5ff", icon = ICON .. "INV_Relics_Hourglass", order = 110, chat = "hide" },
        { id = "raids", name = L["Raids & delves"], color = "b48cff", icon = ICON .. "Achievement_Boss_Ragnaros", order = 120, chat = "hide" },
    },
    lists = {
        { id = "keystone", words = { "keystone", "keystones", "key", "keys", "mythic plus", "mplus" } },
        { id = "raid", words = { "raid", "normal raid", "heroic raid", "saved heroic", "delve", "delves" } },
        -- how sellers of raid runs write, also those who never say "wts"
        { id = "raid sales", words = { "saved heroic", "pay in raid", "trade in raid", "full prio", "loot trade" } },
        -- what sellers of Mythic+ and leveling runs name. "afk" and "leveling" alone also stand in other ads
        { id = "runs", words = { "mythic runs", "mythic plus", "keystone", "keystones", "ksm", "ksh", "ksl", "timed", "armor stack", "afk leveling" } },
        { id = "dungeon", words = { "dungeon", "dungeons", "heroic dungeon", "timewalking" } },
        { id = "city", words = { "stormwind", "sw", "orgrimmar", "org", "dornogal", "silvermoon" } },
    },
    rules = {
        { id = "goods", name = L["Things for sale or wanted"], when = '{selling} / {buying} -{boost} -{runs} -"saved heroic"', tags = { "goods" } },
        { id = "groups", name = L["Dungeon groups"], when = "{looking} + {dungeon} -{selling}", tags = { "groups" } },
        { id = "orders", name = L["Crafting orders wanted or taken"], when = '"crafting order" / "crafting orders" / "work order"', tags = { "orders" } },
        { id = "mythic", name = L["Mythic+ groups and runs"], when = "{keystone} + {looking} / {selling} -{talk}", tags = { "mythic" } },
        { id = "raids", name = L["Raid and delve groups and runs"], when = "{raid} + {looking} / {selling} / {buying}", tags = { "raids" } },
        -- a raid that is sold is a boost as well
        { id = "raid_sales", name = L["Raid runs for sale"], when = '{raid sales} + selling / buying / offers / "gold only" -{talk}', tags = { "raids", "boosts" } },
        { id = "raid_sales_wts", name = L["Raid runs, with WTS or WTB"], when = "{raid sales} + {trade words}", tags = { "raids", "boosts" } },
        -- goods leave these out, so both the plain words and the opening words have a rule
        { id = "runs", name = L["Mythic+ and leveling runs"], when = "{runs} + selling / buying -{talk}", tags = { "boosts" } },
        { id = "runs_wts", name = L["Mythic+ and leveling runs, with WTS or WTB"], when = "{runs} + {trade words}", tags = { "boosts" } },
        { id = "crafting_lfc", name = L["LFC, a crafter wanted"], when = "lfc / lfrc -{talk}", tags = { "crafting" } },
        { id = "crafting_recraft", name = L["Something made anew"], when = 'recraft / "re craft" + {looking} / "can help" / "can someone" / "can anyone" -{talk}', tags = { "crafting" } },
    },
}
