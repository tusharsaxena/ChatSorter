local _, NS = ...
-- modules/Judge.lua — one message in, a verdict out: which tags it gets, whether it goes on the board and whether chat
-- hides it. The steps: docs/data-flow.md, "Judging a message". No frame and no client call: what only the client knows
-- comes through the seam below.
--
-- THE ONE WRITER of `profile.tags` and `profile.rules` (architecture-§5): SetTagChat, SetTagAlert, ForgetTag, SetRuleAlert, ForgetRule.
local Judge = {}
NS.Judge = Judge

--- How long a row must have been quiet before "show once" shows it again, in seconds.
Judge.QUIET = 30 * 60
--- How many of the latest lines are remembered.
Judge.REMEMBERED = 512

-- ---------------------------------------------------------------------------------------------
-- THE SEAM: { watched, known, now }, functions the listener wires.
--   watched(msg)  whether this channel or kind of chat is read
--   known(msg)    "self", "friend", "guild", "group" or "unsure" for someone who is never hidden, else nil
--   now()         the time in seconds, which goes on counting between sessions
-- Without one every message passes, because nobody could tell a friend's.
-- ---------------------------------------------------------------------------------------------

local seam
local lines, verdicts = {}, {}      -- the remembered lines, each in the slot its id gives

-- A demo's lines have numbers of their own (core/World.lua).
NS.World.Hold(function(to)
    local was = { lines = lines, verdicts = verdicts }
    to = to or { lines = {}, verdicts = {} }
    lines, verdicts = to.lines, to.verdicts
    return was
end)

function Judge.SetSeam(to)
    seam, lines, verdicts = to, {}, {}
end

-- ---------------------------------------------------------------------------------------------
-- WHAT CHAT SHOWS
-- ---------------------------------------------------------------------------------------------

-- D9: any "block" hides it, otherwise the most visible setting wins.
local RANK = { hide = 1, once = 2, show = 3, block = 4 }

--- The chat setting on this profile of a tag as NS.Rules hands it out, also of one that was removed and may come back:
--- "show", "once", "hide" or "block".
function Judge.ChatOf(tag)
    local mine = NS.World.Db().profile.tags[tag.id]
    return mine and mine.chat or tag.chat
end

--- A tag's chat setting on this profile; nil for a tag that is not there.
function Judge.TagChat(id)
    local tag = NS.Rules.Get("tags", id)
    return tag and Judge.ChatOf(tag)
end

-- Keep one part of what is saved for a tag, or with nil nothing of it.
local function savePart(id, part, value)
    local mine = NS.World.Db().profile.tags[id] or {}
    mine[part] = value
    NS.World.Db().profile.tags[id] = next(mine) ~= nil and mine or nil
end

--- Set it. Only what differs from the tag's own start is saved. False for a tag or a setting that is not there.
function Judge.SetTagChat(id, chat)
    local tag = NS.Rules.Get("tags", id)
    if not tag or not RANK[chat] then return false end
    savePart(id, "chat", chat ~= tag.chat and chat or nil)
    NS.Debug("Judge", "tag %s: chat = %s", id, chat)
    NS.bus:SendMessage(NS.MSG.TAGS_CHANGED, id)
    return true
end

--- Whether the player wants to be told of ads with this tag, on this profile.
function Judge.TagAlert(id)
    local mine = NS.World.Db().profile.tags[id]
    return mine ~= nil and mine.alert == true
end

--- Set it. False for a tag that is not there.
function Judge.SetTagAlert(id, on)
    if not NS.Rules.Get("tags", id) then return false end
    savePart(id, "alert", on and true or nil)
    NS.Debug("Judge", "tag %s: alert = %s", id, on)
    return true
end

--- Forget what every profile has saved for a tag that will never come back.
function Judge.ForgetTag(id)
    for _, profile in pairs(NS.World.Db().sv.profiles or {}) do
        if profile.tags then profile.tags[id] = nil end
    end
end

--- Whether the player wants to be told of ads this rule matches, on this profile.
function Judge.RuleAlert(id)
    local mine = NS.World.Db().profile.rules[id]
    return mine ~= nil and mine.alert == true
end

