local _, NS = ...
-- defaults/Rules_Forever.lua — what ships on WoW Forever only (clients-§5: one list per client, picked once by
-- modules/Rules.lua). PLACEHOLDERS, and the shape and the rule about ids: defaults/Rules_Shared.lua.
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
        { id = "summon", words = { "summon", "summons", "summom", "sum" } },
        { id = "portal", words = { "portal", "portals", "port", "ports" } },
        { id = "food", words = { "water", "food" } },
        { id = "lockbox", words = { "lockbox", "lockboxes", "lock box", "lock boxes" } },
        { id = "dungeon", words = { "brd", "sm", "strat", "scholo", "ubrs", "lbrs", "dire maul" } },
        { id = "city", words = { "stormwind", "sw", "ironforge", "if", "darnassus", "darn", "orgrimmar", "org", "undercity", "uc",
            "thunder bluff", "tb" } },
    },
    rules = {
        { id = "summons", name = L["Summons for sale or wanted"], when = '{summon} + {selling} / {buying} / lf / "looking for" / cheap', tags = { "summons" } },
        { id = "portals", name = L["Mage portals"], when = "{portal} -lfm -lfg", tags = { "portals" } },
        { id = "food", name = L["Food and water"], when = "{food} + mage / {selling} / {buying}", tags = { "food" } },
        { id = "lockboxes", name = L["Lockboxes opened"], when = "{lockbox}", tags = { "lockboxes" } },
    },
}
