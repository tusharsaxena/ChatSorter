local addonName, NS = ...
-- core/ToastSetup.lua — NS.NewToast, the LibKa0s-Toast-1.0 seam (library-stack-§7). The library owns the queue, the time on
-- the screen, the close mark, the place and the sound; what a toast says is modules/NotifyToast.lua's.
--
-- DEGRADED (the library absent): NS.NewToast answers NS.ToastStub, on which nothing ever shows.
--
-- LOAD-BEARING: modules/NotifyToast.lua calls NS.NewToast at FILE SCOPE.

local Toast = LibStub and LibStub("LibKa0s-Toast-1.0", true)

local function nothing() end

NS.ToastStub = {
    Show = function() return false end, Dismiss = nothing, Remove = function() return 0 end, Clear = nothing,
    Hold = nothing, Release = nothing, Preview = nothing, Pause = nothing, Resume = nothing, Attach = nothing,
    Refresh = nothing, ResetPosition = nothing, SetStack = function() return 1, "DOWN" end,
    Visible = function() return {} end, FrameFor = nothing, SetAlpha = function() return 1 end,
    Current = nothing, Frame = nothing,
    Stats = function()
        return { built = false, shown = false, waiting = 0, held = false, paused = false, sticky = false, keys = {},
            visible = 0, visibleKeys = {}, stack = 1, grow = "DOWN" }
    end,
}

--- A toast for a descriptor (the library's Toast:New), in this addon's skin; the stub without the library.
--- @param d table
--- @return table
function NS.NewToast(d)
    if not Toast then return NS.ToastStub end
    d.owner = d.owner or addonName
    return Toast:New(d)
end