--- Set it. False for a rule that is not there.
function Judge.SetRuleAlert(id, on)
    if not NS.Rules.Get("rules", id) then return false end
    NS.World.Db().profile.rules[id] = on and { alert = true } or nil
    NS.Debug("Judge", "rule %s: alert = %s", id, on)
    return true
end

--- Forget what every profile has saved for a rule that will never come back.
function Judge.ForgetRule(id)
    for _, profile in pairs(NS.World.Db().sv.profiles or {}) do
        if profile.rules then profile.rules[id] = nil end
    end
end

--- The setting that wins among these tags; "show" when there is none. For a line an addon printed `addon` is its folder: one
--- the player set to Show (modules/AddonLines.lua) counts as one more tag set to Show.
function Judge.Decide(tags, addon)
    local best = addon and NS.AddonLines.Chat(addon) == "show" and "show" or nil
    for _, id in ipairs(tags) do
        local chat = Judge.TagChat(id)
        if chat and (not best or RANK[chat] > RANK[best]) then best = chat end
    end
    return best or "show"
end

-- ---------------------------------------------------------------------------------------------
-- THE LANGUAGE FILTER: a tag for messages that are mostly in another script (modules/Script.lua). No rule gives it. It is
-- off while the tag is removed or no script is on.
-- ---------------------------------------------------------------------------------------------

--- The tag it gives.
Judge.LANGUAGE_TAG = "languages"

-- Its settings, or nil while it is off.
local function filterNow()
    if not NS.Rules.Get("tags", Judge.LANGUAGE_TAG) then return nil end
    local conf = NS.World.Db().profile.languages
    for _, key in ipairs(NS.Script.KEYS) do
        if conf[key] then return conf end
    end
end

--- Whether only rules for other addons give a tag and no player's ad on the board has it, so that what goes by players' ads, as
--- alerts and the floating buttons do, says nothing about it. The player can put any tag on an ad by hand, and its repeats keep
--- it. False for a tag nothing gives.
function Judge.OnlyAddons(id)
    if id == Judge.LANGUAGE_TAG then return false end
    local any = false
    for _, rule in ipairs(NS.Rules.All("rules")) do
        for _, tag in ipairs(rule.tags) do
            if tag == id then
                if rule.source ~= "addon" then return false end
                any = true
            end
        end
    end
    return any and not NS.Store.PlayersHave(id)
end

--- The script the filter finds a message in, one of NS.Script.KEYS, or nil. The caller has turned a secret value away.
function Judge.ScriptOf(raw)
    local conf = filterNow()
    return conf and NS.Script.Of(raw, conf)
end

--- What the filter goes by now as one number, another one for every setting of it, to tell a change; 0 while it is off.
function Judge.FilterMark()
    local conf = filterNow()
    if not conf then return 0 end
    local mark = conf.share      -- at most 1, so each script has a power of 2 to itself
    for i, key in ipairs(NS.Script.KEYS) do
        if conf[key] then mark = mark + 2 ^ i end
    end
    return mark
end

-- ---------------------------------------------------------------------------------------------
-- JUDGING
-- ---------------------------------------------------------------------------------------------

-- The two verdicts that say nothing about the message itself, so that most messages cost no table.
local PASS  = { tags = {}, show = "show", hidden = false, filed = false, muted = false }
local MUTED = { tags = {}, show = "hide", hidden = true, filed = false, muted = true }

local function hasSecret(msg)
    local isSecret = NS.Compat.IsSecret
    for _, value in pairs(msg) do
        if isSecret(value) then return true end
    end
    return false
end

-- The tags of a message that got none.
local NONE = {}

