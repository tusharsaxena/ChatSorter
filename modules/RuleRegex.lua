local _, NS = ...
-- modules/RuleRegex.lua — NS.Rules.ToRegex: a rule of words written as a pattern, for a player who wants to go on from
-- there. Pure: no client call and no frame. There is no way back.
--
-- A pattern reads from left to right, so it has to name every order in which the rows of words may come. That is why it
-- is done for three rows at the most. The words to leave out and the side stay beside the pattern, since it cannot say them.
--
-- LOAD ORDER. After modules/Rules.lua, which it adds to at FILE SCOPE.

local Rules = NS.Rules
local L = NS.L

--- How many rows of words can be turned into a pattern.
Rules.REGEX_ROWS = 3

-- The name of the first list in the rows that no pattern can stand for: {price}, which goes by the message as it was typed, and a list
-- whose words count only at the beginning.
local function unsayable(any)
    for _, row in ipairs(any or {}) do
        for _, term in ipairs(row) do
            local name = NS.RuleText.ListName(term)
            local list = name and Rules.Get("lists", name)
            if name and (Rules.MeansPrice(name) or list and list.first) then return name end
        end
    end
end

-- The words and phrases of a row as messages are cleaned to, its lists opened, each once.
local function termsOf(row)
    local out, seen = {}, { [""] = true }
    local function add(word)
        local text = NS.Clean.Text(word).text
        if not seen[text] then out[#out + 1], seen[text] = text, true end
    end
    for _, term in ipairs(row) do
        local name = NS.RuleText.ListName(term)
        local list = name and Rules.Get("lists", name)
        if list then
            for _, word in ipairs(list.words) do add(word) end
        elseif not name then
            add(term)
        end
    end
    return out
end

local function holds(text, phrase) return (" " .. text .. " "):find(" " .. phrase .. " ", 1, true) ~= nil end

-- The words that end one phrase and begin the other, or nil: "summon" of "wts summon" and "summon tanaris".
local function link(first, second)
    for from in first:gmatch(" ()") do
        local last = first:sub(from)
        if (second .. " "):sub(1, #last + 1) == last .. " " then return last end
    end
end

-- The words that two phrases can have in common in a message.
local function common(x, y)
    if holds(x, y) then return y end
    if holds(y, x) then return x end
    return link(x, y) or link(y, x)
end

-- What two rows share. One mention of it meets both rows of words, and a pattern would want it twice.
local function shared(a, b)
    for _, x in ipairs(a) do
        for _, y in ipairs(b) do
            local words = common(x, y)
            if words then return words end
        end
    end
end

local function sharedByAny(rows)
    for i = 1, #rows do
        for k = i + 1, #rows do
            local word = shared(rows[i], rows[k])
            if word then return word end
        end
    end
end

-- How whole words are asked for: at both sides of a row, between two rows, and at the ends of it all. A \b takes the dot of 1.5k for the end
-- of a word, so once a term begins or ends with a digit the pattern names the spaces instead: a cleaned text has one between
-- two words and none at its ends. The plain one is easier to go on from, so it is used wherever it is right.
local PLAIN = { word = "\\b", gap = ".*", first = "", last = "" }
local SPACED = { word = "", gap = "( .*)? ", first = "(^| )", last = "( |$)" }

local function edgesFor(rows)
    for _, terms in ipairs(rows) do
        for _, term in ipairs(terms) do if term:find("^%d") or term:find("%d$") then return SPACED end end
    end
    return PLAIN
end

-- One row as a pattern. A dot, in 1.5k, is the only mark a cleaned word can hold.
local function anyOf(terms, edges)
    local out = {}
    for i, term in ipairs(terms) do out[i] = term:gsub("%.", "\\.") end
    return edges.word .. (#out == 1 and out[1] or "(" .. table.concat(out, "|") .. ")") .. edges.word
end

-- The rows after one another, in every order.
local function anyOrder(rows, edges)
    if #rows == 1 then return rows[1] end
    local ways = {}
    for i, first in ipairs(rows) do
        local rest = {}
        for k, row in ipairs(rows) do if k ~= i then rest[#rest + 1] = row end end
        ways[i] = first .. edges.gap .. anyOrder(rest, edges)
    end
    return "(" .. table.concat(ways, "|") .. ")"
end

--- A condition of words as one with a pattern that finds the same messages, or nil and a sentence saying why not.
function Rules.ToRegex(cond)
    local rows = {}
    for _, row in ipairs(cond.any or {}) do
        local terms = termsOf(row)
        if #terms > 0 then rows[#rows + 1] = terms end
    end
    local works, problem = Rules.Compile(cond)
    if not works then return nil, problem end
    local name = unsayable(cond.any)
    if name then return nil, L["A pattern has no way to say {%s}, so this rule stays one of words."]:format(name) end
    if #rows > Rules.REGEX_ROWS then
        return nil, L["This rule has %d rows of words. A pattern has to name every order they can come in, so it works for up to %d."]
            :format(#rows, Rules.REGEX_ROWS)
    end
    local word = sharedByAny(rows)
    if word then
        return nil, L["%s is in two rows. A pattern would ask for it twice, so take it out of one of them first."]:format(word)
    end
    local edges = edgesFor(rows)
    for i, terms in ipairs(rows) do rows[i] = anyOf(terms, edges) end
    local out = Rules.TidyCond({ regex = edges.first .. anyOrder(rows, edges) .. edges.last, none = cond.none, side = cond.side })
    works, problem = Rules.Compile(out)
    if not works then return nil, problem end
    return out
end
