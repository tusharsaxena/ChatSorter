local _, NS = ...
-- modules/Share.lua — NS.Share: the player's rules, tags and lists as one string, and such a string back again. No frame
-- and no client call.
--
-- WHAT IS IN IT. What the player changed or made, and nothing that is as it was shipped, except the tags and lists their
-- rules use: those are only taken where the other side has none like it, as between the two clients. Of a shipped rule or tag
-- only the changed parts are taken over, and of a list the words put in and taken out, so a string from an older version
-- undoes no update. The player's own rules and tags are found again by their name, since their ids mean nothing elsewhere.
--
-- THE STRING is "!ChatSorter:1!", a checksum, "!", and the data in base64, so that nothing in it is a code of the chat or of
-- a web page. NOTHING IN A STRING IS TRUSTED: it is read, never run, everything in it is checked, and Plan answers all that
-- would change before Apply changes it. The format: docs/data-flow.md, "Import and export".
local Share = {}
NS.Share = Share

local L = NS.L

local VERSION = 1
local HEAD = "!ChatSorter:"
-- More than anyone has, and little enough that a hostile string cannot stop the game. A tag has a box of its own on the settings
-- pages, so there may be fewer of those.
local MAX_LENGTH, MAX_ITEMS, MAX_TAGS, MAX_WORDS, MAX_DEPTH = 400000, 2000, 500, 2000, 8
-- What building the rules of one string into the index may cost, in characters of a pattern: well under half a second. A word of a
-- list or of a rule costs about one each time a rule names it, a character class or a repeated character twenty, a group five.
local MAX_WORK = 200000
-- The same for these rules and the ones that are here together: several strings, one after another, could cost any amount.
local MAX_WORK_HERE = 300000
local KINDS = { "tags", "lists", "rules" }      -- in the order they are taken over: a rule needs its tags

-- ---------------------------------------------------------------------------------------------
-- VALUES AS TEXT: s5:words, n12;, T, F, and { key value ... }
-- ---------------------------------------------------------------------------------------------

local function byText(a, b)
    if type(a) == type(b) then return a < b end
    return type(a) == "number"
end

