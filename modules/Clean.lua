local _, NS = ...
-- modules/Clean.lua — the text of one chat line, made comparable: lower case, no colors, icons or link codes,
-- punctuation as spaces, and the first price found. Pure: no client call and no frame.
--
-- The caller has already turned away a secret value (NS.Compat.IsSecret); this file reads what it is given.
local Clean = {}
NS.Clean = Clean

-- The client's raid icon tags (ICON_TAG_LIST in Blizzard's ChatFrameConstants), with their English names.
-- Anything else in braces is something a player wrote.
local ICONS = {
    star = true, circle = true, coin = true, diamond = true, triangle = true, moon = true, square = true,
    cross = true, x = true, skull = true,
}
for i = 1, 8 do ICONS["rt" .. i] = true end

local function icon(name)
    if ICONS[name:lower()] then return " " end
end

-- Lower case for the accented Latin and Cyrillic letters, which string.lower leaves alone.
local function lowerLetter(char)
    local a, b = char:byte(1, 2)
    if #char ~= 2 then return false end
    if a == 0xC3 and b >= 0x80 and b <= 0x9E and b ~= 0x97 then return string.char(a, b + 0x20) end
    if a == 0xD0 then
        if b <= 0x8F then return string.char(0xD1, b + 0x10) end
        if b <= 0x9F then return string.char(0xD0, b + 0x20) end
        if b <= 0xAF then return string.char(0xD1, b - 0x20) end
    end
    return false
end

-- The marks from U+FE00 on: the variation selectors and the full-width and half-width punctuation.
local function isWideMark(b, c)
    if b == 0xB8 then return true end
    if b == 0xBC then return c <= 0x8F or c >= 0x9A and c <= 0xA0 or c >= 0xBB end
    return b == 0xBD and c >= 0x9B and c <= 0xA5
end

-- True for typographic marks, symbols, arrows, dingbats, emoji and full-width punctuation.
local function isMark(char)
    local a, b, c = char:byte(1, 3)
    if a == 0xC2 then return true end                               -- U+0080 to U+00BF
    if a == 0xC3 then return b == 0x97 or b == 0xB7 end             -- the multiplication and division signs
    if a == 0xE2 then return b <= 0xAF end                          -- U+2000 to U+2BFF
    if a == 0xE3 then return b == 0x80 end                          -- U+3000 to U+303F
    if a == 0xEF and c then return isWideMark(b, c) end
    return a == 0xF0 and b == 0x9F
end

-- Characters with no width: a word they stand in is still one word.
local NOTHING = {
    ["\194\173"] = true, ["\226\128\139"] = true, ["\226\128\140"] = true, ["\226\128\141"] = true,
    ["\226\129\160"] = true, ["\239\187\191"] = true, ["\239\184\142"] = true, ["\239\184\143"] = true,
}

-- Signs the game's fonts have no picture of, which show as an empty box: arrows, lines, boxes, dingbats and
-- emoji. Dashes, quotes, the bullet and the like are in the fonts.
local function isBox(char)
    local a, b = char:byte(1, 2)
    return a == 0xE2 and b >= 0x86 and b <= 0xAF or a == 0xEF and b == 0xB8 or a == 0xF0 and b == 0x9F
end

-- Signs that say something are written in plain ones.
local WRITTEN = { ["\226\134\146"] = "->", ["\226\134\144"] = "<-", ["\226\137\165"] = ">=", ["\226\137\164"] = "<=" }

local function unbox(char)
    if NOTHING[char] then return "" end
    return WRITTEN[char] or isBox(char) and " " or nil
end

--- A message as it can be shown: without the signs that would be empty boxes. One of nothing else stays as it is.
function Clean.Shown(raw)
    if not raw:find("[\194\226\239\240]") then return raw end
    local out, n = raw:gsub("[\194-\244][\128-\191]+", unbox)
    if n == 0 or out == raw then return raw end
    out = out:gsub("  +", " "):gsub("^ ", ""):gsub(" $", "")
    return out:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):find("%S") and out or raw
