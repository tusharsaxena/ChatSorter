local _, NS = ...
-- modules/RuleDraft.lua — NS.Draft: the rules and lists as the player is changing them. Nothing here reaches chat until
-- Save, so a rule that is half written never hides anything. No frame and no client call.
--
-- A DRAFT is { key, kind ("rules" or "lists"), item (a whole rule or list, as NS.Rules.Copy hands it out), dirty, view,
-- text, err, unread, words, save, naming, from }. `text` is what stands in the text or the pattern box as it was typed, `err` what is
-- wrong with it; the item then keeps the last condition that could be read. `unread` is such a text left behind in another
-- view. `words` is the condition a pattern was
-- made from, and `beside` what the rest of the rule was then. A rule's `item.newTag` is the name of a tag that is only made when the rule is saved, which is up to `save`;
-- `offered` is that name whether the player wants it or not. `naming` is true while a saved rule's name can be changed.
-- `from` is { raw, channel, addon } of the chat message, or the line an addon printed, that a new rule was made from. `other` is
-- { side, channels, addons } as they were before the rule was made to look at the other kind of line.
-- A draft with changes is kept until it is saved or undone, for this session, also while another one is looked at.
local Draft = {}
NS.Draft = Draft

local L = NS.L

local drafts = {}      -- key -> draft
local lastNew = 0

-- A draft is about the rules of one world (core/World.lua).
NS.World.HoldPage(function(to)
    local was = { drafts = drafts, lastNew = lastNew }
    to = to or { drafts = {}, lastNew = 0 }
    drafts, lastNew = to.drafts, to.lastNew
    return was
end)

local function emptyCond() return { any = {}, none = {} } end

-- A rule of words always opens as a sentence; "text" is asked for each time.
local function viewOf(item) return item.cond and (item.cond.regex and "regex" or "builder") or nil end

local function make(key, kind, item)
    local d = { key = key, kind = kind, item = item, dirty = false, view = viewOf(item), revision = NS.Rules.Revision() }
    drafts[key] = d
    return d
end

--- The draft of a saved rule or list: the one with the player's changes, else a new copy. Nil when it is not there.
function Draft.Open(kind, id)
    local key = kind .. ":" .. id
    local d = drafts[key]
    if d and d.revision == NS.Rules.Revision() then return d end
    local item = NS.Rules.Copy(kind, id)
    if not item then
        drafts[key] = nil
        return nil
    end
    if d and d.dirty then return d end
    local new = make(key, kind, item)
    -- looked at as before, unless its words became a pattern or the other way
    if d and item.cond and (d.item.cond.regex == nil) == (item.cond.regex == nil) then new.view = d.view end
    new.naming = d and d.naming
    return new
end

--- What stands for the new tag of that name in a strip of tags or a menu, as it will look.
Draft.NEW_TAG = "new"
function Draft.NewTag(name)
    return { id = Draft.NEW_TAG, name = L["%s (new tag)"]:format(name), color = NS.SHIPPED.newTag.color }
end

