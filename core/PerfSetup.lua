local addonName, NS = ...
-- core/PerfSetup.lua — NS.Perf from LibKa0s-Perf-1.0 (performance): the declared buckets, the
-- capture ring ChatSorterPerfDB, and the `perf` verb's act. No `decorate` hook: the library draws
-- the panel's close control from addonName.
--
-- A module that adds a hot path declares its key in `buckets` and brackets the path in the gated shape
-- (performance-§2).
--
-- LOAD-BEARING: hands NS.Lifecycle (core/LifecycleSetup.lua) to the library at FILE SCOPE.

local lib = LibStub and LibStub("LibKa0s-Perf-1.0", true)
if not lib then
    NS.Perf = {
        on        = false,
        suspended = false,
        Note      = function() end,
        OnCommand = function()
            return { NS.L["%s, so performance measurement is unavailable."]:format(NS.LIBKA0S_MISSING) }
        end,
    }
    return
end

NS.Perf = lib:New({
    name      = addonName,
    addonName = addonName,
    title     = NS.Constants.BRAND_SHORT,   -- the perf window's title: the bare addon name
    slash     = "/cs",
    version   = NS.version,
    sv        = addonName .. "PerfDB",
    -- Each is reached by a real bracket (tests/test_perf.lua):
    buckets   = {
        { key = "chatLine" },   -- modules/Listen.lua, one chat line read, once for the event and once a window
        { key = "addonLine" },  -- modules/AddonLines.lua, one line without a chat event traced to its addon
        { key = "addonBatch" }, -- modules/AddonLines.lua, one step of filing them and taking them out
        { key = "learnStep" },  -- modules/Learn.lua, one step of looking for suggestions
        { key = "boardDraw" },  -- modules/Board.lua, one draw of the open board, read, ordered and painted
        { key = "floatDraw" },  -- modules/Float.lua, one draw of the floating ring, ticker and tag stack that can be seen
        { key = "floatMotion" }, -- modules/Motion.lua, one frame of what moves on the floating buttons
        { key = "brokerDraw" }, -- modules/Broker.lua, the title made anew, and written if it changed
    },
    -- The stand-down latch: a capture holds `perf`, which is the same teardown as `disabled`.
    lifecycle = NS.Lifecycle,
    log = function(line)
        if NS.DebugLog and NS.DebugLog.Add then NS.DebugLog:Add("Perf", line) else NS.Print(line) end
    end,
    print   = function(line) NS.Print(line) end,
    showLog = function()
        if NS.DebugLog and NS.DebugLog.Show and not NS.DebugLog:IsShown() then NS.DebugLog:Show() end
    end,
})