local function write(v, out)
    local kind = type(v)
    if kind == "string" then
        out[#out + 1] = "s" .. #v .. ":" .. v
    elseif kind == "number" then
        out[#out + 1] = "n" .. ("%.14g"):format(v) .. ";"
    elseif kind == "boolean" then
        out[#out + 1] = v and "T" or "F"
    elseif kind == "table" then
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, byText)
        out[#out + 1] = "{"
        for _, k in ipairs(keys) do
            write(k, out)
            write(v[k], out)
        end
        out[#out + 1] = "}"
    end
end

local read

local readers = {
    s = function(s, i)
        local n, from = s:match("^(%d+):()", i + 1)
        n = tonumber(n)
        if not n or from + n - 1 > #s then return nil end
        return s:sub(from, from + n - 1), from + n
    end,
    n = function(s, i)
        local text, after = s:match("^([%d%.e+-]+);()", i + 1)
        local n = tonumber(text)
        if not n then return nil end
        return n, after
    end,
    T = function(_, i) return true, i + 1 end,
    F = function(_, i) return false, i + 1 end,
    ["{"] = function(s, i, depth)
        if depth > MAX_DEPTH then return nil end
        local out = {}
        i = i + 1
        while s:sub(i, i) ~= "}" do
            local k, v
            k, i = read(s, i, depth + 1)
            if k == nil or type(k) == "table" or k ~= k then return nil end
            v, i = read(s, i, depth + 1)
            if v == nil then return nil end
            out[k] = v
        end
        return out, i + 1
    end,
}

-- The value at byte `i` and the byte after it, or nil.
read = function(s, i, depth)
    local reader = readers[s:sub(i, i)]
    if not reader then return nil end
    return reader(s, i, depth)
end

-- ---------------------------------------------------------------------------------------------
-- BYTES AS LETTERS
-- ---------------------------------------------------------------------------------------------

local LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local letter, value = {}, {}
for i = 1, 64 do
    local c = LETTERS:sub(i, i)
    letter[i - 1], value[c:byte()] = c, i - 1
end

local function toLetters(s)
    local out = {}
    for i = 1, #s, 3 do
        local a, b, c = s:byte(i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        out[#out + 1] = letter[math.floor(n / 262144)] .. letter[math.floor(n / 4096) % 64]
            .. (b and letter[math.floor(n / 64) % 64] or "=") .. (c and letter[n % 64] or "=")
    end
    return table.concat(out)
end

local function fromLetters(s)
    s = s:gsub("=+$", "")
    if #s % 4 == 1 then return nil end
    local out = {}
    for i = 1, #s, 4 do
        local n, have = 0, 0
        for k = i, i + 3 do
            local v = value[s:byte(k)]
            if k <= #s then
                if not v then return nil end
                have = have + 1
            end
            n = n * 64 + (v or 0)
        end
        out[#out + 1] = string.char(math.floor(n / 65536), math.floor(n / 256) % 256, n % 256):sub(1, have - 1)
    end
    return table.concat(out)
end

-- Adler-32: enough to tell that a part of the string is missing.
local function checksum(s)
    local a, b = 1, 0
    for i = 1, #s do
        a = (a + s:byte(i)) % 65521
        b = (b + a) % 65521
    end
    return ("%04x%04x"):format(b, a)
end

-- ---------------------------------------------------------------------------------------------
-- GIVING AWAY
-- ---------------------------------------------------------------------------------------------

local FIELDS = { rules = { "name", "enabled", "cond", "tags", "channels", "source", "addons" }, tags = { "name", "color", "icon", "order" } }

local function saved(kind) return NS.World.Db().global.content[kind] end

-- A rule as it is saved. One that rests because its tag was removed is on, and it names that tag still.
local function atHome(rule)
    if not rule.lost then return rule end
    return setmetatable({ enabled = rule.held or rule.enabled, tags = NS.Rules.LastingTags(rule) }, { __index = rule })
end

-- What the string says about one item in use: which part of it is the player's.
local function entryOf(kind, item)
    if kind == "rules" then item = atHome(item) end
    local entry = { id = item.id, shipped = item.shipped }
    local diff = saved(kind)[item.id]
    if kind == "lists" then
        if item.shipped then entry.add, entry.drop = diff and diff.add or {}, diff and diff.drop or {} end
        entry.words = item.words
        return entry
    end
    for _, field in ipairs(FIELDS[kind]) do entry[field] = item[field] end
    if item.shipped and diff then
        entry.set = {}
        for _, field in ipairs(FIELDS[kind]) do
            if diff[field] ~= nil then entry.set[#entry.set + 1] = field end
        end
    end
    return entry
end

-- The tags and lists a rule names, each handed to `need(kind, id)`.
local NO_WORDS = {}
local function eachNeed(rule, need)
    for _, id in ipairs(rule.tags) do need("tags", id) end
    local function row(terms)
        for _, term in ipairs(terms) do
            local name = NS.RuleText.ListName(term)
            if name and not NS.Rules.MeansPrice(name) then need("lists", name) end
        end
    end
    row(rule.cond.none or NO_WORDS)
    for _, terms in ipairs(rule.cond.any or NO_WORDS) do row(terms) end
end

local function chatSettings()
    local out = {}
    for i, tag in ipairs(NS.Rules.All("tags")) do out[i] = { id = tag.id, chat = NS.Judge.TagChat(tag.id) } end
    return out
end

-- Everything the string holds, and how many things that are the player's.
local function collect(withChat)
    local data, n, has = { tags = {}, lists = {}, rules = {} }, 0, { tags = {}, lists = {} }
    for _, kind in ipairs(KINDS) do
        for _, item in ipairs(NS.Rules.All(kind)) do
            if item.changed then
                data[kind][#data[kind] + 1] = entryOf(kind, item)
                n = n + 1
                if has[kind] then has[kind][item.id] = true end
            end
        end
        for _, item in ipairs(NS.Rules.Removed(kind)) do
            data[kind][#data[kind] + 1] = { id = item.id, shipped = true, gone = true }
            n = n + 1
        end
    end
    local function need(kind, id)
        local item = NS.Rules.Get(kind, id)
        if not item or has[kind][item.id] then return end
        has[kind][item.id] = true
        local entry = entryOf(kind, item)
        entry.set, entry.add, entry.drop, entry.needed = nil, nil, nil, true
        data[kind][#data[kind] + 1] = entry
    end
    for _, item in ipairs(NS.Rules.All("rules")) do
        if item.changed then eachNeed(item, need) end
    end
    if withChat then data.chat = chatSettings() end
    return data, n
end

local function key(text) return NS.Clean.Text(text).text end

-- What an item without an id of its own goes by. A rule for addon lines is never the one for players of the same name.
-- No cleaned name holds a colon.
local function nameKey(item)
    local name = key(item.name)
    return item.source and item.source .. ":" .. name or name
end

local checkAll      -- reads what a string holds, below

--- The player's rules, tags and lists as a string, with each tag's chat setting too when `withChat` is set. Nil when
--- there is nothing of the player's in it; nil and a sentence when it is more than Read takes, since a string kept as a
--- backup has to work.
function Share.Export(withChat)
    local data, n = collect(withChat)
    if n == 0 and not withChat then return nil end
    local out = {}
    write(data, out)
    local text = table.concat(out)
    local s = HEAD .. VERSION .. "!" .. checksum(text) .. "!" .. toLetters(text)
    if #s > MAX_LENGTH or not checkAll(data) then return nil, L["You have more rules, tags or words than one string can hold, so nothing can be exported."] end
    return s
end

-- ---------------------------------------------------------------------------------------------
-- READING A STRING. Each checker answers a clean value, or nil for one that is not what it should be.
-- ---------------------------------------------------------------------------------------------

-- Text that goes on the screen, so what could begin a code of the client's is taken out, and so are tabs and the like.
local function aText(v)
    if type(v) ~= "string" or #v > NS.Rules.MAX_TEXT then return nil end
    v = v:gsub("[%z\1-\31|]", " ")
    return v:find("%S") and v or nil
end

local function aList(v, check)
    if type(v) ~= "table" or #v > MAX_WORDS then return nil end
    local out = {}
    for i, x in ipairs(v) do
        out[i] = check(x)
        if out[i] == nil then return nil end
    end
    return out
end

local function texts(v) return aList(v, aText) end

local function aCond(v)
    if type(v) ~= "table" then return nil end
    local none, side = texts(v.none or {}), NS.Side.Tidy(v.side)
    if not none or side ~= v.side then return nil end
    if v.regex ~= nil then
        -- an empty one is a rule that has no pattern yet, which can be saved
        if type(v.regex) ~= "string" or v.regex ~= "" and not NS.Regex.Compile(v.regex) then return nil end
        return NS.Rules.TidyCond({ regex = v.regex, none = none, side = side })
    end
    local any = aList(v.any or {}, texts)
    return any and NS.Rules.TidyCond({ any = any, none = none, side = side }) or nil
end

local CHAT = { show = true, once = true, hide = true, block = true }
local function aChat(v)
    if type(v) ~= "table" or not aText(v.id) or not CHAT[v.chat] then return nil end
    return { id = v.id, chat = v.chat }
end

local function aField(field)
    for _, fields in pairs(FIELDS) do
        for _, name in ipairs(fields) do if name == field then return field end end
    end
end

-- Whether a field that need not be there is not, or was read.
local function maybe(raw, clean) return raw == nil or clean ~= nil end

local checkers = {}

function checkers.tags(v)
    local color = type(v.color) == "string" and v.color:match("^#?%x%x%x%x%x%x$")
    local icon = aText(v.icon)
    if icon and not icon:find("^[Ii]nterface[/\\]") then icon = nil end
    local name = aText(v.name)
    if not name or not maybe(v.color, color) or not maybe(v.icon, icon) then return nil end
    local order = type(v.order) == "number" and v.order > -1e6 and v.order < 1e6 and v.order or nil
    return { name = name, color = color or nil, icon = icon, order = order }
end

function checkers.lists(v)
    return { words = texts(v.words), add = v.add and texts(v.add), drop = v.drop and texts(v.drop) }
end

-- Whose lines a rule looks at: "addon" and the addons it names, if it does, or nothing for players. The first answer is false
-- when that is not what it should be.
local function aSource(v)
    if v.source ~= nil and v.source ~= "addon" then return false end
    local addons = texts(v.addons)
    if not maybe(v.addons, addons) then return false end
    return true, v.source, v.source and addons
end

function checkers.rules(v)
    local name = aText(v.name)
    local cond, tags, channels = aCond(v.cond), texts(v.tags), v.channels and texts(v.channels)
    local ok, source, addons = aSource(v)
    if not (name and cond and tags and ok) or not maybe(v.channels, channels) then return nil end
    if source then channels, cond.side = nil, nil end      -- a rule for addon lines has neither
    return { name = name, enabled = v.enabled ~= false, cond = cond, tags = tags, channels = channels, source = source, addons = addons }
end

local function anEntry(kind, v)
    if type(v) ~= "table" or not aText(v.id) then return nil end
    v.id = aText(v.id)
    local out = v.gone == true and {} or checkers[kind](v)
    if not out or (kind == "lists" and v.gone ~= true and not out.words) then return nil end
    out.id, out.shipped, out.gone, out.needed = v.id, v.shipped == true, v.gone == true or nil, v.needed == true or nil
    if v.set then
        out.set = aList(v.set, aField)
        if not out.set then return nil end
    end
    return out
end

-- In characters of a plain pattern (MAX_WORK). Counts a little too much rather than too little.
local function patternWork(pattern)
    local s = pattern:gsub("\\(.)", function(c) return c:find("[dDwWsS]") and "." or "a" end)
    local _, groups = s:gsub("%(", "")
    local _, classes = s:gsub("%[", "")
    local _, repeats = s:gsub("[^.()%]][*+?{]", "")
    return #pattern + 5 * groups + 20 * (classes + repeats)
end

-- A word or a phrase as it is compared, and how many words it is. One that is plain already is not cleaned.
local scratch
local function measured(term)
    if not term:find("[^a-z0-9]") and not term:find("^wt[sbt]") then return term, 1 end
    scratch = NS.Clean.Text(term, scratch)
    return scratch.text, #scratch.words
end

-- What a row of a rule costs: a word or a phrase its words, a list all that is in it. `sizeOf(name)` answers how many words that will be.
local function rowWork(terms, sizeOf)
    local n = 0
    for _, term in ipairs(terms or NO_WORDS) do
        local name = NS.RuleText.ListName(term)
        n = n + (name and sizeOf(name) or select(2, measured(term)))
    end
    return n
end

local function workOf(rule, sizeOf)
    local cond = rule.cond
    local n = rowWork(cond.none, sizeOf) + (cond.regex and patternWork(cond.regex) or 0)
    for _, terms in ipairs(cond.any or NO_WORDS) do n = n + rowWork(terms, sizeOf) end
    return n
end

-- Adds up the words of a list, each word or phrase of `counted` once.
local function addWords(n, words, counted)
    for _, word in ipairs(words or NO_WORDS) do
        local text, many = measured(word)
        if not counted[text] then n, counted[text] = n + many, true end
    end
    return n
end

-- A function that answers how many words the list with a name will have at the most: those of the string, put together with those put in,
-- and when it is being read those that are here. A shipped one that is removed here counts, since it can come back.
local function listSizes(lists, reading)
    local sent, known = {}, {}
    for _, entry in ipairs(lists) do sent[key(entry.id)] = entry end
    return function(name)
        if not known[name] and NS.Rules.MeansPrice(name) then known[name] = 0 end
        if not known[name] then
            local id = key(name)
            local entry, counted = sent[id] or NO_WORDS, {}
            local here = reading and (NS.Rules.Get("lists", id) or NS.Rules.Shipped("lists", id)) or NO_WORDS
            known[name] = addWords(addWords(addWords(0, here.words, counted), entry.words, counted), entry.add, counted)
        end
        return known[name]
    end
end

-- Whether a rule that is here gets its words from this entry. One of a shipped rule may only name other parts of it.
local function hasNewWords(entry)
    if entry.needed or not entry.set then return not entry.needed end
    for _, field in ipairs(entry.set) do if field == "cond" then return true end end
    return entry.gone == true
end

-- Whether the rules that stay here would cost too much beside those of the string, whose cost is `work`, and with its lists.
local function tooMuchHere(rules, work, sizeOf)
    local here = NS.Rules.All("rules")
    for _, rule in ipairs(here) do work = work + workOf(rule, sizeOf) end
    if work <= MAX_WORK_HERE then return false end
    -- those that the string has a new form of go
    local replaced = {}
    for _, entry in ipairs(rules) do
        local id = entry.shipped and "id " .. entry.id or entry.name and "name " .. nameKey(entry)
        if id and hasNewWords(entry) then replaced[id] = (replaced[id] or 0) + 1 end
    end
    for _, rule in ipairs(here) do
        local id = rule.shipped and "id " .. rule.id or "name " .. nameKey(rule)
        if (replaced[id] or 0) > 0 then
            replaced[id], work = replaced[id] - 1, work - workOf(rule, sizeOf)
        end
    end
    return work > MAX_WORK_HERE
end

-- The entries of one kind, each id once; or nil, and true when nothing is wrong but that it is too much. `hasRoom(entry)` counts one
-- and answers whether that is still within the limits, so no more patterns are compiled than are paid for.
local function entriesOf(kind, raw, hasRoom)
    if type(raw) ~= "table" then return nil end
    local out, seen = {}, {}
    for i, v in ipairs(raw) do
        local entry = anEntry(kind, v)
        local id = entry and (kind == "lists" and key(entry.id) or entry.id)
        if not entry or seen[id] or id == "" then return nil end
        if not hasRoom(entry) then return nil, true end
        out[i], seen[id] = entry, true
    end
    return out
end

-- What a string holds, checked; or nil, and true when there is only too much of it. `reading` is set for one from elsewhere, not for one
-- that is made here.
checkAll = function(data, reading)
    if type(data) ~= "table" then return nil end
    local out, n, work, sizeOf = {}, 0, 0, nil
    local room = {}
    function room.tags() n = n + 1 return n <= MAX_TAGS end
    function room.lists() n = n + 1 return n <= MAX_ITEMS end
    function room.rules(rule)
        n, work = n + 1, work + (rule.cond and workOf(rule, sizeOf) or 0)
        return n <= MAX_ITEMS and work <= MAX_WORK
    end
    for _, kind in ipairs(KINDS) do
        if kind == "rules" then sizeOf = listSizes(out.lists, reading) end
        local entries, tooMuch = entriesOf(kind, data[kind], room[kind])
        if not entries then return nil, tooMuch end
        out[kind] = entries
    end
    if reading and #out.lists + #out.rules > 0 and tooMuchHere(out.rules, work, sizeOf) then return nil, true end
    if data.chat ~= nil then
        out.chat = aList(data.chat, aChat)
        if not out.chat then return nil end
    end
    return out
end

--- Read a string. Answers what it holds, for Plan and Apply, or nil and a sentence saying what is wrong.
function Share.Read(s)
    s = type(s) == "string" and s:gsub("%s+", "") or ""
    if s == "" then return nil, L["Paste a string here first."] end
    if #s > MAX_LENGTH then return nil, L["This string is too long to be from Chat Sorter."] end
    local version, sum, letters = s:match("^" .. HEAD .. "(%d+)!(%x+)!(.+)$")
    if not version then return nil, L["This is no Chat Sorter string. It has to begin with %s."]:format(HEAD) end
    if tonumber(version) > VERSION then return nil, L["This string is from a newer version of Chat Sorter. Update the addon first."] end
    local text = fromLetters(letters)
    if not text or checksum(text) ~= sum then return nil, L["A part of this string is missing. Copy all of it again."] end
    local raw, after = read(text, 1, 1)
    local data, tooMuch
    if after == #text + 1 then data, tooMuch = checkAll(raw, true) end
    if tooMuch then return nil, L["This string holds more than Chat Sorter takes over at once, so nothing was changed."] end
    if not data then return nil, L["This string holds something Chat Sorter cannot use, so nothing was changed."] end
    return data
end

-- ---------------------------------------------------------------------------------------------
-- WHAT WOULD CHANGE. Every entry of a string becomes a step { kind, what, name, more, id, item, reset } or none:
-- `what` is "new", "changed", "back", "removed" or "chat"; `item` is what to save, and `reset` puts a removed
-- shipped one back before that. `unsaved` is true when the rule editor has changes to it that are not saved: they go, since
-- saving them later would put the old rule back.
-- ---------------------------------------------------------------------------------------------

local byName = {}      -- kind -> whose lines and the name as cleaned -> the items in use with it that no entry has taken yet, for one plan

local function find(kind, entry)
    if not byName[kind] then
        byName[kind] = {}
        for _, item in ipairs(NS.Rules.All(kind)) do
            local text = item.name and nameKey(item)
            -- a shipped rule goes by its id alone, and must not stand in front of one of the player's with its name
            if text and not (kind == "rules" and item.shipped) then
                byName[kind][text] = byName[kind][text] or {}
                table.insert(byName[kind][text], item)
            end
        end
    end
    local items = byName[kind][nameKey(entry)]
    return items and table.remove(items, 1)
end

local function removed(kind, id)
    for _, item in ipairs(NS.Rules.Removed(kind)) do if item.id == id then return item end end
end

-- What this side has for an entry: the item in use, or one that was removed, which the second answer says.
local function here(kind, entry)
    if kind == "lists" then
        local id = key(entry.id)
        local item = NS.Rules.Get("lists", id)
        if item then return item end
        return removed("lists", id), true
    end
    if entry.shipped then
        local item = NS.Rules.Get(kind, entry.id)
        if item and item.shipped then return item end
        item = removed(kind, entry.id)
        if item then return item, true end
        if kind == "rules" then return nil end
    end
    return find(kind, entry)
end

local FIELD_NAMES = {
    name = L["name"], enabled = L["on or off"], cond = L["words"], tags = L["tags"], channels = L["channels"],
    source = L["whose lines"], addons = L["addons"], color = L["color"], icon = L["icon"], order = L["place"],
}

local function sorted(list)
    local out = {}
    for i, v in ipairs(list or {}) do out[i] = v end
    table.sort(out)
    return out
end

local UNORDERED = { tags = true, channels = true, addons = true }
local function sameField(field, a, b)
    if UNORDERED[field] then a, b = sorted(a), sorted(b) end
    return NS.Rules.Same(a, b)
end

-- The parts of an entry that are to be taken over from it.
local function partsOf(kind, entry, item)
    if entry.needed then return {} end
    if entry.shipped and entry.set and item.shipped then return entry.set end
    -- a tag of the player's with the name of a shipped one here is that tag, and keeps its look
    if kind == "tags" and (item.shipped or entry.shipped) then return {} end
    if kind == "tags" then return { "name", "color", "icon" } end
    return FIELDS[kind]
end

local function planNew(kind, entry, plan)
    if kind == "rules" and entry.shipped then
        plan.others = plan.others + 1      -- a shipped rule of the other client
        return
    end
    local new = { name = entry.name, color = entry.color, icon = entry.icon, order = entry.order,
                  enabled = entry.enabled, cond = entry.cond, tags = entry.tags, channels = entry.channels,
                  source = entry.source, addons = entry.addons }
    return { kind = kind, what = "new", name = entry.name, item = new }
end

-- An item to change: a copy of the one in use, or of a removed one as it came.
local function toChange(kind, item, gone)
    if not gone then return NS.Rules.Copy(kind, item.id) end
    local out = { id = item.id }
    for _, field in ipairs(FIELDS[kind]) do out[field] = item[field] end
    return out
end

-- What goes with a field of a rule that is resting: it is on or off, or has its tags, as the string says.
local GOES_WITH = { enabled = "held", tags = "lost" }

local function planItem(kind, entry, plan)
    local item, gone = here(kind, entry)
    if not item then return planNew(kind, entry, plan) end
    local out, more = toChange(kind, item, gone), {}
    local now = kind == "rules" and atHome(out) or out
    for _, field in ipairs(partsOf(kind, entry, item)) do
        if not sameField(field, now[field], entry[field]) then
            out[field] = entry[field]
            if GOES_WITH[field] then out[GOES_WITH[field]] = nil end
            more[#more + 1] = FIELD_NAMES[field]
        end
    end
    if not gone and #more == 0 then return { id = item.id } end
    return { kind = kind, what = gone and "back" or "changed", name = item.name, more = table.concat(more, ", "), id = item.id,
             item = #more > 0 and out or nil, reset = gone }
end

-- The words of `words` that are, or are not, in `other`.
local function wordsIn(words, other, wanted)
    local has, out = {}, {}
    for _, word in ipairs(other) do has[key(word)] = true end
    for _, word in ipairs(words) do
        if (has[key(word)] == true) == wanted then out[#out + 1] = word end
    end
    return out
end

local function listMore(add, drop)
    local more = {}
    if #add > 0 then more[1] = L["adds %s"]:format(table.concat(add, ", ")) end
    if #drop > 0 then more[#more + 1] = L["takes out %s"]:format(table.concat(drop, ", ")) end
    return table.concat(more, "; ")
end

local function planList(entry)
    local item, gone = here("lists", entry)
    if not item then
        return { kind = "lists", what = "new", name = entry.id, item = { id = entry.id, words = entry.words } }
    end
    local add, drop = {}, {}
    if not entry.needed then
        add = wordsIn(entry.shipped and item.shipped ~= false and entry.add or entry.words, item.words, false)
        drop = wordsIn(entry.drop or {}, item.words, true)
    end
    if not gone and #add + #drop == 0 then return { id = item.id } end
    local words = wordsIn(item.words, drop, false)
    for _, word in ipairs(add) do words[#words + 1] = word end
    return { kind = "lists", what = gone and "back" or "changed", name = item.id, more = listMore(add, drop), id = item.id,
             item = #add + #drop > 0 and { id = item.id, words = words } or nil, reset = gone }
end

local function planGone(kind, entry)
    local item = NS.Rules.Get(kind, entry.id)
    if not (item and item.shipped) then return end
    return { kind = kind, what = "removed", name = item.name or item.id, id = item.id }
end

-- The rules of a string name tags by the ids of where it was made. NEW marks one that has no id here yet. A shipped tag that is
-- removed there has no entry of its own: a rule keeps it here too, and gets it once it is put back.
local NEW = "new:"
local function translate(ids, map)
    local out = {}
    for _, id in ipairs(ids) do
        out[#out + 1] = map[id] or NS.Rules.Shipped("tags", id) and id or nil
    end
    return out
end

local function planChat(data, map, plan)
    for _, row in ipairs(data.chat) do
        local id = map[row.id] or (NS.Rules.Get("tags", row.id) and row.id)
        -- a removed one that this string puts back has its name and its setting still
        local tag = id and (NS.Rules.Get("tags", id) or removed("tags", id))
        local now = tag and NS.Judge.ChatOf(tag) or NS.SHIPPED.newTag.chat
        if id and now ~= row.chat then
            plan.steps[#plan.steps + 1] = { kind = "chat", what = "chat", id = id, chat = row.chat, now = now,
                                            name = tag and tag.name or map["name:" .. id] }
        end
    end
end

-- Player's own ids mean nothing here, so only a shipped tag may go by its id when the string has no entry for it.
local function ownChat(data)
    local out, shipped = {}, {}
    for _, entry in ipairs(data.tags) do shipped[entry.id] = true end
    for _, row in ipairs(data.chat or {}) do
        if shipped[row.id] or not row.id:find("^p%d+$") then out[#out + 1] = row end
    end
    return { chat = out }
end

--- What taking over a string's content would change: { steps, others, price }. Nothing is changed. `others` counts the changed
--- shipped rules this client does not have, and `price` is true when a list is left out because {price} is no list
--- (NS.Rules.NameProblem). The chat settings are left out unless `withChat` is set.
function Share.Plan(data, withChat)
    local plan, map = { steps = {}, others = 0 }, {}
    byName = {}
    local function add(step)
        if step and step.what then
            plan.steps[#plan.steps + 1] = step
            step.unsaved = step.id ~= nil and NS.Draft.IsChanged(step.kind, step.id) or nil
        end
        return step
    end
    local takeOver = {}
    function takeOver.tags(entry)
        local step = add(planItem("tags", entry, plan))
        map[entry.id] = step.id or NEW .. entry.id
        if not step.id then
            step.from = entry.id
            map["name:" .. NEW .. entry.id] = step.name
        end
    end
    function takeOver.lists(entry)
        if NS.Rules.MeansPrice(entry.id) then plan.price = true else add(planList(entry)) end
    end
    function takeOver.rules(entry)
        local own = {}
        for k, v in pairs(entry) do own[k] = v end
        own.tags = translate(entry.tags, map)
        add(planItem("rules", own, plan))
    end
    for _, kind in ipairs(KINDS) do
        for _, entry in ipairs(data[kind]) do
            if entry.gone then add(planGone(kind, entry)) else takeOver[kind](entry) end
        end
    end
    if withChat then planChat(ownChat(data), map, plan) end
    return plan
end

-- `all` is what NS.Rules.Together hands out.
local function applyStep(all, step, made)
    if step.what == "removed" then return all.Remove(step.kind, step.id) end
    if step.reset then all.Reset(step.kind, step.id) end
    if not step.item then return end
    if step.kind == "rules" then
        for i, id in ipairs(step.item.tags) do step.item.tags[i] = made[id] or id end
    end
    local id = all.Save(step.kind, step.item)
    if step.from then made[NEW .. step.from] = id end
end

--- Take over a string's content, all of it or, when anything goes wrong on the way, nothing. Answers how many things changed.
function Share.Apply(data, withChat)
    local plan, made = Share.Plan(data, withChat), {}
    NS.Rules.Together(function(all)
        for _, step in ipairs(plan.steps) do if step.kind ~= "chat" then applyStep(all, step, made) end end
    end)
    -- a setting is for a tag that is there by now
    for _, step in ipairs(plan.steps) do
        if step.kind == "chat" then NS.Judge.SetTagChat(made[step.id] or step.id, step.chat) end
        if step.unsaved then NS.Draft.DropSaved(step.kind, step.id) end
    end
    NS.Debug("Rules", "import: %d changes", #plan.steps)
    return #plan.steps
end

-- ---------------------------------------------------------------------------------------------
-- IN WORDS
-- ---------------------------------------------------------------------------------------------

local WHAT = {
    tags  = { new = L["New tag: %s"], changed = L["Tag %s"], back = L["Puts back the tag %s"], removed = L["Removes the tag %s"] },
    lists = { new = L["New list: %s"], changed = L["List %s"], back = L["Puts back the list %s"], removed = L["Removes the list %s"] },
    rules = { new = L["New rule: %s"], changed = L["Rule %s"], back = L["Puts back the rule %s"], removed = L["Removes the rule %s"] },
    chat  = { chat = L["In chat, %s"] },
}

--- What a chat setting is called.
Share.CHAT_NAMES = { show = L["Show"], once = L["Show once"], hide = L["Hide"], block = L["Block"] }

--- One step of a plan as a line for the player.
function Share.StepText(step)
    local text = WHAT[step.kind][step.what]:format(step.name)
    if step.kind == "chat" then
        return text .. ": " .. L["%s instead of %s"]:format(Share.CHAT_NAMES[step.chat], Share.CHAT_NAMES[step.now])
    end
    if step.more and step.more ~= "" then text = text .. ": " .. step.more end
    return step.unsaved and text .. " " .. L["(your unsaved changes to it are lost)"] or text
end
