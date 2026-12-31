local _, NS = ...
-- modules/Rules.lua — the tags, lists and rules in use: what is shipped (defaults/Rules_*.lua) with the player's
-- changes on top, and which rules a cleaned message matches. No frame and no client call. How the changes are
-- stored and what matching means: docs/schema.md, "Rules, tags and lists", and docs/data-flow.md, "Rules".
--
-- THE ONE WRITER of `global.content` (architecture-§5): Save, Remove, Reset and Together below.
local Rules = {}
NS.Rules = Rules

local L = NS.L

--- How many times a session one pattern may run into the step limit before its rule is switched off (spec §5).
Rules.MAX_STOPS = 3
--- How many steps all patterns together may take on one message (NS.Regex.Spent), so that judging keeps its budget.
Rules.PATTERN_STEPS = 8000
--- How many bytes a name, a word or a phrase may have. An export string takes no more, so no more is saved.
Rules.MAX_TEXT = 500

local dirty = true    -- something changed, so the index has to be built again
local revision = 0    -- another one after each change
local lastRevision = 0      -- the last one given out: a demo's are never the player's (core/World.lua)

local function revise()
    lastRevision = lastRevision + 1
    revision = lastRevision
end

-- ---------------------------------------------------------------------------------------------
-- COMPARING AND COPYING
-- ---------------------------------------------------------------------------------------------

local function copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = copy(x) end
    return out
end

--- Whether two tidy values say the same.
local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end
Rules.Same = same

-- A word or phrase in the form messages are cleaned to, with its words. The same few hundred come again with every
-- rebuild, so they are kept until memory is wanted.
local termCache = setmetatable({}, { __mode = "v" })
local function cleanTerm(term)
    local c = termCache[term]
    if not c then
        c = NS.Clean.Text(term)
        termCache[term] = c
    end
    return c
end

-- A list goes by its cleaned name, so "{Summon}" and "{summon}" are one.
local function listId(name)
    return type(name) == "string" and cleanTerm(NS.RuleText.ListName(name) or name).text or ""
end

-- ---------------------------------------------------------------------------------------------
-- THE THREE KINDS: "rules", "tags" and "lists". `tidy` answers the parts of an item that are kept, copied; a list
-- keeps its words another way, below.
-- ---------------------------------------------------------------------------------------------

local function orderAfterLast()
    local last = 0
    for _, tag in ipairs(Rules.All("tags")) do last = math.max(last, tag.order) end
    return last + 1
end

