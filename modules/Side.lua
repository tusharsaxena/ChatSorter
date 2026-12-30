local _, NS = ...
-- modules/Side.lua — NS.Side: whether an ad offers something or wants it, read from its cleaned words. Pure: no client call
-- and no frame. How it decides: docs/data-flow.md, "Offer or wanted".
--
-- The opening words are two of the lists that ship ({offers} and {wanted}, defaults/Rules_Shared.lua), so the player can
-- change them, and two more ({offer hints} and {wanted hints}) are for an ad with no opening word. What follows "lf" is read
-- here: "lf tank" has room for one, "lf group" is one that wants in. English only.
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
local ROOM = set([[fc tank tanks healer healers heal heals dps dd damage ranged melee offtank offtanks ot mt more people player players
    member members raider raiders recruit recruits work customers buyers]])
-- What somebody without a group, a guild or a service looks for, whoever comes after it: "lf group for sample, tank here".
local WANTED = set([[group groups grp party guild guilds enchanter blacksmith alchemist tailor engineer leatherworker crafter jewelcrafter
    scribe enchant port portal summon boost carry]])
-- A group of people, and who it looks for when that comes right after: "looking for guild members".
local BODY = set("group groups grp party guild guilds")
local PEOPLE = set("members recruits players people raiders")
-- After "tank" or "healer": it is the one who speaks.
local SELF = set("here available ready")
local FILLER = set("a an the any some one our my new few good great friendly active experienced another for")
-- After a number: it counts things, not people.
local THINGS = set("key keys keystone x stack stacks g k s gold silver")

-- Where a group goes: with one of these lists named, whoever looks for a class has room for one, "lf mage for sample crypt".
local GOING = { "dungeon", "raid", "battleground", "keystone" }
-- Who is asked about: "anyone selling moongem" is somebody who wants one.
local ASKED = set("anyone anybody any1 someone somebody who whos")
local ANSWER = { selling = "want", sell = "want", sells = "want", buying = "offer", buy = "offer", buys = "offer" }
local ASK = 3                -- how many words after "anyone" are looked at: "anyone here still selling"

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
    if NS.Rules.HasWord("class", word) then return "class" end
    if ROOM[word] then return SELF[after] and "want" or "offer" end
    return countSays(word, after, sure)
end

-- What the words from `i` on are about: the first of them that says it, "class" when it is only a class, or nil.
local function sought(words, i, sure)
    local left, class = LOOK, nil
    while left > 0 and words[i] do
        local side = wordSays(words[i], words[i + 1], sure)
        if side == "class" then class = side elseif side then return side end
        if not FILLER[words[i]] then left = left - 1 end
        i = i + 1
    end
    return class
end

local function isGoing(c)
    for _, list in ipairs(GOING) do if NS.Rules.InList(list, c) then return true end end
    return false
end

-- The same for "lf" and "looking for", which want something unless they say otherwise. In plain words that is a weak sign:
-- a guild that is recruiting is "looking for active Mocks" too.
local function lookedFor(c, i, plain)
    local side = sought(c.words, i)
    if side == "class" then return isGoing(c) and "offer" or "want" end
    return side or plain and "maybe" or "want"
end

-- What is said at word `i`: "lf" and "looking for" with what follows, "lf2m", and "need" when it is people or a service that is needed.
local function saidAt(c, i)
    local words = c.words
    local word = words[i]
    if word == "lf" then return lookedFor(c, i + 1) end
    if word == "looking" and words[i + 1] == "for" then return lookedFor(c, i + 2, true) end
    if word == "need" or word == "needs" then
        local side = sought(words, i + 1, true)
        if side == "class" then return isGoing(c) and "offer" or nil end
        return side
    end
    return word:find("^lf%d+m?$") and "offer" or nil
end

-- Whether somebody asks who sells or who buys: "want", "offer", "both", or nil when nobody asks.
local function asked(words)
    local side
    for i = 1, #words do
        -- "any" counts only at the start: "any selling moongem", but not "wts any gem, also selling cloth"
        if ASKED[words[i]] or i == 1 and words[1] == "any" then
            for j = i + 1, math.min(i + ASK, #words) do
                local answer = ANSWER[words[j]]
                if answer then
                    -- "or buying" goes on with the same question
                    local other = words[j + 1] == "or" and ANSWER[words[j + 2] or ""]
                    side = (side and side ~= answer or other and other ~= answer) and "both" or side or answer
                    break
                end
            end
        end
    end
    return side
end

local function one(offers, wants)
    if offers == wants then return nil end
    return offers and "offer" or "want"
end

--- The side of a cleaned message: "offer", "want", or nil when its words are for neither or for both.
function Side.Of(c)
    local question = asked(c.words)
    if question then return Side.Tidy(question) end
    local InList = NS.Rules.InList
    local offers, wants, maybe = InList("offers", c), InList("wanted", c), false
    for i = 1, #c.words do
        local side = saidAt(c, i)
        offers, wants, maybe = offers or side == "offer", wants or side == "want", maybe or side == "maybe"
    end
    wants = wants or maybe and not offers
    if offers or wants then return one(offers, wants) end
    return one(InList("offer hints", c), InList("wanted hints", c))
end
