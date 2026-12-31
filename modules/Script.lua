local _, NS = ...
-- modules/Script.lua — which script a message is in: Cyrillic, Chinese, Korean or Japanese, when enough of its letters are.
-- Pure: no client call and no frame. It tells scripts, not languages.
--
-- The caller has already turned away a secret value (NS.Compat.IsSecret); this file reads what it is given.
local Script = {}
NS.Script = Script

local L = NS.L

--- The scripts, in the order they are listed in. Also the names of their switches in `profile.languages`.
Script.KEYS = { "cyrillic", "chinese", "korean", "japanese" }

--- With fewer letters than this of the scripts that are on, a message is left alone. Only a letter beside another one is
--- counted for it: a face such as (ﾉ◕ヮ◕)ﾉ is drawn with single ones.
Script.LEAST = 3

--- What the player calls each of them.
Script.NAMES = { cyrillic = L["Cyrillic"], chinese = L["Chinese"], korean = L["Korean"], japanese = L["Japanese"] }

--- The script a game client in this language is itself in, or nil.
function Script.OwnKey(locale) return locale and NS.Constants.OWN_SCRIPT[locale] end

-- What the characters outside ASCII are, by their numbers, in order: { first, last, kind }. The kind is one of the four that
-- are looked for, or "none" for what is no letter: signs, numbers, emoji, marks that stand on a letter, and characters nobody
-- sees. A character in no row is a letter of some other script.
local RANGES = {
    { 0x0080, 0x00BF, "none" }, { 0x00D7, 0x00D7, "none" }, { 0x00F7, 0x00F7, "none" },
    { 0x0300, 0x036F, "none" },
    { 0x0400, 0x0481, "cyrillic" }, { 0x0482, 0x0489, "none" }, { 0x048A, 0x052F, "cyrillic" },
    { 0x1100, 0x115E, "hangul" }, { 0x115F, 0x1160, "none" }, { 0x1161, 0x11FF, "hangul" },
    { 0x2000, 0x2BFF, "none" }, { 0x2E00, 0x303F, "none" },
    { 0x3040, 0x3098, "kana" }, { 0x3099, 0x309C, "none" }, { 0x309D, 0x309F, "kana" },
    { 0x30A0, 0x30A0, "none" }, { 0x30A1, 0x30FA, "kana" }, { 0x30FB, 0x30FB, "none" }, { 0x30FC, 0x30FF, "kana" },
    { 0x3130, 0x3163, "hangul" }, { 0x3164, 0x3164, "none" }, { 0x3165, 0x318F, "hangul" },
    { 0x31F0, 0x31FF, "kana" }, { 0x3200, 0x33FF, "none" },
    { 0x3400, 0x4DBF, "han" }, { 0x4DC0, 0x4DFF, "none" },
    -- 彡 is a stroke in faces, and next to never a word
    { 0x4E00, 0x5F60, "han" }, { 0x5F61, 0x5F61, "none" }, { 0x5F62, 0x9FFF, "han" },
    { 0xAC00, 0xD7AF, "hangul" }, { 0xD800, 0xF8FF, "none" }, { 0xF900, 0xFAFF, "han" },
    { 0xFE00, 0xFE6F, "none" }, { 0xFEFF, 0xFF20, "none" }, { 0xFF3B, 0xFF40, "none" }, { 0xFF5B, 0xFF65, "none" },
    { 0xFF66, 0xFF9D, "kana" }, { 0xFF9E, 0xFFA0, "none" }, { 0xFFE0, 0xFFFF, "none" },
    { 0x1F000, 0x1FFFF, "none" }, { 0x20000, 0x323AF, "han" }, { 0x323B0, 0x1FFFFF, "none" },
}

local function kindOf(code)
    local low, high = 1, #RANGES
    while low <= high do
        local mid = math.floor((low + high) / 2)
        local range = RANGES[mid]
        if code < range[1] then
            high = mid - 1
        elseif code > range[2] then
            low = mid + 1
        else
            return range[3]
        end
    end
    return "other"
end

-- The rest of a character: `n` more bytes after the one at `at`, whose own share of the number is `code`. nil when one is
-- missing.
local function rest(s, at, code, n)
    for i = at + 1, at + n do
        local byte = s:byte(i)
        if not byte or byte < 0x80 or byte > 0xBF then return nil end
        code = code * 64 + byte - 0x80
    end
    return code, at + n + 1