end

-- What each character outside ASCII becomes, worked out the first time it is seen; false keeps it.
local FOLD = setmetatable({}, { __index = function(t, char)
    local to
    if NOTHING[char] then to = "" elseif isMark(char) then to = " " else to = lowerLetter(char) end
    t[char] = to
    return to
end })

--- A line without the client's own codes: the "|" escapes, keeping a link's name, and the raid icons. With `nameOf`, a
--- function, a link's name is what it answers for it.
function Clean.Plain(s, nameOf)
    if s:find("|", 1, true) then
        s = s:gsub("||", " ")
            :gsub("|[cC]%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:|]*:", ""):gsub("|[rR]", "")
            :gsub("|T.-|t", " "):gsub("|A.-|a", " "):gsub("|K.-|k", " ")
        if nameOf then s = s:gsub("|H.-|h(.-)|h", nameOf) end
        s = s:gsub("|H.-|h", " "):gsub("|[hnN]", " ")
    end
    if s:find("{", 1, true) then s = s:gsub("{(%w+)}", icon) end
    return s
end

local UNITS = { g = "g", gold = "g", k = "k", kg = "k", silver = "s" }
-- A number after one of these is not the start of the price behind it: "lvl 60 100g".
local COUNTS = { lvl = true, level = true, lv = true, ilvl = true, to = true, x = true }

-- "20 000" and "2.500.000" without what stands between the thousands, or nil when that is not what they are. One dot
-- before a k is for decimals, and a space stands there only before "000k": "key 10 500k" is a key and its price.
local function joined(run, sep, kind)
    local head, tail, groups = run, "", 0
    while true do
        local rest, group = head:match("^(.*%d)" .. sep .. "(%d%d%d)$")
        if not rest then break end
        head, tail, groups = rest, group .. tail, groups + 1
    end
    if groups == 0 or not head:find("^[1-9]%d?%d?$") then return nil end
    if kind == "k" and (sep == "%." and groups == 1 or sep == " " and not tail:find("000$")) then return nil end
    return head .. tail
end

-- "20 000" at the end of a run of numbers, with what stands in front as it is: "60 20 000" is "60 20000". As many of them as make
-- one number are the amount. nil when none do.
local function lastAmount(run, kind)
    local front = ""
    while true do
        local number = joined(run, " ", kind)
        if number then return front .. number end
        local first, rest = run:match("^([^ ]+ +)([1-9].*)$")
        if not first then return nil end
        front, run = front .. first, rest
    end
end

-- Whether the number behind `before` is a count, a level or one of several in a row, so that the price begins after it: "any" when it is
-- one however short, "long" when only two digits are, since "up to 1 500 000g" is one amount.
local function countAt(before)
    if before:find("[a-z0-9\128-\255]$") or before:find("%+$") or before:find("%d[.,] ?%d+[.,] ?$") then return "any" end
    local sign = before:match("%d ?([/-]) ?$")
    -- "500 000-1 500 000g" is a range of prices
    if sign and not before:find("%d%d%d ?[/-] ?$") then return sign == "/" and "any" or "long" end
    return COUNTS[before:match("([a-z]+)[ .:]*$") or ""] and "long" or nil
end

-- A group that begins with 0, as in "20 000g", is never a number of its own, so what stands before the amount cannot part it.
local function withZeros(run, kind, count)
    local first, rest = nil, nil
    if count then first, rest = run:match(count == "any" and "^(%d+ )([1-9].*)$" or "^(%d%d+ )([1-9].*)$") end
    if not first then return lastAmount(run, kind) end
    return first .. (lastAmount(rest, kind) or rest)
end

-- Whether a number begins right after a sign or a letter, or is one of several in a row: "1-60 100g", "1,2,3 500g", "x20 200g".
local function isPartOfMore(before)
    return before:find("[a-z0-9+/\128-\255-]$") or before:find("%d[.,]$") or before:find("%d[.,] ?%d+[.,] $")
end

