local _, NS = ...
-- defaults/Rules_Shared.lua — the tags, lists and rules that ship on both clients. PLACEHOLDERS for now: the words
-- are made up until the real ones come from chat logs (CS-LOGS).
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
        -- filled by what other addons print, so no rule gives it
        { id = "addons", name = L["Addons"], color = "a9b4c2", icon = ICON .. "INV_Misc_Note_01", order = 160, chat = "hide" },
    },
    lists = {
        -- the opening words of the two sides of an ad, which modules/Side.lua reads; what follows "lf" it knows itself
        { id = "offers", words = { "wts", "selling", "for sale", "want to sell", "looking to sell", "lfw", "lfm", "recruiting", "recruits" } },
        { id = "wanted", words = { "wtb", "buying", "want to buy", "looking to buy", "lfg" } },
        { id = "selling", words = { "wts", "selling", "for sale" } },
        { id = "buying", words = { "wtb", "buying" } },
        { id = "looking", words = { "lf", "lfm", "lfg", "lf1m", "lf2m", "lf3m", "looking for" } },
        { id = "class", words = { "warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid" } },
        { id = "profession", words = { "alchemist", "alchemy", "blacksmith", "blacksmithing", "engineer", "engineering",
            "leatherworker", "leatherworking", "tailor", "tailoring" } },
    },
    rules = {
        { id = "enchanting", name = L["Enchanting offered or wanted"], when = "enchanter / enchanting / enchant / enchants", tags = { "enchanting" } },
        { id = "crafting", name = L["Crafting offered or wanted"], when = '{profession} + {selling} / lf / lfw / "looking for" / "your mats"', tags = { "crafting" } },
        { id = "goods", name = L["Things for sale or wanted"], when = "{selling} / {buying}", tags = { "goods" } },
        { id = "groups", name = L["Dungeon groups"], when = "{looking} + {dungeon} -{selling}", tags = { "groups" } },
        { id = "recruiting", name = L["Guilds and players looking for one"], when = "recruiting / recruits / {looking} + guild / raiders / members", tags = { "recruiting" } },
        { id = "boosts", name = L["Boosts for sale"], when = "boost / boosts / boosting / carry =offer", tags = { "boosts" } },
        -- an ad that says neither, "Boost runs 20g"
        { id = "boost_runs", name = L["Boost runs"], when = 'boost / boosts / boosting / carry + runs -{wanted} -lf -"looking for"', tags = { "boosts" } },
        { id = "junk", name = L["Gold sites"], when = '"cheap gold" / "sample gold site"', tags = { "junk" } },
    },
}
