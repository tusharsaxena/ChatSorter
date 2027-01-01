local _, NS = ...
-- modules/Learn.lua — learning mode: finds messages that keep coming and that no rule matches, and suggests a rule.
-- It never adds a rule, hides a line or changes a tag by itself. How it decides: docs/data-flow.md, "Learning".
--
-- TWO HALVES. See counts one message and has to be cheap: it runs inside the client's chat code. Step looks through what
-- was counted, a little at a time, on a timer and out of combat.
--
-- NO SENDER IS EVER SAVED: who said what stays in this file's own tables. `global.learned` holds phrases, times and the
-- suggestions, whose examples have the sender's name taken out.
--
-- THE ONE WRITER of `global.learned`, and of `global.learn.on` through SetOn (architecture-§5).
local Learn = {}
NS.Learn = Learn

local L = NS.L
local Compat, Perf = NS.Compat, NS.Perf

--- How many different messages, phrases and open suggestions are held at most.
Learn.MAX_HELD = 500
Learn.MAX_PHRASES = 2000
Learn.MAX_OPEN = 10
--- How often suggestions are looked for, in seconds, and how long one step may take, in milliseconds.
Learn.EVERY = 60
Learn.STEP_MS = 1
--- What each limit may be. The defaults are in defaults/Profile.lua, under `global.learn`.
Learn.LIMITS = {
    adRepeats = { 2, 20 }, adWithin = { 600, 86400 },
    phraseMessages = { 3, 50 }, phrasePlayers = { 2, 20 }, phraseWithin = { 3600, 604800 },
}
local LIMITS = Learn.LIMITS

local SAME = 0.8             -- the share of the words two messages have in common to be nearly the same
local LOOK_BACK = 10         -- how many of a sender's latest messages a new one is compared with
local ROOM = 200             -- how many phrases the clean-up makes room for
local MAX_LATER = 50         -- how many "not now" answers are remembered
local MAX_CANDIDATES = 40    -- how many phrases are looked at closely in one go
local MAX_SPELLINGS = 4
local EXAMPLES = 3

local function learned() return NS.World.Db().global.learned end

--- Whether learning is on: the player's setting, also during a demo.
function Learn.IsOn() return NS.db.global.learn.on ~= false end

-- Whether it is on here: a demo learns whatever the setting says (core/World.lua).
local function isOn() return NS.World.Db().global.learn.on ~= false end

--- The five limits in force: the settings, each kept within its range, and never more players than messages.
function Learn.Limits()
    local out = {}
    for key, range in pairs(LIMITS) do
        local value = tonumber(NS.World.Db().global.learn[key]) or NS.defaults.global.learn[key]
        out[key] = math.max(range[1], math.min(range[2], value))
    end
    out.phrasePlayers = math.min(out.phrasePlayers, out.phraseMessages)
    return out
end

