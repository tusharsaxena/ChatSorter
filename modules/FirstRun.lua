local _, NS = ...
-- modules/FirstRun.lua — NS.FirstRun, the message that says once where the ads went, with a way to keep them in chat.
--
-- ONCE FOR THE ACCOUNT, and until it is answered: by one of its two buttons or by closing it. Taken down by combat, an
-- instance, a stand-down or a logout it has not been answered, and it comes back. It comes after the skin picker.
--
-- THE ONE WRITER of `global.welcomed` (architecture-§5). *Keep ads in chat* is `paused`, through the settings' own way in.
--
-- LOAD ORDER. After modules/NotifyToast.lua, whose event rows and stand-up step come first (it says whether the player is in
-- combat), core/ToastSetup.lua and core/ChatSorter.lua, at FILE SCOPE.
local FirstRun = {}
NS.FirstRun = FirstRun

local L = NS.L

local WIDTH, PAD, ICON, TEXT_X, CLOSE_W = 400, 14, 36, 64, 24
local OPEN_W, KEEP_W, BUTTON_GAP = 110, 150, 6

local quiet = false      -- it is taken down by the addon, which is no answer

local function answered() NS.db.global.welcomed = true end

local function openBoard()
    answered()
    FirstRun.toast:Dismiss()
    NS.Tabs.Open("board")
end

local function keepInChat()
    answered()
    FirstRun.toast:Dismiss()
    NS.SetByPath("paused", true)
    NS.Helpers.RefreshScalars()
    NS.Print(L["Ads and addon messages stay in chat, and go on the board as well. `/cs pause` starts hiding them."])
end

local function build(f)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetTexture(NS.Constants.LOGO_ICON_PATH)
    f.icon:SetSize(ICON, ICON)
    f.icon:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -PAD)
    f.title = NS.UI.Label(f, "heading", { font = "GameFontNormal" })
    f.title:SetPoint("TOPLEFT", f, "TOPLEFT", TEXT_X, -PAD)
    f.title:SetPoint("RIGHT", f, "RIGHT", -PAD - CLOSE_W, 0)
    f.title:SetText(L["Ads now go to the board"])
    f.line = NS.UI.Label(f, "body", { font = "GameFontHighlight", wrap = true })
    f.line:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
    f.line:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
    f.line:SetText(L["Chat Sorter takes ads, spam, messages in a script other than your game's and what your other addons print out of chat and lists them on its board, sorted by what they are. What your friends, your guild and your group say stays in chat."])
    f.open = NS.UI.Button(f, OPEN_W, L["Open board"], openBoard, { primary = true })
    f.open:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", TEXT_X, PAD)
    f.keep = NS.UI.Button(f, KEEP_W, L["Keep ads in chat"], keepInChat)
    f.keep:SetPoint("LEFT", f.open, "RIGHT", BUTTON_GAP, 0)
    -- Hidden with the whole interface it is still shown itself; closed by its mark or a right-click it is not.
    f:HookScript("OnHide", function(self)
        if not quiet and not self:IsShown() then answered() end
    end)
    FirstRun.toast:Attach(f.open)
    FirstRun.toast:Attach(f.keep)
end

local function draw(f)
    if not f.title then build(f) end
    local words = math.ceil(f.title:GetStringHeight() + 4 + f.line:GetStringHeight())
    return WIDTH, PAD + math.max(ICON, words) + 12 + NS.UI.BUTTON_H + PAD
end

-- Clear of the message about an ad, which comes further up.
FirstRun.toast = NS.NewToast({
    name = "ChatSorterFirstRun", build = draw, defaultPosition = { "CENTER", "CENTER", 0, 120 },
    debug = function(tag, fmt, ...) NS.Debug(tag, fmt, ...) end,
})

local function takeDown()
    quiet = true
    FirstRun.toast:Clear()
    quiet = false
end

local function mustWait()
    return NS.IsStoodDown() or NS.NotifyToast.IsHeld() or NS.IsSkinPickerOpen()
end

--- Show it when it is due, or take it down when it must wait.
function FirstRun.Sync()
    if NS.db.global.welcomed then return end
    if mustWait() then return takeDown() end
    if NS.Listen.IsPaused() then return answered() end      -- found by themselves
    if FirstRun.toast:Stats().shown then return end
    if FirstRun.toast:Show({}, { key = "first run", sticky = true }) == false then
        answered()
        NS.Print(L["Ads now go to the board: `/cs show` opens it, and `/cs pause` keeps them in chat."])
    end
end

NS.addon.OnFirstRunPlace = function() FirstRun.Sync() end
for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }) do
    NS.FEATURE_EVENTS[#NS.FEATURE_EVENTS + 1] = { event, "OnFirstRunPlace" }
end
NS.STAND_DOWN[#NS.STAND_DOWN + 1] = takeDown
