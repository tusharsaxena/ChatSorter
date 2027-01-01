local addonName, NS = ...
-- core/WidgetsSetup.lua — NS.Widgets from LibKa0s-Widgets-1.0, and this addon's thin wrappers over it:
-- the fade, the window's footer, the list, the search box, the save box and the menu (each stamped with this addon's skin owner), with honest degraded
-- answers when the library is absent. Reached too: TestStrip (the window's test and sim strips,
-- `dock = "title"`), HeaderButtons (its title-bar marks) and Fold (its fold; absent here, so no fold).

local W = LibStub and LibStub("LibKa0s-Widgets-1.0", true)

-- Degrade, never error: no strip and no marks; the window keeps a plain close control
-- (modules/Window.lua).
NS.Widgets = W or {
    TestStrip     = function() return nil end,
    HeaderButtons = function() return nil end,
    CloseMenu     = function() end,
}

-- ── the fade (standalone-windows, *Fading in and out*) ───────────────────────────────────────
-- The Chat Sorter window shows and hides through the library's fader (WidgetsFade): a fade-in on
-- show, a fade-out before the real Hide, a press during a fade-out reverses it. The owner is this
-- addon's folder; its config is the profile's General > Window tab (`general`, defaults/Profile.lua),
-- read at every show and hide, so a write or a profile switch needs nothing else. With no library
-- (or a copy before the fader) the plain Show and Hide.

local function fader() return W and type(W.FadeShow) == "function" and W or nil end

--- Register this addon's fade config with the library (OnInitialize): the library's own windows (the
--- debug console, the copy window, the perf panel, the sim panel) follow it too.
function NS.RegisterFadeConfig()
    local F = fader()
    if not F then return end
    F.RegisterFade(addonName, function()
        local p = NS.db and NS.db.profile
        return p and p.general or nil
    end)
end

--- Attach the fader to `frame` with `alpha` its resting alpha (the window's opacity setting).
--- Answers the fader, or nil with no library.
function NS.Fader(frame, alpha)
    local F = fader()
    if not (F and type(F.Fader) == "function") then return nil end
    return F.Fader(frame, { owner = addonName, alpha = alpha })
end

--- Show `frame` with a fade (a fade-out under way reverses).
function NS.FadeShow(frame)
    local F = fader()
    if F then return F.FadeShow(frame, addonName) end
    frame:Show()
    return true
end

--- Hide `frame` after a fade-out.
function NS.FadeHide(frame)
    local F = fader()
    if F then return F.FadeHide(frame, addonName) end
    frame:Hide()
    return true
end

--- Whether `frame` is LOGICALLY shown: false from the start of a fade-out (C5).
function NS.FadeShown(frame)
    local F = fader()
    if F then return F.FadeShown(frame) == true end
    return frame:IsShown() == true
end

--- A window footer (the library's W.Footer, Widgets minor 27; standalone-windows' *The footer*): no
--- fill, a hairline in the skin's `divider` along its top, `FOOTER.HEIGHT` tall across `parent`'s
--- bottom edge, born shown, painted for this addon's skin owner. Nil when the library is absent.
--- @param parent table the frame whose bottom edge it spans
--- @param opts table|nil W.Footer's opts; `owner` is always this addon
--- @return table|nil
function NS.MakeFooter(parent, opts)
    if not W or type(W.Footer) ~= "function" then return nil end
    local o = {}
    for k, v in pairs(opts or {}) do o[k] = v end
    o.owner = addonName
    return W.Footer(parent, o)
end

-- What a footer measures with no library: the published figures at Widgets minor 27, so a degraded
-- window lays its rows out the same (it draws no hairline and no grip).
local FOOTER_FALLBACK = { HEIGHT = 24, PAD = 8 }

--- A footer with no library (a degraded install only; with the library every footer is W.Footer,
--- anti-pattern #118): a bare frame of the same height across `parent`'s bottom edge with W.Footer's two
--- lines and their setters, no hairline and no grip corner, so the window's paint runs unchanged.
--- @param parent table
--- @return table { left, right, SetLeft, SetRight, SetGrip }
function NS.BareFooter(parent)
    local pad = FOOTER_FALLBACK.PAD
    local foot = CreateFrame("Frame", nil, parent)
    foot:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, 0)
    foot:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
    foot:SetHeight(FOOTER_FALLBACK.HEIGHT)
    foot.right = foot:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    foot.right:SetPoint("RIGHT", foot, "RIGHT", -pad, 0)
    foot.right:SetJustifyH("RIGHT")
    foot.left = foot:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    foot.left:SetPoint("LEFT", foot, "LEFT", pad, 0)
    foot.left:SetPoint("RIGHT", foot.right, "LEFT", -pad, 0)
    foot.left:SetJustifyH("LEFT")
    for _, fs in ipairs({ foot.left, foot.right }) do
        fs:SetWordWrap(false)
        NS.Skin.Text(fs, "text.muted")
    end
    foot.SetLeft = function(self, text) self.left:SetText(type(text) == "string" and text or "") end
    foot.SetRight = function(self, text) self.right:SetText(type(text) == "string" and text or "") end
    foot.SetGrip = function() end
    return foot
end

-- `opts` with this addon as its owner, in a table of its own.
local function owned(opts)
    local o = {}
    for k, v in pairs(opts or {}) do o[k] = v end
    o.owner = addonName
    return o
end

--- A list of any length drawn through a fixed set of rows (W.VirtualList). Nil when the library is absent.
function NS.MakeList(parent, opts)
    if not W or type(W.VirtualList) ~= "function" then return nil end
    return W.VirtualList(parent, owned(opts))
end

--- A search box (W.SearchBox). Nil when the library is absent.
function NS.MakeSearchBox(parent, width, opts)
    if not W then return nil end
    return W.SearchBox(parent, width, owned(opts))
end

--- A text box whose text is stored on Enter or its Save button and which shows whether it is (W.SaveBox). Say what it is
--- for with NS.BindSaveBox, and extend it with HookScript, never SetScript. Nil when the library is absent.
function NS.MakeSaveBox(parent, width, opts)
    if not W or type(W.SaveBox) ~= "function" then return nil end
    return W.SaveBox(parent, width, owned(opts))
end

--- Say what a save box is for and what is stored for it, on every paint. Another key keeps the old one's unsaved text,
--- brings back the new one's and lets go of the keys.
function NS.BindSaveBox(box, key, stored) W.SaveBoxBind(box, key, stored) end

-- A press on what a menu was opened from does not close it, since a button's own second click does that. A menu at the pointer has no
-- such button, and what it was opened from may be as large as the screen, so it is opened from this, which no press is ever on.
local POINTER = { IsMouseOver = function() return false end }

--- Open the shared popup menu under `anchor`, or at the pointer with `opts.cursor`, where any press outside it closes it. Nil when
--- the library is absent.
function NS.ContextMenu(anchor, rows, opts)
    if not W or type(W.ContextMenu) ~= "function" then return nil end
    local o = owned(opts)
    o.check = o.check or NS.Icon("confirm")
    return W.ContextMenu(o.cursor and POINTER or anchor, rows, o)
end

--- Close the shared popup menu behind every dropdown in the process, if one is open. A no-op on a
--- degraded install.
function NS.CloseMenu()
    if W then W.CloseMenu() end
end
