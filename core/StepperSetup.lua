local addonName, NS = ...
-- core/StepperSetup.lua — long work in small steps, and work that can wait for a quiet moment after the login
-- (performance-§13), both through LibKa0s-Stepper-1.0.
--
-- Without the library a stepper never starts: learning looks for nothing and addon lines stay in chat, both of which
-- are safe. What waits for a quiet moment then goes by a timer.
--
-- LOAD ORDER. After core/LifecycleSetup.lua, whose latch stops every step while the addon is off.
local lib = LibStub and LibStub("LibKa0s-Stepper-1.0", true)
if lib and type(lib.WhenIdle) ~= "function" then lib = nil end

local IDLE_S = 5      -- how long after the login a quiet moment is taken to be, without the library

--- @param name string what the debug log calls it
--- @param budget number how long a step may take, in milliseconds
--- @param step function step(budget), one a frame, true when done
--- @param combat string|nil "run" to go on in combat; without it a step waits for the end of the fight
--- @return table with Start, Cancel and IsRunning
function NS.NewStepper(name, budget, step, combat)
    if not lib then
        local function no() return false end
        return { Start = no, Cancel = no, IsRunning = no }
    end
    -- a step that took too long is worth a line, each run that ended well is not
    local function slow(tag, message) if message:find("(over the", 1, true) then NS.Debug(tag, "%s", message) end end
    return lib:New({ name = name, budget = budget, step = step, combat = combat, lifecycle = NS.Lifecycle, debug = slow })
end

--- Run `fn` once this session, some seconds after the login and out of combat, unless the addon is off by then.
function NS.WhenIdle(key, fn)
    local function run() if not NS.Lifecycle:IsDown() then fn() end end
    if lib then return lib.WhenIdle(addonName .. ":" .. key, run) end
    NS.addon:ScheduleTimer(run, IDLE_S)
end