-- The tags of every rule that matched, and the filter's for a message in a `script` of its, in the board's order.
local found = {}
local function tagsOf(hits, script)
    for id in pairs(found) do found[id] = nil end
    if script then found[Judge.LANGUAGE_TAG] = true end
    for _, hit in ipairs(hits) do
        for _, id in ipairs(hit.rule.tags) do found[id] = true end
    end
    local tags = {}
    for _, tag in ipairs(NS.Rules.All("tags")) do
        if found[tag.id] then tags[#tags + 1] = tag.id end
    end
    return tags
end

-- Whether chat hides a row this time, and the note on the row of whether chat has shown it since it was last quiet.
local function hides(row, show, known, quiet)
    local seen = row.shown == true and quiet ~= nil and quiet < Judge.QUIET
    local hidden = not known and show ~= "show" and (show ~= "once" or seen)
    NS.Store.SetShown(row.id, seen or not hidden)
    return hidden
end

-- Judged by the row's own tags, which the player may have changed.
local function verdictOf(row, known, quiet)
    local show = Judge.Decide(row.tags, row.addon)
    return {
        tags = row.tags, show = show, hidden = hides(row, show, known, quiet), filed = true, row = row.id,
        muted = false, known = known,
    }
end

local function anyBlocks(tags)
    for _, id in ipairs(tags) do
        if Judge.TagChat(id) == "block" then return true end
    end
    return false
end

-- The tag the player asked to be told about, and the rule when it was the rule they asked for. An ad that is blocked counts
-- only through what blocks it, so that nobody gets in by naming something the player wants.
local function alertOf(row, hits, blocked)
    for _, id in ipairs(row.tags) do
        if Judge.TagAlert(id) and (not blocked or Judge.TagChat(id) == "block") then return id end
    end
    for _, hit in ipairs(hits) do
        local rule = hit.rule
        if Judge.RuleAlert(rule.id) and (not blocked or anyBlocks(rule.tags)) then return rule.tags[1], rule.id end
    end
end

local cleaned      -- filled again for every message

local function judge(msg)
    if not seam.watched(msg) then return PASS end
    if NS.Store.IsMuted(msg.sender) and seam.known(msg) ~= "self" then
        NS.Store.CountMuted(msg.sender, NS.Compat.ClassOf(msg.guid))
        return MUTED
    end
    cleaned = NS.Clean.Text(msg.raw, cleaned)
    local hits = NS.Rules.Match(cleaned, msg.channel)
    local script = Judge.ScriptOf(msg.raw)
    local untagged = #hits == 0 and not script
    -- asked before anything is filed: should it raise, nothing was counted
    local known, now = seam.known(msg), seam.now()
    msg.class = NS.Compat.ClassOf(msg.guid)
    local row, _, quiet = NS.Store.File(msg, cleaned, untagged and NONE or tagsOf(hits, script), now, script)
    -- on the board under Unfiltered, and for chat and for learning a message like any other; a repeat of one the player tagged goes by that
    if untagged and row.tags[1] == nil then return PASS, cleaned end
    local verdict = verdictOf(row, known, quiet)
    if known ~= "self" then verdict.alert, verdict.alertRule = alertOf(row, hits, verdict.show == "block") end
    return verdict, cleaned
end

--- Judge a line another addon printed: { kind = "addon", addon, raw }. The rules for addon lines give its tags; one that none
--- of them matches passes and is not filed. With `keep` chat shows it whatever its tags say. Answers a verdict, as
--- Judge.Message does, without an alert.
function Judge.AddonLine(msg, keep)
    if not seam or hasSecret(msg) then return PASS end
    cleaned = NS.Clean.Text(msg.raw, cleaned)
    local hits = NS.Rules.MatchAddon(cleaned, msg.addon)
    if #hits == 0 then return PASS end
    local row, _, quiet = NS.Store.File(msg, cleaned, tagsOf(hits), seam.now())
    return verdictOf(row, keep and "kept" or nil, quiet)
end

--- Judge a message { lineID, channel, sender, guid, raw, kind }. Answers { tags, show, hidden, filed, row, muted, known }:
--- `show` is the setting that won and `hidden` whether chat hides it this time. For an ad the player asked to be told about,
--- `alert` is its tag and `alertRule` the rule, when the rule is what was asked for. READ ONLY. The second answer is the clean
--- text, good until the next message and there only when the message was read now: a line that comes again, as it does for
--- every chat window, gets the verdict it had.
function Judge.Message(msg)
    if not seam or hasSecret(msg) then return PASS end
    local id = msg.lineID
    local slot = id and id > 0 and id % Judge.REMEMBERED      -- 0 is the client's "no line"
    if slot and lines[slot] == id then return verdicts[slot] end
    local verdict, text = judge(msg)
    if slot then lines[slot], verdicts[slot] = id, verdict end
    return verdict, text
end
