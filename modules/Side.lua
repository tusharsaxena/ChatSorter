local _, NS = ...
-- modules/Side.lua — NS.Side: whether an ad offers something or wants it, read from its cleaned words. Pure: no client call
-- and no frame. How it decides: docs/data-flow.md, "Offer or wanted".
--
-- The opening words are two of the lists that ship ({offers} and {wanted}, defaults/Rules_Shared.lua), so the player can
-- change them. What follows "lf" is read here: "lf tank" has room for one, "lf group" is one that wants in. English only.
local Side = {}
NS.Side = Side

local L = NS.L

--- The sides there are, each with the list of its opening words and what a rule that asks for it is said to be about.
Side.ALL = {
    offer = { list = "offers", only = L["only offers"] },
    want  = { list = "wanted", only = L["only wanted"] },
}

--- The side when it is one, or nil: for what comes from outside.
function Side.Tidy(side) return type(side) == "string" and Side.ALL[side] and side or nil end

local function set(words)
    local out = {}
    for word in words:gmatch("%S+") do out[word] = true end
    return out
end

-- Who a group, a guild or a crafter has room or work for.
local ROOM = set([[tank tanks healer healers heal heals dps dd damage ranged melee offtank offtanks ot mt more people player players
    member members raider raiders recruit recruits work customers buyers]])
-- What somebody without a group, a guild or a service looks for, whoever comes after it: "lf group for sample, tank here".
local WANTED = set([[group groups grp party guild guilds enchanter blacksmith alchemist tailor engineer leatherworker crafter jewelcrafter
    scribe enchant port portal summon boost carry]])
-- A group of people, and who it looks for when that comes right after: "looking for guild members".
local BODY = set("group groups grp party guild guilds")
local PEOPLE = set("members recruits players people raiders")
-- After "tank" or "healer": it is the one who speaks.
local SELF = set("here available ready")
local FILLER = set("a an the any some one our my new few good great friendly active experienced another")
-- After a number: it counts things, not people.
local THINGS = set("key keys keystone x stack stacks g k s gold silver")

local LOOK = 3           -- how many words after "lf" are looked at, the filler aside
local MOST_ROOM = 4      -- a bare number up to this is people: "lf 2 for sample", but "lf 20 sample cloth"

-- What a number says, with what is written onto it: "2", "1m", "1dps". With `sure` a bare number says nothing.
local function countSays(word, after, sure)
    local n, rest = word:match("^(%d+)(%a*)$")
    if not n then return nil end
    if rest == "m" or ROOM[rest] then return "offer" end
    if rest == "" and not sure and tonumber(n) <= MOST_ROOM and not THINGS[after] then return "offer" end
end

local function wordSays(word, after, sure)
    if WANTED[word] then return BODY[word] and PEOPLE[after] and "offer" or "want" end
    if ROOM[word] then return SELF[after] and "want" or "offer" end
    return countSays(word, after, sure)
end

-- What the words from `i` on are about: the first of them that says it, or nil.
local function sought(words, i, sure)
    local left = LOOK
    while left > 0 and words[i] do
        local side = wordSays(words[i], words[i + 1], sure)
        if side then return side end
        if not FILLER[words[i]] then left = left - 1 end
        i = i + 1
    end
end

-- What is said at word `i`: "lf" and "looking for" with what follows, "lf2m", and "need" when it is people that are needed.
local function saidAt(words, i)
    local word = words[i]
    if word == "lf" then return sought(words, i + 1) or "want" end
    if word == "looking" and words[i + 1] == "for" then return sought(words, i + 2) or "want" end
    if word == "need" or word == "needs" then return sought(words, i + 1, true) == "offer" and "offer" or nil end
    return word:find("^lf%d+m?$") and "offer" or nil
end

--- The side of a cleaned message: "offer", "want", or nil when its words are for neither or for both.
function Side.Of(c)
    local offers, wants = NS.Rules.InList("offers", c), NS.Rules.InList("wanted", c)
    for i = 1, #c.words do
        local side = saidAt(c.words, i)
        offers, wants = offers or side == "offer", wants or side == "want"
    end
    if offers == wants then return nil end
    return offers and "offer" or "want"
end
