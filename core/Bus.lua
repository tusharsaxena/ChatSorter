local addonName, NS = ...
-- core/Bus.lua — every message name, declared once (architecture-§4), and the bus record that
-- stands subscriptions down and back up with the addon (LibKa0s-Bus-1.0).
--
-- A misspelled literal is a message nobody receives and nothing goes red; through these constants
-- the same typo is a nil name, and the Catalog makes a publisher's typo raise too.

local Bus = LibStub and LibStub("LibKa0s-Bus-1.0", true)
if not Bus then
    -- Degrade, never error: a target stub with the library table's surface. It keeps its targets,
    -- so the stand-down still takes every event and message down (slash-commands-§7, review
    -- F-010); the degraded load re-registers nothing on stand-up (a /reload brings it back).
    Bus = {
        New = function(_, d)
            local targets = {}
            return {
                name = d and d.name,
                NewTarget = function()
                    local AceEvent = LibStub and LibStub("AceEvent-3.0", true)
                    if not AceEvent then return nil end
                    local t = {}
                    AceEvent:Embed(t)
                    targets[#targets + 1] = t
                    return t
                end,
                StandDown = function()
                    for _, t in ipairs(targets) do
                        t:UnregisterAllEvents()
                        t:UnregisterAllMessages()
                    end
                    return #targets
                end,
                StandUp   = function() return 0, {} end,
            }
        end,
        Catalog = function(_, messages) return messages end,
    }
end
NS.__busLib = Bus   -- the surface-parity case reads the stub through this

-- The one publisher target (SendMessage fans out to every receiver).
NS.bus = NS.bus or {}
LibStub("AceEvent-3.0"):Embed(NS.bus)

-- Every consumer registers on its OWN target from here (CallbackHandler keys by message+target).
NS.busRecord = Bus:New{ name = addonName, isDown = function() return NS.IsStoodDown() end }
function NS.NewBusTarget() return NS.busRecord:NewTarget() end
function NS.BusStandDown() return NS.busRecord:StandDown() end
function NS.BusStandUp()
    local replayed, rejected = NS.busRecord:StandUp()
    if #rejected > 0 and NS.State.debug then NS.Debug("Bus", "rejected on stand-up: %s", table.concat(rejected, ", ")) end
    return replayed
end

-- <Event> is PascalCase and names what happened (naming-cheatsheet). Senders and payloads:
NS.MSG = Bus.Catalog(addonName, {
    -- core/ChatSorter.lua whenever test mode turns on or off (the switch, combat, the stand-down). Payload: on (boolean).
    TEST_MODE_CHANGED = "Ka0s_ChatSorter_TestModeChanged",
    -- modules/Rules.lua when a rule's pattern ran into the step limit too often and the rule is off until the next
    -- login. Payload: the rule's id.
    RULE_STOPPED = "Ka0s_ChatSorter_RuleStopped",
    -- modules/Store.lua when what the board shows changed: a line filed, a row's tags changed, rows taken out, a
    -- player muted or not any more. Payload: the row's id, or nil when it is about more than one; and, for a message that
    -- was filed, whether its row is new (nil when no message came). It may come from
    -- inside the client's chat code and many times a second, so a subscriber notes it and draws later.
    ROWS_CHANGED = "Ka0s_ChatSorter_RowsChanged",
    -- modules/Rules.lua when a tag was made, saved, removed or put back, and modules/Judge.lua when it got another chat
    -- setting. Payload: the tag's id, or nil for
    -- more than one. An import also sends one for each chat setting, so a subscriber draws later.
    TAGS_CHANGED = "Ka0s_ChatSorter_TagsChanged",
    -- modules/Learn.lua when the open suggestions changed. Payload: the id of a new one, or nil for any other change.
    SUGGESTIONS_CHANGED = "Ka0s_ChatSorter_SuggestionsChanged",
    -- modules/AddonLines.lua once for each batch of lines other addons printed, however many came. Payload: a table
    -- { taken, rows, lines, errors }: how many went out of chat, the ids of the rows they were filed under, each once, for a
    -- row with lines that went out how many, by its id, and true by its id for a row that looks like an error.
    ADDON_LINES = "Ka0s_ChatSorter_AddonLines",
})