-- ---------------------------------------------------------------------------------------------
-- WORDS. What each word of a message is: "opening", "price", "number", "name" (the sender's own), "stop" for one that
-- says nothing about the message, or "core".
-- ---------------------------------------------------------------------------------------------

local OPENING = { wts = true, wtb = true, wtt = true, lf = true, lfm = true, lfg = true, lfw = true }
local UNITS = { g = true, gold = true, k = true, kg = true, s = true, silver = true }

local STOP = {}
for word in ([[
    a an the this that these those it its i im me my mine we us our you your youre u ur he him his she her they them their
    and or but if so then than as of in on at to for from by with without into over up down out off about near per via
    is isnt am are arent was were be been being do does did dont didnt has have had can cant could will wont would should may might must
    not no yes yeah yep nope ok okay just only also too very really much many more most some any every each all both other
    what when where which who whom whose why how here there now today tonight tomorrow again still ever never always
    get got go going goes gone come coming know think see seen look looking want wants need needs like make made let lets one two
    say said tell ask take give good great nice best bad new old big small lot lots thing things time way back
    don doesn didn isn aren wasn won couldn shouldn ll ve re
    anyone anybody someone somebody everyone everybody people guys guy man dude bro
    hi hey hello morning evening night bye thanks thank thx ty please pls plz sorry welcome gz grats lol lmao haha rofl wtf omg
    im ive thats whats theres theyre whos lets wasnt werent havent wouldnt couldnt shouldnt wanna gonna keen yall dunno idk tbh nah yea lads heaps
    kill quest quests weekly level lvl layer layers layered buff channel spam trainer horde alliance camped hour hours min mins minutes soon week
    starting real maybe probably literally
    free cheap fast quick price prices cost costs pst pm msg whisper whispers dm inv invite tip tips have mats online
]]):gmatch("%S+") do STOP[word] = true end

-- `name` is the words of the sender's name, cleaned: one on Retail, two on WoW Forever, where players also go by either.
-- A longer word that holds one counts too, as in "zanbros".
local function isName(word, name)
    for i = 1, #name do
        local part = name[i]
        if word == part or #part >= 4 and word:find(part, 1, true) then return true end
    end
    return false
end

local function isOpening(word) return OPENING[word] or word:find("^lf%dm?$") ~= nil end

local function classOf(words, i, price, name)
    local word = words[i]
    if isOpening(word) then return "opening" end
    if isName(word, name) then return "name" end
    if word:find("^%d") then
        if price and (word:find("^%d[%d%.]*k?[gks]$") or word:find("^%d+g%d+s$")) then return "price" end
        if word:find("^%d[%d%.]*%a?%a?$") then return "number" end
    end
    if STOP[word] or #word < 2 then return "stop" end
    return "core"
end

local classes = {}      -- filled again for every message

-- Fills `classes`; answers whether the message has an opening word or a price.
local function classify(c, name)
    local words, sign = c.words, c.price ~= nil
    for i = 1, #words do
        local class = classOf(words, i, c.price, name)
        if c.price and UNITS[words[i]] and classes[i - 1] == "number" then
            class, classes[i - 1] = "price", "price"      -- "2 g"
        end
        classes[i], sign = class, sign or class == "opening"
    end
    for i = #words + 1, #classes do classes[i] = nil end
    return sign
end

-- Whether word i stands after an opening word or beside a price. A count between them, "wts 5 sample", does not matter.
local function isNear(i)
    local before = i - 1
    while classes[before] == "number" do before = before - 1 end
    return classes[before] == "opening" or classes[before] == "price" or classes[i + 1] == "price"
end

-- ---------------------------------------------------------------------------------------------
-- THE PHRASES, counted: `learned.phrases[phrase]` holds the latest times it was said, oldest first. A phrase gets there
-- the second time it turns up in the latest messages; until then only the number of its message is noted, so that the
-- many phrases said once do not push out the ones worth counting.
-- ---------------------------------------------------------------------------------------------

local MAX_TIMES, MAX_PEOPLE = LIMITS.phraseMessages[2], LIMITS.phrasePlayers[2]
local GENERATION = 250                 -- a phrase said once is forgotten after 250 to 500 messages

local phrases, phraseCount             -- the saved table, once counted
local serial = 0                       -- the number of the message at hand
local saidAt, saidBy = {}, {}          -- of the latest messages, by serial
local once, onceOld = {}, {}           -- phrase -> serial
local live = {}                        -- phrase -> { serial, n, who = { [guid] = time } }, for this session

local function openPhrases()
    local saved = learned().phrases
    if saved ~= phrases then
        phrases, phraseCount = saved, 0
        for _ in pairs(saved) do phraseCount = phraseCount + 1 end
    end
end

local function forget(phrase)
    phrases[phrase], live[phrase] = nil, nil
    phraseCount = phraseCount - 1
end

local function noteSender(seen, guid, at)
    if not seen.who[guid] then
        if seen.n >= MAX_PEOPLE then
            local oldest
            for who, when in pairs(seen.who) do
                if not oldest or when < seen.who[oldest] then oldest = who end
            end
            seen.who[oldest], seen.n = nil, seen.n - 1
        end
        seen.n = seen.n + 1
    end
    seen.who[guid] = at
end

local function notePhrase(phrase, guid, now)
    local times, seen = phrases[phrase], live[phrase]
    if seen and seen.serial == serial then return end
    if not times then
        local first = once[phrase] or onceOld[phrase]
        if first == serial then return end
        if not first or phraseCount >= Learn.MAX_PHRASES then
            once[phrase] = serial
            return
        end
        local slot = first % (2 * GENERATION)
        times, phraseCount = { saidAt[slot] }, phraseCount + 1
        phrases[phrase], seen = times, { n = 0, who = {} }
        live[phrase] = seen
        noteSender(seen, saidBy[slot], saidAt[slot])
    elseif not seen then
        seen = { n = 0, who = {} }
        live[phrase] = seen
    end
    seen.serial = serial
    if #times >= MAX_TIMES then table.remove(times, 1) end
    times[#times + 1] = now
    noteSender(seen, guid, now)
end

-- Every phrase of one to three words that starts and ends with a word worth looking for. It may start with an opening
-- word, and holds no number, price or name of the sender.
local function countPhrases(words, guid, now)
    openPhrases()
    serial = serial + 1
    local slot = serial % (2 * GENERATION)
    saidAt[slot], saidBy[slot] = now, guid
    if serial % GENERATION == 0 then once, onceOld = {}, once end
    for i = 1, #words do
        local class = classes[i]
        if class == "core" and isNear(i) then notePhrase(words[i], guid, now) end
        if class == "core" or class == "opening" then
            local phrase = words[i]
            for j = i + 1, math.min(i + 2, #words) do
                if classes[j] ~= "core" and classes[j] ~= "stop" then break end
                phrase = phrase .. " " .. words[j]
                if classes[j] == "core" then notePhrase(phrase, guid, now) end
            end
        end
    end
end

-- ---------------------------------------------------------------------------------------------
-- THE MESSAGES HELD, for this session only. What a sender says again is one entry with its times. An entry has the
-- fields of a cleaned message, so the rules can look at it: { text, words, set, price } and raw, sender, name (its words),
-- guid, channel, times (the latest), n (how often), last, different (how many different words), stays (the words that were
-- there every time), sign (it has an opening word or a price) and repeated (it was once said often enough to be an ad).
-- ---------------------------------------------------------------------------------------------

local MAX_REPEATS = LIMITS.adRepeats[2]
local held, bySender = {}, {}          -- all entries; and by guid

local function removeFrom(list, entry)
    for i = #list, 1, -1 do
        if list[i] == entry then return table.remove(list, i) end
    end
end

local function drop(entry)
    removeFrom(held, entry)
    local list = bySender[entry.guid]
    if not list then return end
    removeFrom(list, entry)
    if #list == 0 then bySender[entry.guid] = nil end
end

local function dropOldest()
    local oldest = held[1]
    for _, entry in ipairs(held) do
        if entry.last < oldest.last then oldest = entry end
    end
    drop(oldest)
end

local function countDifferent(set)
    local n = 0
    for _ in pairs(set) do n = n + 1 end
    return n
end

local function findRepeat(guid, c, different)
    local list = bySender[guid] or {}
    for i = #list, math.max(1, #list - LOOK_BACK + 1), -1 do
        local entry = list[i]
        if entry.text == c.text or NS.Clean.Likeness(entry.set, entry.different, c.set, different) >= SAME then return entry end
    end
end

-- The cleaned message is copied: its tables are filled again for the next line.
local function copyInto(entry, c, different)
    entry.text, entry.price, entry.different, entry.words, entry.set = c.text, c.price, different, {}, {}
    for i, word in ipairs(c.words) do entry.words[i], entry.set[word] = word, true end
end

local function hold(msg, c, name, sign, now)
    local different = countDifferent(c.set)
    local entry = findRepeat(msg.guid, c, different)
    if not entry then
        if #held >= Learn.MAX_HELD then dropOldest() end
        entry = { guid = msg.guid, name = name, times = {}, n = 0, stays = {} }
        copyInto(entry, c, different)
        for word in pairs(entry.set) do entry.stays[word] = true end
        held[#held + 1] = entry
        bySender[msg.guid] = bySender[msg.guid] or {}
        table.insert(bySender[msg.guid], entry)
    elseif entry.text ~= c.text then
        copyInto(entry, c, different)
        for word in pairs(entry.stays) do
            if not entry.set[word] then entry.stays[word] = nil end
        end
    end
    entry.raw, entry.sender, entry.channel, entry.sign = msg.raw, msg.sender, msg.channel, sign
    if #entry.times >= MAX_REPEATS then table.remove(entry.times, 1) end
    entry.times[#entry.times + 1] = now
    entry.n, entry.last = entry.n + 1, now
end

local PUBLIC = { general = true, trade = true, services = true, lfg = true, say = true, yell = true }

local function isPublic(channel)
    return type(channel) == "string" and (PUBLIC[channel] or channel:sub(1, 1) == "#")
end

local MAX_NAMES = 1000
local names, nameCount = {}, 0      -- sender as the client wrote it -> the words of the name, so a busy channel builds none twice

local function nameOf(sender)
    if type(sender) ~= "string" then return {} end
    local name = names[sender]
    if not name then
        if nameCount >= MAX_NAMES then names, nameCount = {}, 0 end
        name = NS.Clean.Text(sender:match("^[^%-]*")).words
        names[sender], nameCount = name, nameCount + 1
    end
    return name
end

--- Count a message no rule matched. `cleaned` may be used again by the caller. Only public chat by someone the player
--- does not know is counted.
function Learn.See(msg, cleaned)
    if not isOn() or msg.kind ~= "chat" or not isPublic(msg.channel) or #cleaned.words == 0 then return end
    if Compat.KnownSender(msg.guid) then return end      -- no guid is "unsure", so there is one from here on
    local now = Compat.ServerTime()
    local name = nameOf(msg.sender)
    local sign = classify(cleaned, name)
    hold(msg, cleaned, name, sign, now)
    countPhrases(cleaned.words, msg.guid, now)
end

-- ---------------------------------------------------------------------------------------------
-- THE OPEN SUGGESTIONS: saved, or, when ads are kept for this session only, in a table that is not
-- ---------------------------------------------------------------------------------------------

local sessionOpen = {}

local function openList()
    local saved, brief = learned().open, NS.World.Db().global.keep == 0
    local home, other = brief and sessionOpen or saved, brief and saved or sessionOpen
    while #other > 0 do home[#home + 1] = table.remove(other, 1) end
    return home
end

local function announce(id) NS.bus:SendMessage(NS.MSG.SUGGESTIONS_CHANGED, id) end

local function strength(s) return s.caught - s.alsoCatches end

local function strongestFirst(a, b)
    if strength(a) ~= strength(b) then return strength(a) > strength(b) end
    return a.id < b.id
end

-- Whether what was last said then is older than ads are kept.
local function isTooOld(last, now)
    local keep = NS.World.Db().global.keep
    return keep ~= 0 and now - last > keep
end

local function expire(now)
    local open, gone = openList(), false
    for i = #open, 1, -1 do
        if isTooOld(open[i].last, now) then
            table.remove(open, i)
            gone = true
        end
    end
    if gone then announce() end
end

--- After the player changed how long ads are kept (NS.Store.ApplyKeep): open suggestions that are older go, and with "this
--- session only" none stays saved.
Learn.ApplyKeep = expire

-- ---------------------------------------------------------------------------------------------
-- LOOKING FOR SUGGESTIONS. All of this runs in a coroutine that Step resumes; `pause` is where it may stop, so nothing
-- may be walked with pairs over a table that See writes to.
-- ---------------------------------------------------------------------------------------------

local deadline = 0

local function pause()
    if debugprofilestop() >= deadline then coroutine.yield() end
end

local function snapshot(list)
    local out = {}
    for i, v in ipairs(list) do out[i] = v end
    return out
end

local compiledFor = setmetatable({}, { __mode = "k" })      -- condition -> { revision, compiled }

local function compile(cond)
    local known = compiledFor[cond]
    if not known or known[1] ~= NS.Rules.Revision() then
        known = { NS.Rules.Revision(), (NS.Rules.Compile(cond)) or false }
        compiledFor[cond] = known
    end
    return known[2]
end

local function matches(cond, entry)
    local compiled = compile(cond)
    return compiled and NS.Rules.Test(compiled, entry) ~= nil
end

-- 1. The phrases: old times go, and when it gets full, the rarest and then the oldest phrases.

local function rank(times) return #times * 2 ^ 33 + times[#times] end

local function cleanPhrases(now)
    openPhrases()
    local all, ranks = {}, {}
    for phrase in pairs(phrases) do all[#all + 1] = phrase end
    for _, phrase in ipairs(all) do
        local times = phrases[phrase]
        while times and times[1] and now - times[1] > LIMITS.phraseWithin[2] do table.remove(times, 1) end
        if times and #times == 0 then forget(phrase) end
        if times and #times > 0 then ranks[#ranks + 1] = rank(times) end
        pause()
    end
    local excess = #ranks - (Learn.MAX_PHRASES - ROOM)
    if excess <= 0 then return end
    table.sort(ranks)
    local last = ranks[excess]
    for _, phrase in ipairs(all) do
        if excess > 0 and phrases[phrase] and rank(phrases[phrase]) <= last then
            forget(phrase)
            excess = excess - 1
        end
    end
    pause()
end

-- 2. What a condition would catch, among the messages held. A message looks like an ad when it has an opening word or a
-- price, when it begins with a word of the list for the side the condition asks for, when its sender said it as often as the
-- limits ask of "the same ad", or when someone else said nearly the same at some length. The rest is ordinary chat, a remark
-- made two or three times too, and one that is on the side: "is anyone looking for the mage trainer".

local TWIN_WORDS, MAX_TWINS = 5, 60

local function hasTwin(entry, among)
    if entry.different < TWIN_WORDS then return false end
    for i = 1, math.min(#among, MAX_TWINS) do
        local other = among[i]
        if other.guid ~= entry.guid
            and NS.Clean.Likeness(entry.set, entry.different, other.set, other.different) >= SAME then return true end
    end
    return false
end

-- Whether an entry was ever said often enough within the window. That is remembered: an ad that comes more rarely later on
-- is still one.
local function isRepeated(entry, limits)
    local times, more = entry.times, limits.adRepeats - 1
    for i = 1, #times - more do
        if entry.repeated then break end
        entry.repeated = times[i + more] - times[i] <= limits.adWithin
    end
    return entry.repeated
end

local openers, openersFor = {}, nil      -- side -> the words of its list, cleaned, as of this revision of the rules

local function openersOf(side)
    if openersFor ~= NS.Rules.Revision() then openers, openersFor = {}, NS.Rules.Revision() end
    if not openers[side] then
        openers[side] = {}
        for i, word in ipairs((NS.Rules.Get("lists", NS.Side.ALL[side].list) or { words = {} }).words) do
            openers[side][i] = NS.Clean.Text(word).text .. " "
        end
    end
    return openers[side]
end

local function beginsAsAd(entry, side)
    if not side then return false end
    for _, opener in ipairs(openersOf(side)) do
        if opener ~= " " and entry.text:sub(1, #opener) == opener then return true end
    end
    return false
end

local function isAd(entry, cond, found, limits)
    return entry.sign or beginsAsAd(entry, cond.side) or isRepeated(entry, limits) or hasTwin(entry, found)
end

-- { ads = entries, caught, players (how many said those), alsoCatches, last }
local function weigh(cond, entries, limits)
    local found, who, out = {}, {}, { ads = {}, caught = 0, players = 0, alsoCatches = 0, last = 0 }
    for _, entry in ipairs(entries) do
        if matches(cond, entry) then found[#found + 1] = entry end
        pause()
    end
    for _, entry in ipairs(found) do
        if isAd(entry, cond, found, limits) then
            out.ads[#out.ads + 1] = entry
            out.caught, out.last = out.caught + entry.n, math.max(out.last, entry.last)
            if not who[entry.guid] then who[entry.guid], out.players = true, out.players + 1 end
        else
            out.alsoCatches = out.alsoCatches + entry.n
        end
        pause()
    end
    return out
end

-- Whether a condition already covers what a candidate is about: at least half of its ads.
local function covers(cond, ads)
    local n = 0
    for _, entry in ipairs(ads) do
        if matches(cond, entry) then n = n + 1 end
        pause()
    end
    return n * 2 >= #ads
end

-- 3. A rule may have come since a message was held, or the language filter may take it now.

local checked      -- the rules' revision and the filter's settings that what is held was checked against

local function isCaught(c, channel, raw)
    return #NS.Rules.Match(c, channel, true) > 0 or NS.Judge.ScriptOf(raw) ~= nil
end

-- Whether rules or the filter catch all that a suggestion is about: every ad of it still held, or, as after a login, every example.
local function isCovered(s, entries, matched, limits)
    local ads = weigh(s.cond, entries, limits).ads
    local all = #ads > 0
    for _, entry in ipairs(ads) do all = all and matched[entry] == true end
    if all or #s.examples == 0 then return all end
    for _, raw in ipairs(s.examples) do
        if not isCaught(NS.Clean.Text(raw), nil, raw) then return false end
    end
    return true
end

local function dropMatched(limits)
    local revision = NS.Rules.Revision() .. " " .. NS.Judge.FilterMark()
    if checked == revision then return end
    local entries, matched, gone = snapshot(held), {}, false
    for _, entry in ipairs(entries) do
        matched[entry] = isCaught(entry, entry.channel, entry.raw)
        pause()
    end
    for _, s in ipairs(snapshot(openList())) do
        if isCovered(s, entries, matched, limits) then gone = removeFrom(openList(), s) ~= nil or gone end
        pause()
    end
    for _, entry in ipairs(entries) do
        if matched[entry] then drop(entry) end
    end
    if gone then announce() end
    checked = revision
end

-- 4a. The same ad: one sender, nearly the same message, often enough.

local function timesSince(times, from)
    local n = 0
    for i = #times, 1, -1 do
        if times[i] < from then break end
        n = n + 1
    end
    return n
end

local function countUse(word, entries)
    local n = 0
    for _, entry in ipairs(entries) do
        if entry.set[word] then n = n + 1 end
    end
    return n
end

-- Whether the words picked say enough: two at least, out of three different ones when nothing else shows that it is an ad.
local function saysEnough(picked, cores, entry)
    if cores == 0 or #picked < 2 then return false end
    return entry.sign or entry.different >= 3
end

-- The words to find an ad by: up to three that were there every time, the rarest among the messages held.
local function wordsOfAd(entry, entries)
    local picked, seen, cores = {}, {}, 0
    for i, word in ipairs(entry.words) do
        local class = classOf(entry.words, i, entry.price, entry.name)
        if entry.stays[word] and not seen[word] and (class == "core" or class == "opening") then
            seen[word] = true
            picked[#picked + 1] = { word = word, at = i, use = countUse(word, entries) }
            if class == "core" then cores = cores + 1 end
            pause()
        end
    end
    if not saysEnough(picked, cores, entry) then return nil end
    table.sort(picked, function(a, b)
        if a.use ~= b.use then return a.use < b.use end
        return a.at < b.at
    end)
    for i = #picked, 4, -1 do picked[i] = nil end
    table.sort(picked, function(a, b) return a.at < b.at end)
    return picked
end

local function addAds(candidates, entries, limits, now)
    for _, entry in ipairs(entries) do
        if timesSince(entry.times, now - limits.adWithin) >= limits.adRepeats then
            local words = wordsOfAd(entry, entries)
            if words then
                local cond, said = { any = {}, none = {} }, {}
                for i, picked in ipairs(words) do cond.any[i], said[i] = { picked.word }, picked.word end
                candidates[#candidates + 1] = { cond = cond, name = L["Ad: %s"]:format(table.concat(said, " ")), words = 0 }
            end
        end
        pause()
    end
end

-- 4b. The same kind of ad: a phrase said often enough by enough people, with its other spellings.

-- Whether two words are one letter apart. The first letter has to be the same, and short words do not count: "port" and
-- "sort" are two words.
local function oneApart(a, b)
    if #a > #b then a, b = b, a end
    if #b - #a > 1 or #a < 4 or (#a == #b and #a < 5) or a:byte(1) ~= b:byte(1) then return false end
    local i = 1
    while i <= #a and a:byte(i) == b:byte(i) do i = i + 1 end
    return a ~= b and a:sub(#a == #b and i + 1 or i) == b:sub(i + 1)
end

local function split(phrase)
    local words = {}
    for word in phrase:gmatch("[^ ]+") do words[#words + 1] = word end
    return words
end

-- The phrases said lately in this session, as { phrase, words, n, seen }.
local function recentPhrases(from)
    local all, out = {}, {}
    for phrase in pairs(live) do all[#all + 1] = phrase end
    for _, phrase in ipairs(all) do
        local n = phrases[phrase] and live[phrase] and timesSince(phrases[phrase], from) or 0
        if n > 1 then out[#out + 1] = { phrase = phrase, words = split(phrase), n = n, seen = live[phrase], spellings = {} } end
        pause()
    end
    return out
end

-- Finds for each phrase the ones that differ by one letter in one word. Only phrases whose other words are the same, and
-- whose word there starts with the same letter, are compared.
local function joinSpellings(list)
    local groups, order = {}, {}
    for _, p in ipairs(list) do
        for i, word in ipairs(p.words) do
            p.words[i] = "*" .. word:sub(1, 1)
            local key = table.concat(p.words, " ")
            p.words[i] = word
            if not groups[key] then
                groups[key] = { at = i }
                order[#order + 1] = groups[key]
            end
            table.insert(groups[key], p)
        end
        pause()
    end
    for _, group in ipairs(order) do
        for a = 1, #group do
            for b = a + 1, #group do
                if oneApart(group[a].words[group.at], group[b].words[group.at]) then
                    table.insert(group[a].spellings, group[b])
                    table.insert(group[b].spellings, group[a])
                end
            end
            pause()
        end
    end
end

local function mostSaid(a, b)
    if a.n ~= b.n then return a.n > b.n end
    return a.phrase < b.phrase
end

local function players(p, from)
    local who, n = {}, 0
    for i = 0, #p.spellings do
        for guid, at in pairs((p.spellings[i] or p).seen.who) do
            if at >= from and not who[guid] then who[guid], n = true, n + 1 end
        end
    end
    return n
end

local function addPhrases(candidates, limits, now)
    local from = now - limits.phraseWithin
    local list, good = recentPhrases(from), {}
    joinSpellings(list)
    for _, p in ipairs(list) do
        table.sort(p.spellings, mostSaid)
        p.all = p.n
        for i = #p.spellings, 1, -1 do
            if i >= MAX_SPELLINGS then p.spellings[i] = nil else p.all = p.all + p.spellings[i].n end
        end
        -- the spelling said most speaks for the others
        local first = not p.spellings[1] or mostSaid(p, p.spellings[1])
        if first and p.all >= limits.phraseMessages and players(p, from) >= limits.phrasePlayers then good[#good + 1] = p end
        pause()
    end
    table.sort(good, function(a, b)
        if a.all ~= b.all then return a.all > b.all end
        if #a.words ~= #b.words then return #a.words > #b.words end
        return a.phrase < b.phrase
    end)
    for i = 1, math.min(#good, MAX_CANDIDATES) do
        local p, terms = good[i], { good[i].phrase }
        for _, other in ipairs(p.spellings) do terms[#terms + 1] = other.phrase end
        candidates[#candidates + 1] = {
            cond = { any = { terms }, none = {} }, name = p.phrase:gsub("^%l", string.upper), words = #p.words, counted = p.all,
        }
    end
end

-- 5. The tag: the one whose rules share the most words with the ads. An opening word counts half, since "wts" says less
-- about an ad than what is sold.

local tagWords, tagRevision

local function readTagWords()
    if tagRevision == NS.Rules.Revision() then return end
    local revision, out = NS.Rules.Revision(), {}
    for _, rule in ipairs(NS.Rules.All("rules")) do
        for _, group in ipairs(not rule.source and rule.cond.any or {}) do      -- one for addon lines says nothing about an ad
            for _, term in ipairs(group) do
                local list = NS.RuleText.ListName(term)
                list = list and (not NS.Rules.MeansPrice(list) and NS.Rules.Get("lists", list) or { words = {} }).words or { term }
                for _, word in ipairs(list) do
                    local text = NS.Clean.Text(word).text
                    for _, tag in ipairs(rule.tags) do
                        out[tag] = out[tag] or {}
                        out[tag][text] = true
                    end
                end
            end
        end
        pause()
    end
    tagWords, tagRevision = out, revision
end

-- The words of the condition and those in at least half of the ads.
local function wordsShared(cond, ads)
    local use, words = {}, {}
    for _, entry in ipairs(ads) do
        for word in pairs(entry.set) do use[word] = (use[word] or 0) + 1 end
    end
    for word, n in pairs(use) do
        if n * 2 >= #ads and (OPENING[word] or not STOP[word]) then words[word] = true end
    end
    for _, group in ipairs(cond.any) do
        for _, term in ipairs(group) do
            for _, word in ipairs(split(term)) do words[word] = true end
        end
    end
    return words
end

-- The second answer is true when other tags fit as well.
local function guessTag(cond, ads)
    readTagWords()
    local words, best, most, tied = wordsShared(cond, ads), nil, 0, false
    for _, tag in ipairs(NS.Rules.All("tags")) do
        local score = 0
        for text in pairs(tagWords[tag.id] or {}) do
            local all, plain = true, false
            for word in text:gmatch("[^ ]+") do
                all, plain = all and words[word] == true, plain or not OPENING[word]
            end
            if all and text ~= "" then score = score + (plain and 2 or 1) end
        end
        if score > most then best, most, tied = tag.id, score, false elseif score == most then tied = true end
    end
    return best, tied
end

--- What each word of a cleaned message is: { { word, class } }, the classes as above. `name` is the words of the sender's
--- name. For a rule made from one message (modules/RuleFrom.lua).
function Learn.WordsOf(c, name)
    classify(c, name)
    local out = {}
    for i, word in ipairs(c.words) do out[i] = { word = word, class = classes[i] } end
    return out
end

--- The tag that is there and fits a condition made from one cleaned message, or nil: also when others fit as well, since
--- one message with "wts" in it says no more than that.
function Learn.TagFor(cond, c)
    deadline = math.huge      -- outside the search nothing may pause
    local tag, tied = guessTag(cond, { c })
    return not tied and tag or nil
end

-- 6. The side: when all the ads a candidate is about are on one, its rule asks for that side, and an opening word that says no
-- more than the side goes. "wts moongem" becomes "moongem", offers only, which finds "selling moongem" too. It stays as it was when
-- that would catch more ordinary chat: "lf mage" finds none of "is anyone looking for the mage trainer".

local function sideOf(ads)
    local side = ads[1] and NS.Side.Of(ads[1])
    for _, entry in ipairs(ads) do
        if NS.Side.Of(entry) ~= side then return nil end
        pause()
    end
    return side
end

local function saysSide(word, side)
    return isOpening(word) and NS.Side.Of({ words = { word }, set = { [word] = true }, text = word }) == side
end

-- A word or phrase without the opening word at its start, or nil when nothing else is in it.
local function withoutOpening(term, side)
    local first, rest = term:match("^([^ ]+) ?(.*)$")
    if not saysSide(first, side) then return term end
    return rest ~= "" and rest or nil
end

local function condForSide(cond, side)
    local out = { any = {}, none = {}, side = side }
    for _, group in ipairs(cond.any) do
        local terms, has = {}, {}
        for _, term in ipairs(group) do
            term = withoutOpening(term, side)
            if term and not has[term] then terms[#terms + 1], has[term] = term, true end
        end
        if #terms > 0 then out.any[#out.any + 1] = terms end
    end
    return out
end

-- What a candidate would catch, its side settled.
local function settle(candidate, entries, limits)
    local w = weigh(candidate.cond, entries, limits)
    local side = sideOf(w.ads)
    if not side then return w end
    local sided = condForSide(candidate.cond, side)
    local now = weigh(sided, entries, limits)
    if now.alsoCatches > w.alsoCatches then return w end
    candidate.cond = sided
    if candidate.words > 0 then candidate.name = candidate.cond.any[1][1]:gsub("^%l", string.upper) end
    return now
end

-- 7. Which ones are offered.

local function holdsName(text, name)
    for word in pairs(NS.Clean.Text(text).set) do
        if isName(word, name) then return true end
    end
    return false
end

-- The next word of a line from `from` on: its first and last byte. The client's codes, as "|cffffffff", are passed over.
local function nextWord(raw, from)
    while true do
        local first, last = raw:find("[%w\128-\255]+", from)
        local code = raw:find("|", from, true)
        if not first or not code or code > first then return first, last end
        from = code + (raw:find("^|[cC]%x%x%x%x%x%x%x%x", code) and 10 or 2)
    end
end

-- The line as an example, with "..." for each word that holds a word of its sender's name; nil when the name cannot be
-- taken out.
local function example(entry)
    local raw, out, from = entry.raw, {}, 1
    local first, last = nextWord(raw, 1)
    while first do
        if holdsName(raw:sub(first, last), entry.name) then
            local between = raw:sub(from, first - 1)
            if #out == 0 or between ~= " " then out[#out + 1] = between .. "..." end      -- "first last" is one name
            from = last + 1
        end
        first, last = nextWord(raw, last + 1)
    end
    raw = table.concat(out) .. raw:sub(from)
    if holdsName(raw, entry.name) then return nil end
    return raw
end

-- The newest ads, from different senders as far as there are any.
local function examplesOf(ads)
    local sorted, out, from, used = snapshot(ads), {}, {}, {}
    table.sort(sorted, function(a, b) return a.last > b.last end)
    for pass = 1, 2 do
        for _, entry in ipairs(sorted) do
            if #out < EXAMPLES and not used[entry] and (pass == 2 or not from[entry.guid]) then
                local raw = example(entry)
                used[entry], from[entry.guid] = true, true
                out[#out + 1] = raw
            end
        end
    end
    return out
end

-- Whether the ads a "not now" was about have come again as often as it takes to suggest them.
local function hasGrown(mark, entries, limits, now)
    local from, n, who, people = math.max(mark.at + 1, now - limits.phraseWithin), 0, {}, 0
    for _, entry in ipairs(entries) do
        if matches(mark.cond, entry) then
            if timesSince(entry.times, math.max(mark.at + 1, now - limits.adWithin)) >= limits.adRepeats then return true end
            local times = timesSince(entry.times, from)
            n = n + times
            if times > 0 and not who[entry.guid] then who[entry.guid], people = true, people + 1 end
        end
        pause()
    end
    return n >= limits.phraseMessages and people >= limits.phrasePlayers
end

local function reviewLater(entries, limits, now)
    for _, mark in ipairs(snapshot(learned().later)) do
        if hasGrown(mark, entries, limits, now) then removeFrom(learned().later, mark) end
    end
end

-- The open ones get today's figures, which only go up, as the messages behind them are not held for good.
local function refreshOpen(entries, limits)
    local new = false
    for _, s in ipairs(snapshot(openList())) do
        local now = weigh(s.cond, entries, limits)
        s.players = s.players or 0      -- one saved before they were counted
        new = new or now.caught > s.caught or now.players > s.players or now.alsoCatches > s.alsoCatches or now.last > s.last
        s.players = math.max(s.players, now.players)
        s.caught, s.alsoCatches = math.max(s.caught, now.caught), math.max(s.alsoCatches, now.alsoCatches)
        s.last = math.max(s.last, now.last)
        local examples = examplesOf(now.ads)
        if #examples >= #s.examples then s.examples = examples end
        if s.alsoCatches > s.caught then removeFrom(openList(), s) end
    end
    if new then announce() end
end

local function isTaken(ads)
    for _, list in ipairs({ openList(), learned().later, learned().never }) do
        for _, other in ipairs(snapshot(list)) do
            if covers(other.cond, ads) then return true end
        end
    end
    return false
end

-- Makes room for a new one of this strength; false when the list is full of stronger ones.
local function makeRoom(strong)
    local open = openList()
    if #open < Learn.MAX_OPEN then return true end
    table.sort(open, strongestFirst)
    if strength(open[#open]) >= strong then return false end
    table.remove(open)
    return true
end

local function newId()
    local home = learned()
    home.lastId = home.lastId + 1
    return "s" .. home.lastId
end

-- Whether everything that `s` catches now is caught by another condition too.
local function isWithin(s, cond, entries)
    local any = false
    for _, entry in ipairs(entries) do
        if matches(s.cond, entry) then
            if not matches(cond, entry) then return false end
            any = true
        end
        pause()
    end
    return any
end

-- The ad of one player goes when a phrase that many use takes it in.
local function absorb(cond, entries)
    for _, s in ipairs(snapshot(openList())) do
        if (s.ad or #s.cond.any > 1) and isWithin(s, cond, entries) then removeFrom(openList(), s) end
    end
end

local function offer(candidate, entries)
    local w = candidate.weight
    if isTaken(w.ads) or not makeRoom(candidate.caught - w.alsoCatches) then return end
    if candidate.words > 0 then absorb(candidate.cond, entries) end
    local s = {
        id = newId(), name = candidate.name, cond = candidate.cond, ad = candidate.words == 0 or nil, tag = (guessTag(candidate.cond, w.ads)),
        caught = candidate.caught, players = w.players, alsoCatches = w.alsoCatches, examples = examplesOf(w.ads), last = w.last,
    }
    table.insert(openList(), s)
    NS.Debug("Learn", "suggestion %s: catches %d, also %d", s.id, s.caught, s.alsoCatches)
    announce(s.id)
end

local function strongest(a, b)
    local x, y = a.caught - a.weight.alsoCatches, b.caught - b.weight.alsoCatches
    if x ~= y then return x > y end
    if a.words ~= b.words then return a.words > b.words end
    return a.name < b.name
end

local function look()
    local now, limits = Compat.ServerTime(), Learn.Limits()
    dropMatched(limits)
    cleanPhrases(now)
    local entries, candidates, good = snapshot(held), {}, {}
    reviewLater(entries, limits, now)
    refreshOpen(entries, limits)
    addAds(candidates, entries, limits, now)
    addPhrases(candidates, limits, now)
    for _, candidate in ipairs(candidates) do
        local w = settle(candidate, entries, limits)
        candidate.weight = w
        -- what was counted before the last login is no longer held
        candidate.caught = math.max(w.caught, (candidate.counted or 0) - w.alsoCatches)
        -- a phrase is counted for longer than ads are kept: one that expire would take is not offered
        if #w.ads > 0 and w.alsoCatches <= w.caught and not isTooOld(w.last, now) then good[#good + 1] = candidate end
    end
    table.sort(good, strongest)
    for _, candidate in ipairs(good) do offer(candidate, entries) end
end

local job
local lookedAt, lookedWith      -- what the last search began with: the newest message's number, the rules, the limits and the filter

-- What a search found so far no longer holds; the next minute starts a new one, whether something was said or not.
local function startOver() job, lookedAt = nil, nil end

--- Look for suggestions for about `budgetMs` milliseconds, going on where the last step stopped. True when done; the
--- next step then starts over.
function Learn.Step(budgetMs)
    if not isOn() then return true end
    deadline = debugprofilestop() + budgetMs
    job = job or coroutine.create(look)
    local ok, err = coroutine.resume(job)
    if not ok or coroutine.status(job) == "dead" then job = nil end
    if not ok then error(err, 0) end
    return job == nil
end

-- ---------------------------------------------------------------------------------------------
-- WHAT THE PLAYER SEES AND ANSWERS
-- ---------------------------------------------------------------------------------------------

local function find(list, id)
    for _, s in ipairs(list) do if s.id == id then return s end end
end

--- The open suggestions, strongest first: { { id, name, cond, tag or newTag, caught, players, alsoCatches, examples } }.
--- `tag` is one that is there, `newTag` the name of one to make, `players` how many said the messages caught. READ ONLY.
function Learn.Suggestions()
    local out = {}
    for _, s in ipairs(openList()) do
        local tag = s.tag and NS.Rules.Get("tags", s.tag) and s.tag or nil
        out[#out + 1] = {
            id = s.id, name = s.name, cond = s.cond, tag = tag, newTag = not tag and s.name or nil,
            caught = s.caught, players = s.players, alsoCatches = s.alsoCatches, examples = s.examples,
        }
    end
    table.sort(out, strongestFirst)
    return out
end

-- A copy of the rule's tags with the one it asks for by name (`newTag`), which is made when it is not there. The second
-- answer is the id of a tag that was made.
local function tagsFor(item)
    local out, id, made = snapshot(item.tags), nil, nil
    if not item.newTag then return out end
    for _, tag in ipairs(NS.Rules.All("tags")) do
        if tag.name == item.newTag then id = tag.id end
    end
    if not id then
        made = NS.Rules.Save("tags", { name = item.newTag })
        id = made
    end
    out[#out + 1] = id
    return out, made
end

-- Files the messages held that a new rule matches, as if it had been there. Chat has shown them all.
local function fileHeld(id)
    local rule, keep, now = NS.Rules.Get("rules", id), NS.World.Db().global.keep, Compat.ServerTime()
    for _, entry in ipairs(snapshot(held)) do
        local mine = false
        for _, hit in ipairs(NS.Rules.Match(entry, entry.channel, true)) do mine = mine or hit.rule.id == id end
        if mine then
            drop(entry)
            local muted = NS.Store.IsMuted(entry.sender)
            local msg = { kind = "chat", channel = entry.channel, sender = entry.sender, guid = entry.guid, raw = entry.raw }
            NS.Store.DropLoose(entry.sender, entry.raw, entry)      -- it is on the board without a tag
            for _, at in ipairs(entry.times) do
                if not muted and (keep == 0 or now - at <= keep) then
                    local row = NS.Store.File(msg, entry, snapshot(rule.tags), at)
                    NS.Store.SetShown(row.id, true)
                end
            end
        end
    end
end

--- Make a suggestion a rule of the player's own and tag the messages still held. `item` is the rule as the player edited
--- it, for "Edit first"; without it the suggestion is taken as it is. An edited rule is saved even when the suggestion
--- went away meanwhile. An item's `newTag` is the name of a tag to make for it. Answers the rule's id, or nil and a
--- sentence, and then nothing was made.
function Learn.Accept(id, item)
    local s = find(Learn.Suggestions(), id)
    if not s and not item then return nil, L["It is not there any more."] end
    item = item or { name = s.name, cond = s.cond, tags = { s.tag }, newTag = s.newTag }
    local tags, made = tagsFor(item)
    local ruleId, err = NS.Rules.Save("rules", {
        name = item.name, enabled = item.enabled, cond = item.cond, tags = tags, channels = item.channels,
        source = item.source, addons = item.addons,
    })
    if not ruleId then
        if made then NS.Rules.Remove("tags", made) end
        return nil, err
    end
    startOver()
    if s then removeFrom(openList(), find(openList(), id)) end
    NS.Debug("Learn", "suggestion %s: added as rule %s", id, ruleId)
    fileHeld(ruleId)
    announce()
    return ruleId
end

--- Put a suggestion away: until it has come again as often as it takes to suggest it, or `forever`. Whether there was one.
function Learn.Dismiss(id, forever)
    local s = find(openList(), id)
    if not s then return false end
    startOver()
    removeFrom(openList(), s)
    local home = learned()
    local list = forever and home.never or home.later
    list[#list + 1] = { id = s.id, name = s.name, cond = s.cond, at = Compat.ServerTime() }
    if #home.later > MAX_LATER then table.remove(home.later, 1) end
    NS.Debug("Learn", "suggestion %s: %s", id, forever and "never" or "not now")
    announce()
    return true
end

--- What was answered with "never": { { id, name, cond } }, oldest first. READ ONLY.
function Learn.Never() return learned().never end

--- Take one off that list, so that it can be suggested again. Whether there was one.
function Learn.Allow(id)
    local s = find(learned().never, id)
    if not s then return false end
    removeFrom(learned().never, s)
    startOver()
    announce()
    return true
end

-- ---------------------------------------------------------------------------------------------
-- ON AND OFF
-- ---------------------------------------------------------------------------------------------

--- Forget all that was held and counted, and the open suggestions. The "never" list is the player's and stays.
function Learn.Clear()
    local home = learned()
    held, bySender, once, onceOld, live, job, sessionOpen = {}, {}, {}, {}, {}, nil, {}
    home.phrases, home.open, home.later = {}, {}, {}
    openPhrases()
    announce()
end

--- Turn learning on or off. Off also forgets what it holds; a demo keeps its own.
function Learn.SetOn(on)
    NS.db.global.learn.on = on and true or false
    NS.Debug("Learn", "learning %s", on and "on" or "off")
    if not on then NS.World.Live(Learn.Clear) end
end

--- For the diagnostics report: counts only.
function Learn.Status()
    openPhrases()
    local home = learned()
    return { on = Learn.IsOn(), held = #held, phrases = phraseCount, open = #openList(), later = #home.later, never = #home.never }
end

-- The rules, limits and language filter in force, as one text to compare.
local function lookingWith()
    local l = Learn.Limits()
    return ("%d %d %d %d %d %d %s"):format(NS.Rules.Revision(), l.adRepeats, l.adWithin, l.phraseMessages, l.phrasePlayers, l.phraseWithin,
        NS.Judge.FilterMark())
end

-- One step a frame, and none in combat.
local stepper = NS.NewStepper("learning", Learn.STEP_MS, function(budget)
    local t0 = Perf.on and debugprofilestop()
    local done = NS.World.Live(Learn.Step, budget)
    if t0 then Perf.Note("learnStep", debugprofilestop() - t0) end
    return done
end)

-- Once a minute: suggestions too old go, and the search starts when something came or a rule, a limit or the filter changed. One that
-- was cut short goes on, and what changed since it began is for the next.
local function tick()
    if not Learn.IsOn() then return end
    if Compat.InCombatLockdown() then return end
    expire(Compat.ServerTime())
    if stepper:IsRunning() then return end
    if not job then
        local with = lookingWith()
        if lookedAt == serial and lookedWith == with then return end
        lookedAt, lookedWith = serial, with
    end
    stepper:Start()
end

-- What belongs to the player's own chat or to a demo's (core/World.lua). The timers above are the player's alone.
NS.World.Hold(function(to)
    local was = {
        phrases = phrases, phraseCount = phraseCount, serial = serial, saidAt = saidAt, saidBy = saidBy, once = once,
        onceOld = onceOld, live = live, held = held, bySender = bySender, sessionOpen = sessionOpen, job = job,
        lookedAt = lookedAt, lookedWith = lookedWith,
    }
    to = to or { serial = 0, saidAt = {}, saidBy = {}, once = {}, onceOld = {}, live = {}, held = {}, bySender = {}, sessionOpen = {} }
    phrases, phraseCount, serial, saidAt, saidBy = to.phrases, to.phraseCount, to.serial, to.saidAt, to.saidBy
    once, onceOld, live, held, bySender, sessionOpen = to.once, to.onceOld, to.live, to.held, to.bySender, to.sessionOpen
    job, lookedAt, lookedWith = to.job, to.lookedAt, to.lookedWith
    return was
end)

NS.STAND_UP[#NS.STAND_UP + 1] = function()
    NS.addon:ScheduleRepeatingTimer(function() NS.World.Live(tick) end, Learn.EVERY)
end
-- The timer goes with the stand-down's; what was counted stays for when the addon is on again.
NS.STAND_DOWN[#NS.STAND_DOWN + 1] = function()
    stepper:Cancel()
    startOver()
end
