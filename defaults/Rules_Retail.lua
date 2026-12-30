local _, NS = ...
-- defaults/Rules_Retail.lua — what ships on Retail only (clients-§5: one list per client, picked once by
-- modules/Rules.lua). PLACEHOLDERS, with made-up words, until they come from a Retail chat log (CS-LOGS). The shape and the
-- rule about ids: defaults/Rules_Shared.lua.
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
        { id = "keystone", words = { "keystone", "key", "keys", "mythic plus", "mplus" } },
        { id = "raid", words = { "raid", "normal raid", "heroic raid", "delve", "delves" } },
        { id = "dungeon", words = { "dungeon", "dungeons", "heroic dungeon", "timewalking" } },
        { id = "city", words = { "stormwind", "sw", "orgrimmar", "org", "dornogal", "silvermoon" } },
    },
    rules = {
        { id = "goods", name = L["Things for sale or wanted"], when = "{selling} / {buying} -{boost}", tags = { "goods" } },
        { id = "groups", name = L["Dungeon groups"], when = "{looking} + {dungeon} -{selling}", tags = { "groups" } },
        { id = "orders", name = L["Crafting orders wanted or taken"], when = '"crafting order" / "crafting orders" / "work order"', tags = { "orders" } },
        { id = "mythic", name = L["Mythic+ groups and runs"], when = "{keystone} + {looking} / {selling}", tags = { "mythic" } },
        { id = "raids", name = L["Raid and delve groups and runs"], when = "{raid} + {looking} / {selling}", tags = { "raids" } },
    },
}