--- A rule's tags for UI.Chips, the one still to be made first.
function Draft.Tags(item)
    if not item.newTag then return item.tags end
    local out = { Draft.NewTag(item.newTag) }
    for _, id in ipairs(item.tags) do out[#out + 1] = id end
    return out
end

--- A new rule or list that is not saved. `item` fills it; `save(item)`, answering an id or nil and a sentence, takes the
--- place of NS.Rules.Save.
function Draft.New(kind, item, save)
    lastNew = lastNew + 1
    local new = kind == "lists" and { id = "", words = {} } or { name = "", enabled = true, cond = emptyCond(), tags = {} }
    for k, v in pairs(item or {}) do new[k] = v end
    if new.cond then new.cond = NS.Rules.TidyCond(new.cond) end
    local d = make("new:" .. lastNew, kind, new)
    d.new, d.save, d.dirty, d.offered = lastNew, save, true, new.newTag
    return d
end

--- The draft with this key, or nil.
function Draft.Get(key) return drafts[key] end

--- Whether a saved rule or list has changes that are not saved.
function Draft.IsChanged(kind, id)
    local d = drafts[kind .. ":" .. id]
    return d ~= nil and d.dirty
end

--- The new ones that are not saved, oldest first.
function Draft.News(kind)
    local out = {}
    for _, d in pairs(drafts) do if d.new and d.kind == kind then out[#out + 1] = d end end
    table.sort(out, function(a, b) return a.new < b.new end)
    return out
end

--- The new rule that was made from this message, or this line of an addon's, and is not saved yet, or nil.
function Draft.MadeFrom(raw, addon)
    for _, d in ipairs(Draft.News("rules")) do
        if d.from and d.from.raw == raw and d.from.addon == addon then return d end
    end
end

--- Forget a draft and its changes.
function Draft.Drop(d) drafts[d.key] = nil end

--- The same for what a saved rule or list has of them, when it is changed from elsewhere: saving it later would undo that.
function Draft.DropSaved(kind, id) drafts[kind .. ":" .. id] = nil end

-- ── changing one ────────────────────────────────────────────────────────────────────────────

--- Note that the item was changed, for a field that is set directly (name, tags, channels).
function Draft.Touch(d) d.dirty = true end

-- The condition was changed other than by typing it, so what was typed is out of date.
local function changed(d)
    d.text, d.err, d.unread, d.dirty = nil, nil, nil, true
end

local function setCond(d, cond)
    d.item.cond = cond
    changed(d)
end

-- The words of one row: a row of the condition by its number, or "none" for those to leave out; for a list its own.
local function rowOf(d, row, make_)
    if d.kind == "lists" then return d.item.words end      -- it has one row only
    local cond = d.item.cond
    if row == "none" then
        if not cond.none and make_ then cond.none = {} end
        return cond.none or {}
    end
    if make_ then
        for i = #cond.any + 1, row do cond.any[i] = {} end
    end
    return cond.any[row] or {}
end
Draft.Row = rowOf

local function has(words, word)
    for _, w in ipairs(words) do if w:lower() == word:lower() then return true end end
    return false
end

--- Add what was typed to a row: a word, a phrase, a list as {name}, or several with commas between them.
function Draft.AddWord(d, row, typed)
    local words = rowOf(d, row, true)
    for part in typed:gsub("|", " "):gmatch("[^,]+") do
        local word = part:match("^%s*(.-)%s*$")
        if word ~= "" and not has(words, word) then words[#words + 1] = word end
    end
    changed(d)
end

function Draft.RemoveWord(d, row, i)
    table.remove(rowOf(d, row), i)
    changed(d)
end

--- Add an empty row of words, or take one out.
function Draft.AddRow(d)
    local any = d.item.cond.any
    any[#any + 1] = {}
    if #any == 1 then any[2] = {} end      -- the first one was on show without being there
end

function Draft.RemoveRow(d, row)
    local gone = table.remove(d.item.cond.any, row)
    if gone and #gone > 0 then changed(d) end
end

--- Match only what is on this side, "offer" or "want", or with nil on either.
function Draft.SetSide(d, side)
    if side == d.item.cond.side then return end
    d.item.cond.side = side
    changed(d)
end

--- How many rows of words the builder shows: there is always one to begin with.
function Draft.Rows(d) return math.max(1, #(d.item.cond.any or {})) end

--- Whether a condition holds no word to look for and no pattern.
function Draft.IsEmpty(d)
    local cond = d.item.cond
    if cond.regex then return false end
    for _, row in ipairs(cond.any) do if #row > 0 then return false end end
    return true
end

--- What stands in the text box or the pattern box.
function Draft.Text(d)
    if d.text then return d.text end
    local cond = d.item.cond
    if d.view == "regex" then return cond.regex or "" end
    return not cond.regex and NS.RuleText.Format(cond) or ""
end

-- A pattern may be fine and still have a word beside it that is not: only the pattern itself is judged here.
local function readRegex(d, text)
    local cond = { regex = text }
    local works, err = NS.Rules.Compile(cond)
    if not works then return nil, err end
    cond.none, cond.side = d.item.cond.none, d.item.cond.side
    return cond
end

--- Take what was typed in the text box or the pattern box. While it cannot be read the rule keeps its last condition.
function Draft.Type(d, text)
    local cond, err
    if d.view == "regex" then cond, err = readRegex(d, text) else cond, err = NS.RuleText.Parse((text:gsub("|", " "))) end
    if cond and cond.side and d.item.source then cond, err = nil, L["An addon's line is neither an offer nor wanted. Take the = out."] end
    if cond then
        d.item.cond, d.err = cond, nil
        -- kept as typed: written anew it would jump under the player's hands
        d.text = text
    else
        d.text, d.err = text, err
    end
    d.dirty = true
end

--- Look at the condition as "builder", "text" or "regex". Every view shows the last condition that could be read; what was
--- typed and could not is there again when the player comes back to it, if nothing else changed.
function Draft.SetView(d, view)
    if view == d.view then return end
    local back = d.unread
    d.unread = d.err and { view = d.view, text = d.text } or back
    d.text, d.err, d.view = nil, nil, view
    if back and back.view == view then
        d.unread = nil
        Draft.Type(d, back.text)
    end
end

--- Look at what other addons print ("addon") or, with nil, at what players say. The side and the channels are for players and the
--- addons for the other: they go, and are there again when the player changes it back.
function Draft.SetSource(d, source)
    local item, back = d.item, d.other or {}
    if source == item.source then return end
    d.other = { side = item.cond.side, channels = item.channels, addons = item.addons }
    item.source, item.cond.side, item.channels, item.addons = source, back.side, back.channels, back.addons
    local typed, unread = d.err and d.text, d.unread
    changed(d)
    d.unread = unread
    if typed then Draft.Type(d, typed) end      -- what could not be read is not lost
end

-- All of a rule that stands beside its words or its pattern, as one string to compare.
local function besideOf(item)
    local cond, parts = item.cond, { item.name or "", item.newTag or "", item.cond.side or "", item.source or "" }
    for _, list in ipairs({ item.tags or {}, item.channels or {}, item.addons or {}, cond.none or {} }) do
        parts[#parts + 1] = table.concat(list, "\1")
    end
    return table.concat(parts, "\2")
end

--- Turn the words into a pattern. True, or nil and a sentence saying why it cannot. A rule without words begins with an
--- empty pattern.
function Draft.ToRegex(d)
    local cond, err
    if Draft.IsEmpty(d) then
        cond = { regex = "", none = d.item.cond.none, side = d.item.cond.side }
    else
        cond, err = NS.Rules.ToRegex(d.item.cond)
    end
    if not cond then return nil, err end
    d.words, d.wordsDirty = d.item.cond, d.dirty
    setCond(d, cond)
    d.beside = besideOf(d.item)
    d.view = "regex"
    return true
end

--- Go back to words: those the pattern was made from just now, or none while there is no pattern yet. What was changed beside
--- the pattern stays. True, or nil and a sentence, for a pattern cannot be read back into words.
function Draft.ToWords(d)
    local cond = d.item.cond
    if d.words then
        local dirty = d.wordsDirty or besideOf(d.item) ~= d.beside
        d.words.none, d.words.side = cond.none, cond.side
        setCond(d, d.words)
        d.dirty = dirty
    elseif cond.regex ~= "" then
        return nil, L["A pattern cannot be turned back into words. Make a new rule for that."]
    else
        setCond(d, { any = {}, none = cond.none or {}, side = cond.side })
    end
    d.words, d.beside, d.view = nil, nil, "builder"
    return true
end

function Draft.HasTag(d, id)
    if id == Draft.NEW_TAG then return d.item.newTag ~= nil end
    for _, tag in ipairs(d.item.tags) do if tag == id then return true end end
    return false
end

-- Put `value` in a list or take it out.
local function flip(list, value)
    for i, v in ipairs(list) do
        if v == value then return table.remove(list, i) end
    end
    list[#list + 1] = value
end

function Draft.FlipTag(d, id)
    d.dirty = true
    if id == Draft.NEW_TAG then
        d.item.newTag = not d.item.newTag and d.offered or nil
        return
    end
    flip(d.item.tags, id)
    -- a rule that is off only because its tags were removed works again with another one
    if d.item.held then d.item.enabled = #d.item.tags > 0 end
end

-- The same for a list that is not there while it is empty; nil empties it.
local function flipIn(d, field, value)
    local list = value and (d.item[field] or {}) or nil
    if list then flip(list, value) end
    d.item[field] = list and #list > 0 and list or nil
    d.dirty = true
end

--- Count only in this channel as well, or not any more; nil for everywhere. The last one taken out means everywhere.
function Draft.FlipChannel(d, key) flipIn(d, "channels", key) end

--- The same for an addon, by its folder: look at what it prints as well, or not any more; nil for any addon.
function Draft.FlipAddon(d, folder) flipIn(d, "addons", folder) end

--- Whether its square shows a rule as on: what the saved rule says, as the switch works on that one at once. One that is off
--- only because its tag was removed goes by the draft, as soon as that gives another.
function Draft.IsOn(d)
    local saved = not d.new and NS.Rules.Get("rules", d.item.id) or d.item
    if saved.held and NS.Rules.GivesTag(d.item) then saved = d.item end
    return saved.enabled ~= false
end

--- Switch a rule on or off. That is done at once for a saved one, and none of its other changes is saved with it. One
--- whose tags were removed cannot be switched on before it has another.
function Draft.SetEnabled(d, on)
    local item
    if not d.new then
        item = NS.Rules.Copy("rules", d.item.id)
        if not item then return nil, L["It is not there any more."] end
    end
    if on and (item or d.item.held) and not NS.Rules.GivesTag(d.item) and not (item and NS.Rules.GivesTag(item)) then
        return nil, L["This rule is off because its tag was removed. Give it another tag first."]
    end
    if item then
        item.enabled, item.held = on, nil
        local id, err = NS.Rules.Save("rules", item)
        if not id then return nil, err end
    end
    d.item.enabled, d.item.held = on, nil
    return true
end

--- What is wrong with it, for the player; nil when all is well.
function Draft.Problem(d)
    if d.err then return d.err end
    if d.kind == "lists" then
        return NS.Rules.NameProblem(d.item.id, not d.new) or #d.item.words == 0 and L["This list has no words yet."] or nil
    end
    return NS.Rules.ProblemOf(d.item)
end

--- Save it and forget the draft. Answers the id, or nil and a sentence.
function Draft.Save(d)
    if d.err then return nil, d.err end
    if d.item.name then d.item.name = d.item.name:gsub("|", " "):match("^%s*(.-)%s*$") end      -- no code of the client's
    if d.new and d.kind == "lists" then
        local problem = NS.Rules.NameProblem(d.item.id) or NS.Rules.Get("lists", d.item.id) and L["There is a list with that name already."]
        if problem then return nil, problem end
    end
    if d.kind == "rules" and not d.item.source and Draft.IsEmpty(d) then
        return nil, L["A rule for players needs a word to look for before it can be saved."]
    end
    local save = d.save or function(item) return NS.Rules.Save(d.kind, item) end
    local id, err = save(d.item)
    if not id then return nil, err end
    drafts[d.key] = nil
    return id
end
