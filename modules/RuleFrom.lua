local _, NS = ...
-- modules/RuleFrom.lua — NS.RuleFrom: a rule made from one chat message, or from one line an addon printed, for the player to
-- finish. No frame and no client call. How the words are picked: docs/data-flow.md, "The chat menu".
--
-- NO PLAYER'S NAME BECOMES A CONDITION: not the sender's, not the player's own, not one in a link or after "whisper", and
-- none of those who spoke lately.
-- THE RULE ALWAYS MATCHES ITS MESSAGE: Cond tries it before it hands it out.
local From = {}
NS.RuleFrom = From

local MOST = 3           -- how many words are asked for, and how many a phrase may have

local function set(words)
    local out = {}
    for word in words:gmatch("%S+") do out[word] = true end
    return out
end

-- Beside what learning leaves out (modules/Learn.lua): words that stand in ads of every kind.
local WEAK = set([[pay paying taking doing offering offer offers stack stacks stock available anything everything each per only link deal deals
    room spot spots last more less amount welcome first next today tonight open
    nothing hate remember wish guess noone myself yourself ourselves]])
-- After one of these a name comes, unless it is a common word.
local TELL = set("whisper whisp w msg tell contact pst pm dm ask")
-- The lists whose words say how an ad begins or ends, not what it is about.
local OPENERS = { "offers", "wanted" }
local CALLS = { "calls", "craft calls", "talk" }

local function inAny(lists, word)
    for _, name in ipairs(lists) do if NS.Rules.HasWord(name, word) then return true end end
    return false
end

-- ── the names ───────────────────────────────────────────────────────────────────────────────

local function nameWords(name) return NS.Clean.Text(name:match("^[^%-]*")).words end

-- Whether these words stand in the message from word `at` on.
local function standsAt(list, at, words)
    for i, word in ipairs(words) do
        if not (list[at + i - 1] and list[at + i - 1].word == word) then return false end
    end
    return #words > 0
end

local function markAt(list, at, words)
    if not standsAt(list, at, words) then return end
    for i = at, at + #words - 1 do list[i].class = "name" end
end

local function markName(list, words)
    for at = 1, #list do markAt(list, at, words) end
end

-- A word that stands in one of the lists is taken for what it means, though somebody who spoke lately may be called that.
local function isListed(word)
    for _, list in ipairs(NS.Rules.All("lists")) do if NS.Rules.HasWord(list.id, word) then return true end end
    return false
end

-- One word of a name of two, where it stands alone. In a link's text it is a word of an item's name, or the like.
local function markPart(list, word, stands)
    if not stands[word] or isListed(word) then return end
    for _, entry in ipairs(list) do
        if entry.word == word and entry.class == "core" and not entry.linked then entry.class = "name" end
    end
end

-- A name with its realm, as chat writes it on Retail, is marked with it. On WoW Forever a name is two words and people go
-- by either. `words` is nameWords(name), and `stands` the set of the message's words.
local function markPerson(list, name, words, stands)
    markName(list, words)
    if name:find("-", 1, true) then markName(list, NS.Clean.Text(name).words) end
    if #words > 1 then for _, word in ipairs(words) do markPart(list, word, stands) end end
end

local function markLinked(list, raw, stands)
    for kind, data, shown in raw:gmatch("|H(%a+):([^|]*)|h(.-)|h") do
        if kind:lower():find("player", 1, true) then
            local name = data:match("^[^:]*")
            markPerson(list, name, nameWords(name), stands)
            markPerson(list, shown, nameWords(shown), stands)
        end
    end
end

-- Whether one who spoke lately may be in the message.
local function mayStand(stands, words)
    if #words == 1 then return stands[words[1]] and not isListed(words[1]) end
    for _, word in ipairs(words) do if stands[word] then return true end end
    return false
end