end

-- The number of the character at `at`, and where the next one starts. A byte that belongs to none is passed over, with nil.
local function charAt(s, at)
    local a = s:byte(at)
    local code, after
    if a < 0x80 then return a, at + 1 end
    if a >= 0xF0 and a <= 0xF4 then
        code, after = rest(s, at, a - 0xF0, 3)
    elseif a >= 0xE0 and a <= 0xEF then
        code, after = rest(s, at, a - 0xE0, 2)
    elseif a >= 0xC2 and a <= 0xDF then
        code, after = rest(s, at, a - 0xC0, 1)
    end
    return code, after or at + 1
end

local function isLatin(code) return code >= 0x41 and code <= 0x5A or code >= 0x61 and code <= 0x7A end

-- How many letters of each kind a text has, in `count`, and how many of the four's stand beside another of them, in
-- `joined`. Both are filled again each time.
local count, joined = {}, {}
local function clear(t) t.cyrillic, t.han, t.kana, t.hangul, t.other, t.none = 0, 0, 0, 0, 0, 0 end

local function tally(s)
    clear(count)
    clear(joined)
    local at, before, noted = 1, nil, false       -- the letter of the four just before, and whether it is in `joined`
    while at <= #s do
        local code, after = charAt(s, at)
        if code then
            local kind = code >= 0x80 and kindOf(code) or isLatin(code) and "other" or "none"
            count[kind] = count[kind] + 1
            if kind == "other" or kind == "none" then
                before = nil
            else
                if before then
                    if not noted then joined[before] = joined[before] + 1 end
                    joined[kind] = joined[kind] + 1
                end
                before, noted = kind, before ~= nil
            end
        end
        at = after
    end
end

-- The lowest byte that starts a character of the four scripts is 0xD0.
local MAYBE = "[\208-\255]"

-- A link's name is in the client's language and not the sender's words, so it counts only with a letter of the four.
local function linkName(name)
    if not name:find(MAYBE) then return " " end
    tally(name)
    return count.cyrillic + count.han + count.kana + count.hangul > 0 and " " .. name .. " " or " "
end

local function noName() return " " end

-- A Chinese character, a kana or a Korean syllable says more than one Latin letter does.
local HEAVY = 2

-- The letters of each script, by its key, out of `count` or `joined`, in a table that is filled again for every message.
-- Chinese and Japanese share their characters: beside kana they are Japanese.
local letters = {}
local function byScript(from, japanese)
    letters.cyrillic, letters.korean = from.cyrillic, from.hangul
    letters.chinese = japanese and 0 or from.han
    letters.japanese = japanese and from.kana + from.han or 0
end

-- Whether the scripts that are on have their share of what was counted last, and the largest of them.
local function weigh(conf, japanese)
    local all, on, most, best = count.other, 0, 0, nil
    byScript(count, japanese)
    for _, key in ipairs(Script.KEYS) do
        local n = letters[key]
        local weight = key == "cyrillic" and n or n * HEAVY
        all = all + weight
        if conf[key] then
            on = on + weight
            if weight > most then best, most = key, weight end
        end
    end
    -- the hair is for a share that was reached by adding steps
    return on >= all * conf.share - 1e-6, best, all
end

local function isEnough(conf, japanese)
    local n = 0
    byScript(joined, japanese)
    for _, key in ipairs(Script.KEYS) do
        if conf[key] then n = n + letters[key] end
    end
    return n >= Script.LEAST
end

--- The script of a message, one of Script.KEYS, or nil: the largest of those that are on in `conf` (`profile.languages`), when
--- together they are at least `conf.share` of its letters. Links never do it alone when the sender wrote words as well:
--- those have to reach the share by themselves too.
function Script.Of(raw, conf)
    if type(raw) ~= "string" or not raw:find(MAYBE) then return nil end
    tally(NS.Clean.Plain(raw, linkName))
    local japanese = count.kana > 0
    local reached, best = weigh(conf, japanese)
    if not reached or not isEnough(conf, japanese) then return nil end
    if raw:find("|H", 1, true) then
        tally(NS.Clean.Plain(raw, noName))
        local own, _, all = weigh(conf, japanese)
        if all > 0 and not own then return nil end
    end
    return best
end