-- The spaces or dots between the thousands of an amount of gold.
local function joinThousands(s)
    if not s:find("%d[ .]%d%d%d ?[gk]") then return s end
    return (s:gsub("()(%d[%d .]*%d)( ?)([a-z]+)", function(at, run, gap, unit)
        local kind = UNITS[unit]
        if not kind or kind == "s" then return nil end
        local before = s:sub(math.max(1, at - 16), at - 1)
        local count, isGlued, number = countAt(before), before:find("[a-z0-9\128-\255]$"), nil
        if run:find(" 0%d%d") then
            number = withZeros(run, kind, count)
            -- "x20 000g": the amount is a word of its own
            if number and isGlued and not number:find(" ", 1, true) then number = " " .. number end
        elseif not isPartOfMore(before) or run:find("%.0%d%d") and not isGlued then
            number = not count and joined(run, " ", kind) or joined(run, "%.", kind)
        end
        return number and number .. gap .. unit
    end))
end

-- "1,5g": a comma before one or two digits and a unit of money is for decimals, unless more amounts stand in a row.
local function decimalComma(s)
    return (s:gsub("()(%d+),(%d%d?)( ?)([a-z]+)", function(at, whole, part, gap, unit)
        if not UNITS[unit] or at > 1 and s:find("^[%d,./-]", at - 1) then return nil end
        return whole .. "." .. part .. gap .. unit
    end))
end

-- One way of writing a number: nothing between thousands, a dot for the decimals.
local function plainNumbers(s)
    if s:find("%d,%d") then
        local n
        repeat s, n = s:gsub("(%d),(%d%d%d)%f[%D]", "%1%2") until n == 0
        s = decimalComma(s)
    end
    return joinThousands(s)
end

-- After "2.5k": a rating or a damage figure, not money.
local NOT_MONEY = {
    io = true, rio = true, score = true, rating = true, cr = true, dps = true, hps = true, xp = true, hp = true,
    gs = true, gearscore = true,
}

-- The silver that follows gold, "2g50s" or "2g 50 silver", or nil.
local function silverAt(s, after)
    local silver, unit = s:match("^ ?(%d%d?) ?([a-z]+)", after)
    return silver and (unit == "s" or unit == "silver") and silver or nil
end

local function set(words)
    local out = {}
    for word in words:gmatch("%S+") do out[word] = true end
    return out
end

-- Beside "30s" these say that it is a time or a level.
local TIME_BEFORE = set("in every after last cd cooldown cast wait another within the lvl level lvls levels my your mid early late")
local TIME_AFTER = set("cd cooldown cast left ago timer long wait buff stun later more")

-- Whether a bare "50s" is silver: only in a line that sells or buys, as nothing else tells it from seconds.
local function isSilver(s, at, number, after)
    if #number > 2 or not (s:find("%f[%a]wt[sbt]") or s:find("%f[%a]sell") or s:find("%f[%a]buy") or s:find("%f[%a]for sale%f[%A]")) then return false end
    return not (TIME_BEFORE[s:sub(1, at - 1):match("([a-z]+)[ .:]*$") or ""] or TIME_AFTER[s:match("^ ?([a-z]+)", after) or ""])
end

-- The first amount of money in a lower-case line, as "2g", "1.5k", "50s" or "2g50s"; nil for none. At most one
-- space may stand between the number and its unit, so "8% gold" and "5 - gold run" are none.
local function findPrice(s)
    if not s:find("%d ?[gks]") then return nil end
    for at, number, unit, after in s:gmatch("()(%d+%.?%d*) ?([a-z]*)()") do
        local kind = UNITS[unit] or unit == "s" and isSilver(s, at, number, after) and "s"
        local before = at > 1 and s:sub(at - 1, at - 1) or " "
        if kind and not before:find("[a-z0-9\128-\255]")
            and not (kind == "k" and NOT_MONEY[s:match("^[+ ]*([a-z]+)", after)]) then
            local silver = kind == "g" and silverAt(s, after)
            return number .. kind .. (silver and silver .. "s" or "")
        end
    end
end

