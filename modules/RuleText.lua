local _, NS = ...
-- modules/RuleText.lua — a rule's words as one line of text, and back: `{selling} / cheap + {summon} -lf =offer`. Pure:
-- no client call and no frame. The grammar: docs/data-flow.md, "Rules".
--
-- A condition is { any = { { term, ... }, ... }, none = { term, ... }, side }: at least one term of every group, none
-- of the last list, and the message on that side ("offer" or "want", nil for either; modules/Side.lua). A term is a word, a phrase, or the name of a ready-made list in braces ({price} is any price). Text that is typed wrong
-- is an error with its place; words that can never match are modules/Rules.lua's to report.
local RuleText = {}
NS.RuleText = RuleText

local L = NS.L

--- The list a term names ("{selling}" answers "selling"), or nil for a word or a phrase.
function RuleText.ListName(term)
    return term:match("^{%s*([^{}]-)%s*}$")
end

-- What a side is called in the text.
local SIDE_WORDS = { offer = "offer", want = "wanted" }
local SIDE_OF = {}
for side, word in pairs(SIDE_WORDS) do SIDE_OF[word] = side end

local function isBlank(term)
    return type(term) ~= "string" or not term:find("%S")
end

-- Which character of `s` stands at byte `i`: a letter outside ASCII is one character.
local function place(s, i)
    return select(2, s:sub(1, i):gsub("[^\128-\191]", ""))
end

-- ---------------------------------------------------------------------------------------------
-- READING. Each reader takes the text and the byte its term starts at, and answers the term and the byte after
-- it, or nil and a sentence saying what is wrong.
-- ---------------------------------------------------------------------------------------------

local function readQuoted(s, i)
    local close = i
    repeat
        close = s:find('"', close + 1, true)
        if not close then return nil, L["The quote at character %d is never closed."]:format(place(s, i)) end
        local doubled = s:sub(close + 1, close + 1) == '"'   -- "" inside quotes is one quote
        if doubled then close = close + 1 end
    until not doubled
    local term = s:sub(i + 1, close - 1):gsub('""', '"')
    if isBlank(term) then return nil, L["The quotes at character %d hold nothing."]:format(place(s, i)) end
    return term, close + 1
end

local function readList(s, i)
    local name, after = s:match("^{([^{}]*)}()", i)
    if not name then return nil, L["The { at character %d is never closed."]:format(place(s, i)) end
    if isBlank(name) then return nil, L["The { } at character %d name no list."]:format(place(s, i)) end
    return "{" .. RuleText.ListName("{" .. name .. "}") .. "}", after
end

local BARE = '^([^%s/+{}"]+)()'

local function readTerm(s, i)
    local c = s:sub(i, i)
    if c == '"' then return readQuoted(s, i) end
    if c == "{" then return readList(s, i) end
    if c == "}" then return nil, L["The } at character %d closes nothing."]:format(place(s, i)) end
    return s:match(BARE, i)
end

-- What may follow what. `last` is what was read before: nil at the start, "term" for a word to find, "none" for one
-- to leave out, "side", or the sign itself. Each answers what was read, or nil and an error.
local sign = {}

sign["+"] = function(s, i, last)
    if last ~= "term" and last ~= "none" and last ~= "side" then
        return nil, L["The %s at character %d has no word in front of it."]:format("+", place(s, i))
    end
    return "+", i + 1
end

sign["/"] = function(s, i, last)
    if last == "none" then
        return nil, L["The / at character %d follows a word to leave out. Put a - in front of each one instead."]
            :format(place(s, i))
    end
    if last ~= "term" then
        return nil, L["The %s at character %d has no word in front of it."]:format("/", place(s, i))
    end
    return "/", i + 1
end

sign["-"] = function(s, i, last, cond)
    if last == "/" then
        return nil, L["The - at character %d follows a /. Words to leave out go at the end, each with its own -."]
            :format(place(s, i))
    end
    local from = s:find("%S", i + 1)
    if not from or s:find("^[/+]", from) then
        return nil, L["The - at character %d has no word after it."]:format(place(s, i))
    end
    local term, after = readTerm(s, from)
    if not term then return nil, after end
    cond.none[#cond.none + 1] = term
    return "none", after
end

sign["="] = function(s, i, last, cond)
    if last == "/" then
        return nil, L["The = at character %d follows a /. What side it is goes at the end."]:format(place(s, i))
    end
    if cond.side then return nil, L["The = at character %d is a second one. A rule asks for one side."]:format(place(s, i)) end
    local word, after = s:match("^=%s*(%a+)()", i)
    cond.side = word and SIDE_OF[word:lower()]
    if not cond.side then return nil, L["The = at character %d needs offer or wanted after it."]:format(place(s, i)) end
    return "side", after
end

local function readWord(s, i, last, cond)
    local term, after = readTerm(s, i)
    if not term then return nil, after end
    if last == "term" or last == "none" or last == "side" then
        return nil, L["Put / or + in front of %s at character %d. A phrase needs quotes around all of it."]
            :format(s:sub(i, after - 1), place(s, i))
    end
    if last ~= "/" then cond.any[#cond.any + 1] = {} end
    local group = cond.any[#cond.any]
    group[#group + 1] = term
    return "term", after
end

--- Read a typed rule. Answers its condition, or nil and a sentence saying what is wrong and where. An empty text is
--- a condition with no words.
function RuleText.Parse(s)
    if type(s) ~= "string" then s = "" end
    local cond, last = { any = {}, none = {} }, nil
    local i = s:find("%S")
    while i do
        local got, after = (sign[s:sub(i, i)] or readWord)(s, i, last, cond)
        if not got then return nil, after end
        last, i = got, s:find("%S", after)
    end
    if last == "+" or last == "/" then return nil, L["The %s at the end has no word after it."]:format(last) end
    return cond
end

-- ---------------------------------------------------------------------------------------------
-- WRITING
-- ---------------------------------------------------------------------------------------------

local function writeTerm(term)
    local list = RuleText.ListName(term)
    if list and list ~= "" then return "{" .. list .. "}" end
    local bare, after = term:match(BARE)
    if bare and after > #term and not term:find("^[-=]") then return term end
    return '"' .. term:gsub('"', '""') .. '"'
end

local function writeAll(terms)
    local out = {}
    for _, term in ipairs(terms or {}) do
        if not isBlank(term) then out[#out + 1] = writeTerm(term) end
    end
    return out
end

--- A condition as text. Empty rows of the builder are left out, so Parse(Format(cond)) is also how a condition is
--- tidied. A regex condition has no text form: nil.
function RuleText.Format(cond)
    if cond.regex then return nil end
    local groups = {}
    for _, group in ipairs(cond.any or {}) do
        local terms = writeAll(group)
        if #terms > 0 then groups[#groups + 1] = table.concat(terms, " / ") end
    end
    local out = table.concat(groups, " + ")
    for _, term in ipairs(writeAll(cond.none)) do out = out .. (out == "" and "-" or " -") .. term end
    local side = SIDE_WORDS[cond.side]
    if side then out = out .. (out == "" and "=" or " =") .. side end
    return out
end
