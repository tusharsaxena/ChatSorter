local addonName, NS = ...
-- modules/Sim.lua — the simulator's session host, on LibKa0s-Sim-1.0 (preview-mode, *The in-game
-- simulator*; the host contract H1-H10 is in libs/LibKa0s's docs/api/Sim/). Binds NS.SimSeam
-- (core/SimSetup.lua) to one session with Sim:New and publishes it as NS.Sim. Everything that is
-- Chat Sorter's own lives on NS.SimHost, never on the library's instance.
--
-- THE SCENARIOS and the play of their steps are modules/SimScenario.lua's (Host.SCENARIOS, Host.Play).
--
-- SAVED DATA (H4). A session writes nothing: its ads, rules, mutes and suggestions are in a world of their own
-- (core/World.lua), which is dropped at the stop. The window is closed again when the session opened it.
--
-- THE THREE SURFACES (H7): the `sim` verb (settings/Slash.lua), the launcher's Sim mode entry and the
-- Master controls Sim mode checkbox, all through core/SimSetup.lua's one pair.
--
-- WHAT REFUSES A START (H1): stood down, test mode on, in combat, in an instance, in a group. The library
-- reads the refusal inside the seam's Live, so the live world answers, never a simulated one.
--
-- WHAT ENDS IT (H6): combat (core/ChatSorter.lua addon:OnEnterCombat), the stand-down (NS.SimStandDown),
-- and /reload trivially: nothing is saved.

NS.SimHost = NS.SimHost or {}
local Host = NS.SimHost
local L = NS.L

--- The start's refusal line, or nil to allow it (H1).
--- @return string|nil
function Host.Refusal()
    local stood = NS.StoodDownRefusal()
    if stood then return stood end
    if NS.IsTestMode() then return L["The simulator cannot start while test mode is on."] end
    if NS.Compat.InCombatLockdown() then return L["The simulator cannot start in combat."] end
    if NS.Compat.IsInInstance() then return L["The simulator cannot start in an instance."] end
    if NS.Compat.IsInGroup() then return L["The simulator cannot start while you are in a group."] end
    return nil
end

--- A session's preparation (the seam is already on): a world of its own, the window shown, then ready at once.
--- @param session table
function Host.Prepare(session, _, _, ready)
    NS.World.Enter("sim")
    session.csOpened = not NS.Window.IsShown()
    NS.Window.Show()
    ready()
end

--- Fire `event` at exactly the handlers the client's registration calls (H3): the NS.FEATURE_EVENTS rows
--- for it, in row order, each under pcall; an event the client rejected at registration runs nothing.
--- Answers how many handlers ran. A line of chat goes to the listener, and `csHidden` on the session then says
--- whether chat hides it.
--- @param event string
--- @return number
function Host.Deliver(event, ...)
    local hidden = NS.Listen.Simulate(event, ...)
    if hidden ~= nil then
        NS.Sim:Session().csHidden = hidden
        return 1
    end
    for _, rejected in ipairs(NS.rejectedEvents or {}) do
        if rejected == event then return 0 end
    end
    local _, by = NS.FeatureEvents()
    local n, addon = 0, NS.addon
    for _, method in ipairs(by[event] or {}) do
        local fn = addon[method]
        if type(fn) == "function" then
            n = n + 1
            local ok, err = pcall(fn, addon, event, ...)
            if not ok then NS.Debug("Sim", "%s: %s raised: %s", event, method, err) end
        end
    end
    return n
end

--- The stop (the seam is off): the window goes back to how the player left it, with their own board.
--- @param session table|nil
function Host.Cleanup(session)
    if session and session.csOpened then NS.Window.Hide() end
    if NS.World.Demo() == "sim" then NS.World.Leave() end
end

--- The window the panel docks beside: the Chat Sorter window while it is shown, else nil (it floats).
function Host.PanelAnchor()
    local f = NS.Window.Frame()
    if f and NS.FadeShown(f) then return f end
    return nil
end

--- An open settings page re-reads the Sim mode box (anti-pattern #112).
function Host.RepaintSettings()
    local H = NS.Helpers
    if H and H.RefreshScalars then H.RefreshScalars() end
end

-- How long the run waits after a step, in seconds: long enough to read what it did.
local STEP_S = 3

-- The stop lines for the host's own reasons.
local STOP_TEXT = {
    combat    = L["Simulation stopped: you entered combat."],
    standDown = L["Simulation stopped: the addon stood down."],
}

-- The library's lines in this addon's words. STARTED makes the saved-data claim the library leaves to
-- its host (H4).
local LINES = {
    STARTED = L["Simulation started (%s): nothing here is saved."],
}

local Lib = LibStub and LibStub("LibKa0s-Sim-1.0", true)
if Lib then
    NS.Sim = Lib:New({
        name = addonName,
        seam = NS.SimSeam,
        slash = "/cs sim",
        deliver = function(event, ...) return Host.Deliver(event, ...) end,
        isStoodDown = function() return NS.IsStoodDown() end,
        scenarios = Host.SCENARIOS,
        stepDelay = STEP_S,
        prepare = function(...) return Host.Prepare(...) end,
        play = function(...) return Host.Play(...) end,
        refusal = function(opts) return Host.Refusal(opts) end,
        stopText = STOP_TEXT,
        L = LINES,
        print = function(line) NS.Print(line) end,
        debug = function(_, fmt, ...) NS.Debug("Sim", fmt, ...) end,
        panel = {
            title = NS.Constants.BRAND_SHORT .. " - SIM",
            anchorTo = function() return Host.PanelAnchor() end,
            onShown = function() Host.RepaintSettings() end,
            check = NS.Icon("confirm"),
            -- Pinned while a session runs (Sim minor 8): the panel is the session's marker.
            close = "session",
        },
    })
end
-- Library absent: NS.Sim is core/SimSetup.lua's inert stub.

-- The window's sim strip and the Master controls box follow the session: a listener runs on every
-- transition, and only a change in IsActive repaints.
NS.Sim:OnStop(function(session) Host.Cleanup(session) end)

local wasActive = false
NS.Sim:AddListener(function(sim)
    local active = sim:IsActive()
    if active == wasActive then return end
    wasActive = active
    NS.Window.RefreshStrips()
    Host.RepaintSettings()
end)