-- "LFTank": only the capitals tell "LF Guild" from "LFG uild", so this runs before the case goes.
local function splitGroupCall(s)
    return (s:gsub("%f[%w](LF[MG]?)(%u%l%l)", "%1 %2"))
end

-- Words that start like a glued "wts", "wtb" or "wtt" and are not one. Whole words: "wtselixir" is glued.
local WHOLE = {
    wtsell = true, wtsells = true, wtselling = true, wtbuy = true, wtbuys = true, wtbuying = true,
    wttrade = true, wttrades = true, wttrading = true,
}

local function add(c, n, word)
    n = n + 1
    c.words[n], c.set[word] = word, true
    return n
end

--- How alike two texts are: the share of the longer one's different words that both hold. `a` and `b` are the sets of
--- their words, `na` and `nb` how many each holds. nil when neither has a word.
function Clean.Likeness(a, na, b, nb)
    local most, shared = math.max(na, nb), 0
    if most == 0 then return nil end
    for word in pairs(a) do
        if b[word] then shared = shared + 1 end
    end
    return shared / most
end

-- Whether a text holds a phrase as whole words, both cleaned.
local function hasWords(text, phrase) return (" " .. text .. " "):find(" " .. phrase .. " ", 1, true) ~= nil end

-- The line that was taken apart last: its parts cleaned, and what was found out about each phrase. Many phrases of many rules ask about one line.
local apart = { known = {} }

local function takeApart(raw)
    local s = Clean.Plain(raw):gsub("([:=]%d+)%f[%s]", "%1\n"):gsub("[:;!%?%(%)%[%]{}/]", "\n"):gsub("[%.,]%f[^%.,%d]", "\n")
        :gsub("%s%-+%s", "\n"):gsub("\226\128[\147\148]", "\n")
    apart = { raw = raw, known = {} }
    for part in s:gmatch("[^\n]+") do apart[#apart + 1] = Clean.Text(part).text end
end

--- Whether a cleaned phrase stands in one part of a line as it was written: "0 failed" does in "12 read, 0 failed" and not in
--- "skipped 0, failed 3", "[0] Failed" or "read:0 failed:3". A part ends at punctuation, at a dash that stands alone, and after the number of
--- "read:0". To be asked only about a phrase that the cleaned line holds.
function Clean.InOnePart(raw, phrase)
    if not raw:find("[:;=!%?%(%)%[%]{}/%.,%-|\n\226]") then return true end      -- nothing that could end a part
    if apart.raw ~= raw then takeApart(raw) end
    local known = apart.known[phrase]
    if known == nil then
        known = false
        for _, part in ipairs(apart) do known = known or hasWords(part, phrase) end
        apart.known[phrase] = known
    end
    return known
end

--- The clean form of a chat line: { text, words, set, price, raw }, `raw` as it came. `into` is an earlier answer to fill again, so
--- judging a busy channel builds no new tables; without it the answer is a new one.
function Clean.Text(raw, into)
    local c = into or { words = {}, set = {} }
    local words, n = c.words, 0
    for word in pairs(c.set) do c.set[word] = nil end

    local s = type(raw) == "string" and raw or ""
    s = splitGroupCall(Clean.Plain(s)):lower()
    if s:find("[\128-\255]") then s = s:gsub("[\194-\244][\128-\191]+", FOLD) end
    s = plainNumbers(s)
    c.price = findPrice(s)

    -- a dot between two digits is part of the number: keep it out of the way while the rest become spaces
    s = s:gsub("(%d)%.(%d)", "%1\1%2"):gsub("[^a-z0-9\1\128-\255]+", " "):gsub("\1", ".")
    for word in s:gmatch("[^ ]+") do
        local opening, rest = word:match("^(wt[sbt])(..+)$")
        if opening and not WHOLE[word] then
            n = add(c, n, opening)
            word = rest
        end
        n = add(c, n, word)
    end
    for i = #words, n + 1, -1 do words[i] = nil end
    c.text, c.raw = table.concat(words, " "), raw
    return c
end