-- The word that comes after `tell` as it was typed, and what follows it in the message.
local function typedAfter(raw, tell, word)
    local before
    for typed, at in raw:gmatch("([%w\128-\255]+)()") do
        local words = NS.Clean.Text(typed).words
        if before == tell and words[1] == word then return typed, raw:sub(at) end
        before = words[#words]
    end
end

-- Whether the word that follows can be the surname: only a space is between, and it is not "Mocka gems", where the capital
-- letter of the first shows that a surname would have one too.
local function isSurname(typed, rest)
    local letter = rest:match("^ +([%w\128-\255])")
    return letter ~= nil and not (typed:find("^%u") and letter:find("^%l"))
end

-- The name that begins at word `at`, after "whisper" or the like, with its realm or surname. `isPair` is whether names here
-- have two words.
local function markTold(list, at, raw, isPair)
    list[at].class = "name"
    local typed, rest = typedAfter(raw, list[at - 1].word, list[at].word)
    local realm = rest and rest:match("^%-([%w'%-\128-\255]+)")
    if realm then return markAt(list, at + 1, NS.Clean.Text(realm).words) end
    local after = list[at + 1]
    if isPair and after and after.class == "core" and not isListed(after.word) and (not rest or isSurname(typed, rest)) then
        after.class = "name"
    end
end

local function markNames(list, raw, stands, isPair)
    local own = NS.db.keys.char
    markPerson(list, own, nameWords(own), stands)
    markLinked(list, raw, stands)
    -- up to 512 of them, so one who is not in the message costs no more than reading the name
    for speaker in pairs(NS.Listen.Speakers()) do
        local words = nameWords(speaker)
        if mayStand(stands, words) then markPerson(list, speaker, words, stands) end
    end
    for i = 2, #list do
        local class = not list[i].linked and list[i].class
        if TELL[list[i - 1].word] and (class == "name" or class == "core" and not isListed(list[i].word)) then
            markTold(list, i, raw, isPair)
        end
    end
end

-- ── the words ───────────────────────────────────────────────────────────────────────────────

local function classOf(entry)
    local word = entry.word
    if entry.class ~= "core" then return entry.class end
    if word:find("^x?%d+%a?$") then return "number" end
    if inAny(OPENERS, word) then return "opening" end
    if WEAK[word] or inAny(CALLS, word) then return "stop" end
    return "core"
end

-- The words of each thing the message links to that is not a player: an item, a craft, a keystone.
local function linkedThings(raw)
    local out = {}
    for kind, shown in raw:gmatch("|H(%a+):[^|]*|h(.-)|h") do
        if kind:lower():find("player", 1, true) == nil and kind ~= "channel" then out[#out + 1] = NS.Clean.Text(shown).words end
    end
    return out
end

local function readWords(raw, c, sender)
    local name = nameWords(sender)
    local list = NS.Learn.WordsOf(c, name)
    for _, entry in ipairs(list) do entry.class = classOf(entry) end
    for _, words in ipairs(linkedThings(raw)) do
        for at = 1, #list do
            if standsAt(list, at, words) then for i = at, at + #words - 1 do list[i].linked = true end end
        end
    end
    markNames(list, raw, c.set, NS.Compat.ClientKey() == "forever")
    return list
end

local function isNumber(word) return word:find("^x?%d") ~= nil end

-- Whether what a link says can be looked for: it holds no name and says something.
local function isUseful(list, at, n)
    local core = false
    for i = at, at + n - 1 do
        if list[i].class == "name" then return false end
        core = core or list[i].class == "core"
    end
    return core
end

local function findPhrase(list, words)
    for at = 1, #list do
        if standsAt(list, at, words) and isUseful(list, at, #words) then return table.concat(words, " ") end
    end
end

-- The name of the first thing the message links to.
local function linked(list, raw)
    for _, words in ipairs(linkedThings(raw)) do
        while words[1] and isNumber(words[1]) do table.remove(words, 1) end
        while words[1] and isNumber(words[#words]) do table.remove(words) end
        local phrase = findPhrase(list, words)
        if phrase then return phrase end
    end
end

-- Whether word i comes after an opening word; a count between them does not matter.
local function isLed(list, i)
    local before = i - 1
    while list[before] and list[before].class == "number" do before = before - 1 end
    return list[before] ~= nil and list[before].class == "opening"
end

-- The telling words that stand together, as { { at, n, led } }.
local function runsOf(list)
    local out, run = {}, nil
    for i, entry in ipairs(list) do
        if entry.class ~= "core" then
            run = nil
        elseif run and run.n < MOST then
            run.n = run.n + 1
        else
            run = { at = i, n = 1, led = isLed(list, i) }
            out[#out + 1] = run
        end
    end
    return out
end

-- The run that says most: the one after an opening word, else the longest.
local function best(runs)
    local top
    for _, run in ipairs(runs) do
        if run.led then return run end
        if not top or run.n > top.n then top = run end
    end
    return top
end

-- Up to three different words of these classes, in the message's order; the one at `first` is always among them.
local function someWords(list, class, first)
    local picked, seen, n = {}, {}, 0
    local function take(i)
        local entry = list[i]
        if n >= MOST or entry.class ~= class or seen[entry.word] then return end
        seen[entry.word], picked[i], n = true, true, n + 1
    end
    if first then take(first) end
    for i = 1, #list do take(i) end
    local out = {}
    for i, entry in ipairs(list) do if picked[i] then out[#out + 1] = entry.word end end
    return out
end

-- With nothing telling in it: its opening words, else common words, else a number.
local function lastResort(list)
    for _, class in ipairs({ "opening", "stop", "price", "number" }) do
        local words = someWords(list, class)
        if #words > 0 then return words end
    end
end

-- What to look for, each a row of its own, or nil.
local function termsOf(list, raw)
    local phrase = linked(list, raw)
    if phrase then return { phrase } end
    local run = best(runsOf(list))
    if not run then return lastResort(list) end
    if run.n == 1 then return someWords(list, "core", run.at) end
    local words = {}
    for i = run.at, run.at + run.n - 1 do words[#words + 1] = list[i].word end
    return { table.concat(words, " ") }
end

-- ── the rule ────────────────────────────────────────────────────────────────────────────────

-- The condition tidied, when it matches the message.
local function tried(terms, side, c)
    local cond = { any = {}, none = {}, side = side }
    for i, term in ipairs(terms) do cond.any[i] = { term } end
    cond = NS.Rules.TidyCond(cond)
    local compiled = cond and NS.Rules.Compile(cond)
    return compiled and NS.Rules.Test(compiled, c) and cond or nil
end

local function make(raw, sender)
    local c = NS.Clean.Text(raw)
    local terms = termsOf(readWords(raw, c, sender), raw)
    if not terms then return nil end
    return tried(terms, NS.Side.Of(c), c) or tried(terms, nil, c), terms, c
end

local function nameOf(terms) return (table.concat(terms, " "):gsub("^%l", string.upper)) end

-- The tag of the first rule that has the message already, else the one learning would guess.
local function tagFor(cond, c)
    local hit = NS.Rules.Match(c, nil, true)[1]
    return hit and hit.rule.tags[1] or NS.Learn.TagFor(cond, c)
end

--- Whether there is anything in a message to make a rule from: not when it is only signs, or names.
--- @return boolean
function From.IsPossible(raw, sender) return make(raw, sender) ~= nil end

--- A rule that matches this message, as NS.Draft.New takes one: { name, cond, tags }. It has the tag of a rule that catches
--- the message already, else the one learning would guess, or none. Nil when there is nothing to look for.
--- @param raw string the message as it was said, links and all
--- @param sender string who said it, as chat writes the name
--- @return table|nil
function From.Message(raw, sender)
    local cond, terms, c = make(raw, sender)
    if not cond then return nil end
    return { name = nameOf(terms), cond = cond, tags = { tagFor(cond, c) } }
end

--- The same for a line an addon printed, a rule for that addon alone. The addon's own name is none of its words. It has no tag:
--- "Everything addons print" has caught the line already, and a rule with that one's tag would change nothing. A line with nothing
--- to look for makes a rule for all the addon prints.
--- @param raw string
--- @param addon string its folder
--- @return table
function From.Line(raw, addon)
    local c = NS.Clean.Text(raw)
    local terms = termsOf(readWords(raw, c, (addon:gsub("%-", " "))), raw)
    local cond = terms and tried(terms, nil, c)
    return { name = cond and nameOf(terms) or addon, source = "addon", addons = { addon }, cond = cond or { any = {}, none = {} }, tags = {} }
end
