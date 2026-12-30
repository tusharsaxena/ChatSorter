local _, NS = ...
-- modules/Tabs.lua — NS.Tabs, the tabs of the Chat Sorter window. A tab's own file registers it; one that is not
-- registered has no button, so the strip never offers a page that is not there yet.
--
-- The small window has room for the board alone, so it shows no strip and always the Board tab; going back to the full one
-- shows the tab that was open. Which tab is open lasts for the session.
--
-- A TAB WITH `every` is drawn anew each so many seconds while it is on the screen. That is how one shows numbers that
-- change from inside the client's chat code without hearing of each change.
--
-- LOAD ORDER. Before every file that registers a tab, and after core/ChatSorter.lua (NS.STAND_DOWN), at FILE SCOPE.

NS.Tabs = NS.Tabs or {}
local Tabs = NS.Tabs

-- From left to right, whatever order the files load in.
local ORDER = { "board", "rules", "tags", "muted" }
local TAB_W, TAB_H, TAB_GAP = 104, 24, 2
local HOME = "board"

local specs = {}
local active = HOME
local host           -- the window once built
local timer

-- A demo begins on the board, and leaves the player on the tab they were on (core/World.lua).
NS.World.HoldPage(function(to)
    local was = active
    active = to or HOME
    return was
end)

--- @param key string one of ORDER
--- @param spec table { label, tip, build = fn(pane) once before the first paint, paint = fn(pane) at each paint of the
---   window, footer = fn() -> left, right, every = seconds }
function Tabs.Register(key, spec) specs[key] = spec end

--- The tab on show, which in the small window is always the board.
function Tabs.Active()
    return NS.Window.Layout() == "compact" and HOME or active
end

local function buildTab(strip, key, i)
    local spec = specs[key]
    local tab = CreateFrame("Button", nil, strip)
    tab:SetSize(TAB_W, TAB_H)
    tab:SetPoint("LEFT", strip, "LEFT", (i - 1) * (TAB_W + TAB_GAP), 0)
    tab.label = tab:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tab.label:SetPoint("CENTER", tab, "CENTER", 0, 0)
    tab.label:SetText(spec.label)
    NS.Skin.Tab(tab, { text = tab.label, selected = false })
    tab:SetScript("OnClick", function() Tabs.Select(key) end)
    NS.Tip.Attach(tab, spec.tip, "chrome")
    return tab
end

--- Make the strip and an empty page for each registered tab in the window's body.
function Tabs.Build(f)
    host = f
    local strip = CreateFrame("Frame", nil, f.body)
    strip:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, 0)
    strip:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", 0, 0)
    strip:SetHeight(TAB_H)
    f.tabStrip, f.tabs, f.panes = strip, {}, {}
    local n = 0
    for _, key in ipairs(ORDER) do
        if specs[key] then
            n = n + 1
            f.tabs[key] = buildTab(strip, key, n)
            f.panes[key] = CreateFrame("Frame", nil, f.body)
            f.panes[key]:Hide()
        end
    end
end

-- The page under the strip, or in the strip's place while it is hidden.
local function place(f, pane, compact)
    pane:ClearAllPoints()
    pane:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, compact and 0 or -TAB_H)
    pane:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", 0, 0)
end

--- Write the footer's two lines anew.
function Tabs.PaintFooter()
    local foot, spec = host and host.foot, specs[Tabs.Active()]
    if not (foot and foot.SetLeft) then return end
    local left, right
    if spec and spec.footer then left, right = spec.footer() end
    foot:SetLeft(left or "")
    foot:SetRight(right or "")
end

--- Whether a tab can be seen: the window is open, not folded, and on it.
function Tabs.OnScreen(key)
    return host ~= nil and NS.Window.IsShown() and not NS.Window.IsFolded() and Tabs.Active() == key
end

local function onTimer()
    timer = nil
    local on = Tabs.Active()
    if specs[on] and specs[on].every and Tabs.OnScreen(on) then Tabs.Paint() end
end

--- Show and paint the tab that is open.
function Tabs.Paint()
    if not host then return end
    local compact, on = NS.Window.Layout() == "compact", Tabs.Active()
    host.tabStrip:SetShown(not compact)
    for key, pane in pairs(host.panes) do
        if key ~= on then pane:Hide() end
        local tab = host.tabs[key]
        if tab.on ~= (key == on) then
            tab.on = key == on
            NS.Skin.SetTabSelection(tab, tab.on)
        end
    end
    local pane, spec = host.panes[on], specs[on]
    if not pane then return end
    place(host, pane, compact)
    if not pane.built then
        pane.built = true
        spec.build(pane)
    end
    pane:Show()
    spec.paint(pane)
    Tabs.PaintFooter()
    if spec.every and not timer then timer = NS.addon:ScheduleTimer(onTimer, spec.every) end
end

--- Open a tab. In the small window it shows once the window is full size again.
function Tabs.Select(key)
    if not specs[key] or active == key then return end
    active = key
    NS.CloseMenu()
    NS.Debug("UI", "tab %s", key)
    NS.Window.Render()
end

--- Bring a tab on the screen from anywhere: the window opened and unfolded, and full size for any tab but the board.
function Tabs.Open(key)
    if key ~= HOME and NS.Window.Layout() ~= "full" then NS.Window.SetLayout("full") end
    NS.Window.Show()
    if NS.Window.IsFolded() then NS.Window.ToggleFold() end
    Tabs.Select(key)
end

NS.STAND_DOWN[#NS.STAND_DOWN + 1] = function()
    if timer then NS.addon:CancelTimer(timer) end
    timer = nil
end