local function tidyCond(cond)
    if type(cond) ~= "table" then return { any = {}, none = {} } end
    if cond.regex then
        local none = tidyCond({ none = cond.none }).none
        return { regex = cond.regex, none = #none > 0 and none or nil, side = NS.Side.Tidy(cond.side) }
    end
    return NS.RuleText.Parse(NS.RuleText.Format(cond))
end
Rules.TidyCond = tidyCond

-- A rule's tags, with those it has that are gone at the moment (`lost`, from dropMissingTags).
local function allTags(item)
    local out, has = {}, {}
    for _, tags in ipairs({ item.tags or {}, item.lost or {} }) do
        for _, id in ipairs(tags) do
            if not has[id] then out[#out + 1], has[id] = id, true end
        end
    end
    return out
end

--- The tags a rule keeps for good: those in use, and those that are removed and can be put back.
function Rules.LastingTags(rule)
    local out = {}
    for _, id in ipairs(allTags(rule)) do
        if Rules.Get("tags", id) or Rules.Shipped("tags", id) then out[#out + 1] = id end
    end
    return out
end

local tidy = {}

-- The folders a rule for addon lines names, each once; nil for any addon.
local function tidyAddons(folders)
    local out, has = {}, {}
    for _, folder in ipairs(folders or {}) do
        if folder:find("%S") and not has[folder] then out[#out + 1], has[folder] = folder, true end
    end
    return #out > 0 and out or nil
end

-- A rule looks at what players say, or, with `source` "addon", at what other addons print, which has no side and no channel.
function tidy.rules(item)
    local out = { name = item.name, enabled = item.held or item.enabled ~= false, cond = tidyCond(item.cond), tags = allTags(item) }
    if item.source == "addon" then
        out.source, out.addons, out.cond.side = "addon", tidyAddons(item.addons), nil
    elseif item.channels and #item.channels > 0 then
        out.channels = copy(item.channels)
    end
    return out
end

function tidy.tags(item)
    return { name = item.name, color = item.color or NS.SHIPPED.newTag.color, icon = item.icon, order = item.order or orderAfterLast() }
end

local FIELDS = { rules = { "name", "enabled", "cond", "tags", "channels", "source", "addons" }, tags = { "name", "color", "icon", "order" } }

-- ---------------------------------------------------------------------------------------------
-- WHAT IS SHIPPED for this client, read once: each kind as a list in the files' order and by id. A rule is
-- written there as text (`when`), never as a pattern: what others say in chat must not be able to switch a shipped rule off.
-- ---------------------------------------------------------------------------------------------

local shipped

local function shippedRule(item)
    local out = tidy.rules({ name = item.name, enabled = item.enabled, cond = NS.RuleText.Parse(item.when or ""), tags = item.tags,
                             channels = item.channels, source = item.source, addons = item.addons })
    out.id = item.id
    return out
end

local function readShipped()
    local S = NS.SHIPPED
    local own = NS.Compat.ClientKey() == "forever" and S.forever or S.retail
    shipped = {}
    for kind in pairs({ rules = true, tags = true, lists = true }) do
        local all, byId = {}, {}
        for _, set in ipairs({ S.shared, own }) do
            for _, item in ipairs(set[kind] or {}) do
                if kind == "rules" then item = shippedRule(item) end
                all[#all + 1], byId[item.id] = item, item
            end
        end
        shipped[kind] = { all = all, byId = byId }
    end
end

--- A shipped item as it came, also one the player changed or removed; nil when there is none with this id. READ ONLY.
function Rules.Shipped(kind, id)
    if not shipped then readShipped() end
    return shipped[kind].byId[id]
end
local shippedItem = Rules.Shipped

-- ---------------------------------------------------------------------------------------------
-- WHAT IS SAVED, per id: only the fields that differ from what is shipped, where `false` stands for a field taken
-- away; { deleted = true }; or, with `own` set, an item the player made. A list saves { add, drop }, its
-- words put in and taken out.
-- ---------------------------------------------------------------------------------------------

local function saved(kind) return NS.World.Db().global.content[kind] end

-- Tags and addons count as the same in any order.
local function asSet(ids)
    local set = {}
    for _, id in ipairs(ids) do set[id] = true end
    return set
end

local function sameField(field, a, b)
    if field == "tags" or field == "addons" and a and b then return same(asSet(a), asSet(b)) end
    return same(a, b)
end

local function difference(kind, base, item)
    local diff
    for _, field in ipairs(FIELDS[kind]) do
        if not sameField(field, base[field], item[field]) then
            diff = diff or {}
            if item[field] == nil then diff[field] = false else diff[field] = item[field] end
        end
    end
    return diff
end

-- The words of a list that hold something to find, each once.
local function tidyWords(words)
    local out, seen = {}, { [""] = true }
    for _, word in ipairs(words or {}) do
        local key = cleanTerm(word).text
        if not seen[key] then
            seen[key] = true
            out[#out + 1] = word
        end
    end
    return out, seen
end

-- The words of `words` that `seen` does not know.
local function wordsBeyond(words, seen)
    local out = {}
    for _, word in ipairs(words) do
        if not seen[cleanTerm(word).text] then out[#out + 1] = word end
    end
    return out
end

local function listDifference(base, words)
    local mine, has = tidyWords(words)
    local theirs, had = tidyWords(base.words)
    local add, drop = wordsBeyond(mine, had), wordsBeyond(theirs, has)
    if #add + #drop == 0 then return nil end
    return { add = add, drop = drop }
end

-- ---------------------------------------------------------------------------------------------
-- WHAT IS IN USE: both put together, made again after a change
-- ---------------------------------------------------------------------------------------------

local inUse = {}
local listed = {}      -- a list's name -> its words compiled, for InList

local function mergedWords(base, diff)
    if not base or diff.own then return (tidyWords(diff.words)) end
    local _, dropped = tidyWords(diff.drop)
    local words = wordsBeyond(base.words, dropped)
    for _, word in ipairs(diff.add or {}) do words[#words + 1] = word end
    return (tidyWords(words))      -- an update may ship a word the player had added
end

local function merged(kind, id, base, diff)
    local item = { id = id, shipped = base ~= nil, changed = next(diff) ~= nil }
    if kind == "lists" then
        item.words = mergedWords(base, diff)
        if base and not diff.own then item.first = base.first end
        return item
    end
    for _, field in ipairs(FIELDS[kind]) do
        local v = diff[field]
        if v == nil then v = base and base[field] end
        if v == false and field ~= "enabled" then v = nil end
        item[field] = v
    end
    if kind == "tags" then item.chat = (base or NS.SHIPPED.newTag).chat end     -- where its chat setting starts
    return item
end

-- The player's own ids, "p1" before "p10"; lists by name.
local function byNumber(a, b)
    local x, y = tonumber(a:match("^p(%d+)$")), tonumber(b:match("^p(%d+)$"))
    if x and y then return x < y end
    return a < b
end

local function byOrder(a, b)
    if a.order ~= b.order then return a.order < b.order end
    return byNumber(a.id, b.id)
end

-- A rule loses the tags that are gone. They stay in `lost`, which Copy hands out and Save puts back, so they are
-- still saved with the rule and come back with the tag. A rule left with none is off for as long (`held`), unless it
-- was off already; it is saved as being on.
local function dropMissingTags(rule)
    local tags, lost = {}, {}
    for _, id in ipairs(rule.tags or {}) do
        local to = Rules.Get("tags", id) and tags or lost
        to[#to + 1] = id
    end
    rule.tags, rule.lost = tags, #lost > 0 and lost or nil
    if rule.lost and #tags == 0 and rule.enabled then rule.enabled, rule.held = false, true end
end

local NO_CHANGE = {}

local function use(kind)
    if inUse[kind] then return inUse[kind] end
    if not shipped then readShipped() end
    local all, byId, changes, own = {}, {}, saved(kind), {}
    local function add(id, base, diff)
        local item = merged(kind, id, base, diff)
        if kind == "rules" then dropMissingTags(item) end
        all[#all + 1], byId[id] = item, item
    end
    for _, base in ipairs(shipped[kind].all) do
        local diff = changes[base.id] or NO_CHANGE
        if not diff.deleted then add(base.id, base, diff) end
    end
    for id, diff in pairs(changes) do
        if diff.own and not shipped[kind].byId[id] then own[#own + 1] = id end
    end
    table.sort(own, byNumber)
    for _, id in ipairs(own) do add(id, nil, changes[id]) end
    if kind == "tags" then table.sort(all, byOrder) end
    inUse[kind] = { all = all, byId = byId }
    return inUse[kind]
end

local function renew()
    inUse, listed, dirty = {}, {}, true
    revise()
end

local function changed(kind, id, what)
    renew()
    NS.Debug("Rules", "%s %s: %s", kind, id, what)
    if kind == "tags" then NS.bus:SendMessage(NS.MSG.TAGS_CHANGED, id) end
end

-- ---------------------------------------------------------------------------------------------
-- READING AND CHANGING. `kind` is "rules", "tags" or "lists".
-- ---------------------------------------------------------------------------------------------

--- Every item in use: tags in the board's order, the rest as shipped and then the player's. READ ONLY, as is what
--- Get and Match answer; Copy gives one to edit.
function Rules.All(kind) return use(kind).all end

--- A number that is another one after every change to a rule, a tag or a list.
function Rules.Revision() return revision end

--- One item, or nil. A list goes by its name.
function Rules.Get(kind, id)
    return use(kind).byId[kind == "lists" and listId(id) or id]
end

--- A copy to edit and hand to Save. A rule's `lost` holds its tags that are gone: leave it as it is.
function Rules.Copy(kind, id) return copy(Rules.Get(kind, id)) end

--- The shipped items the player removed, for Reset to put back.
function Rules.Removed(kind)
    local out = {}
    if not shipped then readShipped() end
    for _, base in ipairs(shipped[kind].all) do
        local diff = saved(kind)[base.id]
        if diff and diff.deleted then out[#out + 1] = base end
    end
    return out
end

local function anyTooLong(texts)
    for _, text in ipairs(texts or {}) do if type(text) == "string" and #text > Rules.MAX_TEXT then return true end end
    return false
end

-- Whether a name or a word of an item is longer than MAX_TEXT.
local function isTooLong(item)
    local cond = item.cond or {}
    for _, row in ipairs(cond.any or {}) do if anyTooLong(row) then return true end end
    return anyTooLong(cond.none) or anyTooLong(item.words) or anyTooLong(item.addons) or anyTooLong({ item.name or item.id })
end

--- What {price} stands for in a rule: any price, as NS.Clean.Text finds it. So no list may have this name.
Rules.PRICE = "price"

--- Whether a term in braces, or the name in them, means a price. It always does, also beside a list that an earlier build saved under it.
function Rules.MeansPrice(name) return listId(name) == Rules.PRICE end

--- Why a list cannot go by this name, or nil. `isSaved` is for one that has it already.
function Rules.NameProblem(name, isSaved)
    if not Rules.MeansPrice(name) then return nil end
    if isSaved then return L["{price} always means the price of a message, so no rule can use this list. Make a new one with another name and remove this one."] end
    return L["{price} always means the price of a message, so a list cannot have this name. Give it another one."]
end

local function listToSave(item, now)
    local id = listId(item.id)
    if id == "" then return false, L["Give it a name first."] end
    local problem = Rules.NameProblem(id, now("lists", id) ~= nil)
    if problem then return false, problem end
    local base, old = shippedItem("lists", id), now("lists", id)
    if base and not (old and old.own) then return id, listDifference(base, item.words) end
    return id, { own = true, words = tidyWords(item.words) }
end

-- What saving an item comes to, without doing it: its id, nil for a new one, and what to keep under it, nil when it is as shipped;
-- or false and a sentence for the player. `now(kind, id)` answers what is kept for an item so far.
local function toSave(kind, item, now)
    if isTooLong(item) then return false, L["A name or a word in it is too long. Make it shorter first."] end
    if kind == "lists" then return listToSave(item, now) end
    if type(item.name) ~= "string" or not item.name:find("%S") then return false, L["Give it a name first."] end
    local id = item.id
    local base = shippedItem(kind, id)
    if id and not base and not now(kind, id) then return false, L["It is not there any more."] end
    local kept = tidy[kind](item)
    if base then return id, difference(kind, base, kept) end
    kept.own = true
    return id, kept
end

local function savedNow(kind, id) return saved(kind)[id] end

--- Save a whole item, new or edited, and answer its id; or nil and a sentence for the player. An item without an id
--- is a new one. A list is new when its name is. What is handed over is copied, never kept.
function Rules.Save(kind, item)
    local id, kept = toSave(kind, item, savedNow)
    if id == false then return nil, kept end
    if not id then
        local content = NS.World.Db().global.content
        content.lastId = content.lastId + 1      -- never used twice: a saved row may still name an old one
        id = "p" .. content.lastId
    end
    saved(kind)[id] = kept
    changed(kind, id, "saved")
    return id
end

-- What goes with an item that was removed.
local function forget(kind, item)
    if kind == "tags" then
        NS.Store.DropTag(item.id)
        if not item.shipped then NS.Judge.ForgetTag(item.id) end
    elseif kind == "rules" and not item.shipped then
        NS.Judge.ForgetRule(item.id)
    end
end

--- Remove an item. A shipped one can be put back with Reset. The ads on the board lose a tag for good. Whether there was one.
function Rules.Remove(kind, id)
    local item = Rules.Get(kind, id)
    if not item then return false end
    saved(kind)[item.id] = item.shipped and { deleted = true } or nil
    changed(kind, item.id, "removed")
    forget(kind, item)
    return true
end

--- The rules that give this tag and no other, so that they are off once it is removed: how many are on now.
function Rules.OnlyWith(id)
    local n = 0
    for _, rule in ipairs(Rules.All("rules")) do
        if rule.enabled and #rule.tags == 1 and rule.tags[1] == id then n = n + 1 end
    end
    return n
end

local function setOrder(id, order)
    local tag = Rules.Copy("tags", id)
    tag.order = order
    Rules.Save("tags", tag)
end

-- Every tag gets a place of its own, in the order of `ids`.
local function placeAll(ids)
    for i, id in ipairs(ids) do setOrder(id, i * 10) end
end

-- A place between two tags, either of which may be missing; nil when their numbers leave none.
local function between(above, below)
    if not above then return below.order - 1 end
    if not below then return above.order + 1 end
    local order = (above.order + below.order) / 2
    return above.order < order and order < below.order and order or nil
end

--- Move a tag one place up (-1) or down (1). Only that tag is changed, so the others still follow what an update ships,
--- unless its new neighbors leave no number between them. Whether there was a place to go to.
function Rules.Move(id, by)
    local all, ids, at = Rules.All("tags"), {}, nil
    for i, tag in ipairs(all) do
        ids[i] = tag.id
        if tag.id == id then at = i end
    end
    local to = at and at + by
    if not all[to or 0] then return false end
    local first = by < 0 and to - 1 or to
    local order = between(all[first], all[first + 1])
    if order then
        setOrder(id, order)
    else
        table.insert(ids, to, table.remove(ids, at))
        placeAll(ids)
    end
    return true
end

--- Put a shipped item back to what this version ships. Whether there was anything to undo.
function Rules.Reset(kind, id)
    if not shippedItem(kind, id) or not saved(kind)[id] then return false end
    saved(kind)[id] = nil
    changed(kind, id, "reset")
    return true
end

--- Make many changes as one, such as an import: all of them or none, with one index to build after it. `fn(all)` asks for them
--- with all.Save(kind, item), all.Remove(kind, id) and all.Reset(kind, id), which do and answer what the calls above do. Nothing is
--- changed before `fn` is through, so an error in it, or the client stopping it, leaves everything as it was; Get and All go on
--- answering what was there before.
function Rules.Together(fn)
    local content, all = NS.World.Db().global.content, {}
    local lastId, lastOrder = content.lastId, nil
    local changes, latest, gone = {}, { rules = {}, tags = {}, lists = {} }, {}
    local function put(kind, id, kept)
        local change = latest[kind][id]
        if not change then
            change = { kind = kind, id = id }
            changes[#changes + 1], latest[kind][id] = change, change
        end
        change.kept = kept
    end
    local function now(kind, id)
        local change = latest[kind][id]
        if change then return change.kept end
        return savedNow(kind, id)
    end
    -- a new tag goes after the last one, those of this call among them
    local function place(item)
        lastOrder = lastOrder or orderAfterLast() - 1
        if not item.order then
            item = copy(item)
            item.order = lastOrder + 1
        end
        lastOrder = math.max(lastOrder, item.order)
        return item
    end
    function all.Save(kind, item)
        if kind == "tags" then item = place(item) end
        local id, kept = toSave(kind, item, now)
        if id == false then return nil, kept end
        if not id then
            lastId = lastId + 1
            id = "p" .. lastId
        end
        put(kind, id, kept)
        return id
    end
    function all.Remove(kind, id)
        local item = Rules.Get(kind, id)
        if not item then return false end
        put(kind, item.id, item.shipped and { deleted = true } or nil)
        gone[#gone + 1] = { kind = kind, item = item }
        return true
    end
    function all.Reset(kind, id)
        if not shippedItem(kind, id) or not now(kind, id) then return false end
        put(kind, id, nil)
        return true
    end
    fn(all)
    if #changes == 0 then return end
    for _, change in ipairs(changes) do content[change.kind][change.id] = change.kept end
    content.lastId = lastId
    renew()
    NS.Debug("Rules", "%d changes at once", #changes)
    for _, one in ipairs(gone) do forget(one.kind, one.item) end
    if next(latest.tags) then NS.bus:SendMessage(NS.MSG.TAGS_CHANGED) end
end

-- ---------------------------------------------------------------------------------------------
-- COMPILING A CONDITION: each group of terms becomes { words = set, phrases = { { text, words, first } }, price, count }, and `none` and
-- `side` stand beside the groups. A phrase with `first` counts only at the beginning of a message, as those of a list that has `first` do.
-- `inPart` in the `none` of a rule for addon lines: its phrases count only within one part of the
-- line (NS.Clean.InOnePart), since such lines are lists of short parts, and "skipped 0, failed 3" does not say "0 failed". One that
-- goes over parts itself, "SampleAddon: ready", has `across` and counts wherever its words stand together.
-- ---------------------------------------------------------------------------------------------

local function newGroup(inPart) return { words = {}, phrases = {}, count = 0, inPart = inPart } end

local function addWords(group, term, first)
    local c = cleanTerm(term)
    if #c.words == 0 then return false end
    group.count = group.count + 1
    if #c.words == 1 and not first then
        group.words[c.text] = true
    else
        -- goes by the term alone, so it is found out once and kept with it
        if group.inPart and c.across == nil then c.across = not NS.Clean.InOnePart(term, c.text) end
        -- the same table in every rule that has the phrase: the lists of talk stand in most of them
        group.phrases[#group.phrases + 1] = first and { text = c.text, words = c.words, first = true, across = c.across } or c
    end
    return true
end

-- Adds a term to a group; answers what is wrong with it, or nil.
local function addTerm(group, term)
    local name = NS.RuleText.ListName(term)
    if not name then
        return not addWords(group, term) and L["%s holds no letter or number to look for."]:format(term) or nil
    end
    if Rules.MeansPrice(name) then
        group.price, group.count = true, group.count + 1
        return nil
    end
    local list = Rules.Get("lists", name)
    if not list then return L["There is no list called %s."]:format(name) end
    if #list.words == 0 then return L["The list %s is empty."]:format(name) end
    for _, word in ipairs(list.words) do addWords(group, word, list.first) end
end

-- A pattern may have words to leave out and a side beside it, because it cannot say either by itself.
local function compileRegex(cond, source)
    if cond.regex == "" then return nil, L["This rule has no pattern yet."] end
    local prog, err = NS.Regex.Compile(cond.regex)
    if not prog then return nil, err end
    if NS.Regex.Find(prog, "") then return nil, L["This pattern can match nothing at all, so it would match every message."] end
    local none, problem = newGroup(source == "addon"), nil
    for _, term in ipairs(cond.none or {}) do problem = addTerm(none, term) or problem end
    return { regex = prog, none = none, side = cond.side }, problem
end

--- Compile a condition for Test. Answers it, or nil when it can never match; the second answer says what is
--- wrong, and may come with a condition that still works (one word of several is not there). `source` is the rule's: one for
--- addon lines may have no words, and then takes them all.
function Rules.Compile(cond, source)
    if cond.regex then return compileRegex(cond, source) end
    local out, problem, never = { none = newGroup(source == "addon"), side = cond.side }, nil, false
    for _, terms in ipairs(cond.any or {}) do
        local group = newGroup()
        for _, term in ipairs(terms) do problem = addTerm(group, term) or problem end
        if group.count > 0 then out[#out + 1] = group elseif #terms > 0 then never = true end
    end
    for _, term in ipairs(cond.none or {}) do problem = addTerm(out.none, term) or problem end
    if never then return nil, problem end
    if #out == 0 and source ~= "addon" then return nil, L["This rule has no words to look for, so it matches nothing."] end
    return out, problem
end

-- Whether a phrase stands in the text as whole words, or with `first` at its beginning.
local function hasPhrase(text, phrase, isFirst)
    if isFirst then return text:sub(1, #phrase) == phrase and (#text == #phrase or text:byte(#phrase + 1) == 32) end
    local from = 1
    while true do
        local first, last = text:find(phrase, from, true)
        if not first then return false end
        if (first == 1 or text:byte(first - 1) == 32) and (last == #text or text:byte(last + 1) == 32) then return true end
        from = first + 1
    end
end

-- Whether a message holds a phrase of the group.
local function hasWhole(group, c, phrase)
    local words = phrase.words
    if not (c.set[words[1]] and c.set[words[#words]] and hasPhrase(c.text, phrase.text, phrase.first)) then return false end
    return not group.inPart or phrase.across or NS.Clean.InOnePart(c.raw, phrase.text)
end

-- The first word or phrase of a group that a message holds, or its price for a group that asks for one.
local function findIn(group, c)
    if next(group.words) then
        for _, word in ipairs(c.words) do
            if group.words[word] then return word end
        end
    end
    for _, phrase in ipairs(group.phrases) do
        if hasWhole(group, c, phrase) then return phrase.text end
    end
    return group.price and c.price or nil
end

local function listGroup(name)
    local group = listed[name]
    if not group then
        group = newGroup()
        addTerm(group, "{" .. name .. "}")
        listed[name] = group
    end
    return group
end

--- Whether a cleaned message holds a word of the list with this name; false when there is no such list.
function Rules.InList(name, c) return findIn(listGroup(name), c) ~= nil end

--- Whether one word stands in the list with this name by itself.
function Rules.HasWord(name, word) return listGroup(name).words[word] == true end

-- Whether a message that has the words is left out all the same: for a word it may not have, or as it is on another side.
local function isLeftOut(compiled, c)
    return findIn(compiled.none, c) ~= nil or compiled.side ~= nil and NS.Side.Of(c) ~= compiled.side
end

--- Whether a cleaned message meets a compiled condition: the words that made it so, one for each group, or nil. A
--- second answer of "steps" means a pattern was given up on, after `maxSteps` (NS.Regex.MAX_STEPS by default).
function Rules.Test(compiled, c, maxSteps)
    if compiled.regex then
        if not NS.Regex.MayMatch(compiled.regex, c.text) then return nil end
        local first, last, stopped = NS.Regex.Find(compiled.regex, c.text, maxSteps)
        if not first or last < first then return nil, stopped end
        -- asked last, so that NS.Regex.Spent is always about this message
        if isLeftOut(compiled, c) then return nil end
        local found = c.text:sub(first, last)
        return { found:match("^ ?(.*[^ ])") or found }      -- a pattern may ask for the spaces around a word
    end
    for _, group in ipairs(compiled) do
        if not findIn(group, c) then return nil end
    end
    if isLeftOut(compiled, c) then return nil end
    local why = {}
    for i, group in ipairs(compiled) do why[i] = findIn(group, c) end
    return why
end

-- ---------------------------------------------------------------------------------------------
-- THE INDEX: every rule that is on, filed under the words of one of its groups, so that a message only meets the
-- rules one of whose words it holds. The group is the one whose words the fewest rules share. One that asks for a price is filed under
-- PRICED as well, which only messages with a price meet, and is taken when a rule has no other. There are two indexes, for what
-- players say and for what addons print, so that no rule is asked about the other's lines.
-- ---------------------------------------------------------------------------------------------

local PRICED = "$"      -- no word: cleaning leaves none of these

-- `patterns` are the rules with a pattern, and `every` those for addon lines without words.
local function newIndex() return { words = {}, patterns = {}, every = {} } end
local function newIndexes() return { chat = newIndex(), addon = newIndex() } end

local index, place = newIndexes(), {}
local tick = 0

local function count(usage, word) usage[word] = (usage[word] or 0) + 1 end

local function rarest(usage, words)
    local best = words[1]
    for _, word in ipairs(words) do
        if usage[word] < usage[best] then best = word end
    end
    return best
end

-- The words to file a rule under for this group, and how many rules share the most common of them.
local function keysOf(usage, group)
    local keys, most = {}, 0
    for word in pairs(group.words) do keys[word] = true end
    for _, phrase in ipairs(group.phrases) do keys[rarest(usage, phrase.words)] = true end
    for word in pairs(keys) do most = math.max(most, usage[word]) end
    if group.price then keys[PRICED], most = true, math.huge end
    return keys, most
end

local function file(words, usage, entry)
    local best, least
    for _, group in ipairs(entry.test) do
        local keys, most = keysOf(usage, group)
        if not least or most < least then best, least = keys, most end
    end
    for word in pairs(best) do
        words[word] = words[word] or {}
        table.insert(words[word], entry)
    end
end

local function countWords(usage, compiled)
    for _, group in ipairs(compiled) do
        for word in pairs(group.words) do count(usage, word) end
        for _, phrase in ipairs(group.phrases) do
            for _, word in ipairs(phrase.words) do count(usage, word) end
        end
    end
end

-- Where a rule counts, its channels or its addons, as a set; nil for everywhere.
local function limitOf(rule)
    local list
    if rule.source then list = rule.addons else list = rule.channels end
    return list and asSet(list)
end

local function build()
    index, place, dirty = newIndexes(), {}, false
    local entries, usage = { chat = {}, addon = {} }, { chat = {}, addon = {} }
    for i, rule in ipairs(Rules.All("rules")) do
        place[rule] = i
        local compiled = rule.enabled and #rule.tags > 0 and not Rules.IsStopped(rule.id) and Rules.Compile(rule.cond, rule.source)
        if compiled then
            local entry, to = { rule = rule, test = compiled, only = limitOf(rule), seen = 0 }, rule.source or "chat"
            local into = compiled.regex and index[to].patterns or #compiled == 0 and index[to].every or entries[to]
            into[#into + 1] = entry
            if into == entries[to] then countWords(usage[to], compiled) end
        end
    end
    for to, list in pairs(entries) do
        for _, entry in ipairs(list) do file(index[to].words, usage[to], entry) end
    end
end

-- ---------------------------------------------------------------------------------------------
-- MATCHING
-- ---------------------------------------------------------------------------------------------

-- How often each rule's pattern was given up on this session: id -> { pattern, times }. Another pattern starts afresh.
local stops = {}

-- Whether this rule was switched off, saved or as it is being edited: with another pattern it was not.
local function isTooSlow(rule)
    local stop = stops[rule.id]
    return stop ~= nil and stop.times >= Rules.MAX_STOPS and stop.pattern == rule.cond.regex
end

--- The same as IsStopped for a rule as it stands, saved or not.
Rules.IsTooSlow = isTooSlow

--- Whether a rule is off until the next login because its pattern kept running into the step limit.
function Rules.IsStopped(id)
    local rule = stops[id] and Rules.Get("rules", id)
    return rule ~= nil and isTooSlow(rule)
end

local function noteStop(rule)
    local stop = stops[rule.id]
    if not stop or stop.pattern ~= rule.cond.regex then
        stop = { pattern = rule.cond.regex, times = 0 }
        stops[rule.id] = stop
    end
    stop.times = stop.times + 1
    if stop.times ~= Rules.MAX_STOPS then return end
    dirty = true
    NS.Debug("Rules", "rule %s: switched off, over the step limit %d times", rule.id, stop.times)
    NS.bus:SendMessage(NS.MSG.RULE_STOPPED, rule.id)
end

local NONE = {}     -- what a message no rule matches answers, so that it costs no table

local function byPlace(a, b) return place[a.rule] < place[b.rule] end

-- `from` is the channel or the addon.
local function counts(entry, from)
    return not entry.only or from == nil or entry.only[from]
end

-- Adds a rule that matched to `hits`, made when the first one does.
local function hit(hits, entry, why)
    if not why then return hits end
    hits = hits or {}
    hits[#hits + 1] = { rule = entry.rule, why = why }
    return hits
end

-- Tries the rules that are filed under one word, `filed`, and were not tried on this message yet.
local function tryFiled(filed, c, from, hits)
    for _, entry in ipairs(filed or NONE) do
        if entry.seen ~= tick then
            entry.seen = tick
            if counts(entry, from) then hits = hit(hits, entry, (Rules.Test(entry.test, c))) end
        end
    end
    return hits
end

local crowded = 0

--- How many messages this session had more patterns to try than PATTERN_STEPS allows, so that some were left out.
function Rules.Crowded() return crowded end

local function noteCrowded()
    crowded = crowded + 1
    if crowded == 1 then NS.Debug("Rules", "over %d steps on one message: the rest of the patterns left out", Rules.PATTERN_STEPS) end
end

-- Tries the rules with a pattern, in the rules' order, until the message has cost its steps. Only a pattern that had
-- all of its own steps to use is to blame for running out of them, and only the first time a message is looked at.
-- The second answer is true when a pattern was given up on or left out.
local function tryPatterns(patterns, c, from, hits, again)
    local left, own, partly = Rules.PATTERN_STEPS, NS.Regex.MAX_STEPS, false
    for _, entry in ipairs(patterns) do
        if counts(entry, from) and NS.Regex.MayMatch(entry.test.regex, c.text) then
            if left <= 0 then
                if not again then noteCrowded() end
                return hits, true
            end
            local why, stopped = Rules.Test(entry.test, c, math.min(left, own))
            if stopped and left < own then
                if not again then noteCrowded() end
                return hits, true
            end
            partly = partly or stopped ~= nil
            if stopped and not again then noteStop(entry.rule) end
            left = left - NS.Regex.Spent()
            hits = hit(hits, entry, why)
        end
    end
    return hits, partly
end

-- What belongs to the player's own rules or to a demo's (core/World.lua).
NS.World.Hold(function(to)
    local was = { inUse = inUse, listed = listed, dirty = dirty, revision = revision, index = index, place = place, stops = stops, crowded = crowded }
    if to then
        inUse, listed, dirty, revision, index = to.inUse, to.listed, to.dirty, to.revision, to.index
        place, stops, crowded = to.place, to.stops, to.crowded
    else
        inUse, listed, dirty, index, place, stops, crowded = {}, {}, true, newIndexes(), {}, {}, 0
        revise()
    end
    return was
end)

-- Asks the rules of one index, "chat" or "addon", about a line.
local function ask(which, c, from, again)
    if dirty then build() end
    tick = tick + 1
    local ix, hits = index[which], nil
    for _, word in ipairs(c.words) do hits = tryFiled(ix.words[word], c, from, hits) end
    if c.price then hits = tryFiled(ix.words[PRICED], c, from, hits) end
    for _, entry in ipairs(ix.every) do
        if counts(entry, from) then hits = hit(hits, entry, (Rules.Test(entry.test, c))) end
    end
    local partly
    hits, partly = tryPatterns(ix.patterns, c, from, hits, again)
    if hits and #hits > 1 then table.sort(hits, byPlace) end
    return hits or NONE, partly
end

--- Every rule for what players say that a cleaned message matches, as { { rule, why } } in the rules' order; `why` holds the words that
--- did it. `channel` is where it was said; without one the rules' own channels are not looked at. READ ONLY: a
--- message no rule matches is always answered with the same empty table. `again` is for a message that was matched
--- before: a pattern that is too slow for it is not counted against its rule once more. The second answer is true when a
--- pattern was too slow for this message, so that a rule may be missing.
function Rules.Match(c, channel, again) return ask("chat", c, channel, again) end

--- The same for a line that an addon printed, asked of the rules for those alone. `addon` is its folder; without one the
--- addons a rule names are not looked at. For a rule without words `why` is empty.
function Rules.MatchAddon(c, addon, again) return ask("addon", c, addon, again) end

--- Whether a rule, saved or not, gives a tag that is there. A draft may name one that was removed since.
function Rules.GivesTag(rule)
    if rule.newTag then return true end
    for _, id in ipairs(rule.tags) do if Rules.Get("tags", id) then return true end end
    return false
end

--- Why a rule finds nothing, or less than it says; nil when all is well. Whether it is switched on is not a problem.
function Rules.Problem(id)
    local rule = Rules.Get("rules", id)
    return rule and Rules.ProblemOf(rule) or nil
end

--- The same for a rule that is not saved. One with a `newTag` (modules/RuleDraft.lua) gets its tag when it is.
function Rules.ProblemOf(rule)
    if isTooSlow(rule) then
        return L["This pattern was too slow %d times, so the rule is off until your next login."]:format(Rules.MAX_STOPS)
    end
    if not Rules.GivesTag(rule) then return L["This rule has no tag, so what it finds would go nowhere."] end
    return (select(2, Rules.Compile(rule.cond, rule.source)))
end
