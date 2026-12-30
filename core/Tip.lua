local addonName, NS = ...
-- core/Tip.lua — NS.Tip.Attach(frame, text, place), the one way a control of this addon's window gets a
-- tooltip. `text` is a string, or a function of the frame that answers one, read on every hover; nil or ""
-- shows none. The hover pair is HookScript'd, so a control's own scripts keep running, and a second call
-- on the same frame changes its words and hooks nothing more.
--
-- WHERE IT OPENS (standalone-windows, *Tooltip placement*), through LibKa0s-Tooltip-1.0's ShowLines:
-- `place` "chrome" for a strip, a footer mark or a toolbar's control (centered above it); nil for the
-- body. Without the library, the client's own tooltip above the control.
--
-- LOAD ORDER. Conventional: modules/Window.lua calls it at CALL time.

NS.Tip = NS.Tip or {}
local Tip = NS.Tip

local Lib = LibStub and LibStub("LibKa0s-Tooltip-1.0", true)
if Lib and type(Lib.ShowLines) ~= "function" then Lib = nil end   -- a copy before Tooltip minor 2

local specs = setmetatable({}, { __mode = "k" })   -- [frame] = { text, place }

local function onEnter(frame)
    local spec = specs[frame]
    local text = spec.text
    if type(text) == "function" then text = text(frame) end
    if type(text) ~= "string" or text == "" then return end
    if Lib then
        Lib.ShowLines(frame, nil, { text }, spec.place, { skin = addonName })
    elseif GameTooltip then
        GameTooltip:SetOwner(frame, "ANCHOR_TOP")
        GameTooltip:SetText(text, nil, nil, nil, nil, true)
        GameTooltip:Show()
    end
end

local function onLeave(frame)
    if Lib then
        Lib.HideFor(nil, frame)
    elseif GameTooltip and GameTooltip:IsOwned(frame) then
        GameTooltip:Hide()
    end
end

--- Give `frame` a tooltip (see the header). A plain frame takes the mouse from here on.
--- @param frame table
--- @param text string|function
--- @param place string|nil "chrome", or nil for a body element
function Tip.Attach(frame, text, place)
    local hooked = specs[frame] ~= nil
    specs[frame] = { text = text, place = place }
    if hooked then return end
    frame:EnableMouse(true)
    frame:HookScript("OnEnter", onEnter)
    frame:HookScript("OnLeave", onLeave)
end
