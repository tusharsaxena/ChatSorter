local _, NS = ...
-- modules/NotifyToast.lua — NS.NotifyToast, the message on the screen when an ad comes in that the player asked for, and its
-- sound. In combat and in an instance it waits until the player is out; the library keeps the latest five.
--
-- LOAD ORDER. After core/ToastSetup.lua (NS.NewToast) and core/ChatSorter.lua (its events and steps), at FILE SCOPE.
local Toast = {}
NS.NotifyToast = Toast

local L = NS.L

local WIDTH, PAD, ICON, TEXT_X = 340, 12, 36, 60
local CLOSE_W = 24      -- kept free for the library's close mark
local BUTTON_W, BUTTON_GAP = 100, 6

local combat = false    -- kept from the events: at PLAYER_REGEN_DISABLED the client's own answer is still no

local function build(f)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetTexture(NS.Constants.LOGO_ICON_PATH)
    f.icon:SetSize(ICON, ICON)
    f.icon:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -PAD)
    f.title = NS.UI.Label(f, "heading", { font = "GameFontNormal" })
    f.title:SetPoint("TOPLEFT", f, "TOPLEFT", TEXT_X, -PAD)
    f.title:SetPoint("RIGHT", f, "RIGHT", -PAD - CLOSE_W, 0)
    f.line = NS.UI.Label(f, "body", { font = "GameFontHighlight", wrap = true })
    f.line:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
    f.line:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
    f.line:SetMaxLines(2)
    f.whisper = NS.UI.Button(f, BUTTON_W, L["Whisper"], function()
        local row = NS.Store.Get(f.row)
        Toast.instance:Dismiss()
        if row then NS.Board.Whisper(row) end
    end, { primary = true })
    f.whisper:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", TEXT_X, PAD)
    f.open = NS.UI.Button(f, BUTTON_W, L["Open board"], function()
        local id = f.row
        Toast.instance:Dismiss()
        NS.Notify.Open({ row = id })
    end)
    f.open:SetPoint("LEFT", f.whisper, "RIGHT", BUTTON_GAP, 0)
    Toast.instance:Attach(f.whisper)
    Toast.instance:Attach(f.open)
end

-- The name of what the player asked for.
local function titleOf(entry)
    local item = entry.rule and NS.Rules.Get("rules", entry.rule) or entry.tag and NS.Rules.Get("tags", entry.tag)
    return item and item.name or NS.Notify.NAMES.wanted
end

-- One toast. False when its ad is gone or its player was muted while it waited, so that the next one comes.
local function draw(f, entry)
    local row = entry.row and NS.Store.Get(entry.row)
    if not row or NS.Store.IsMuted(row.sender) then return false end
    if not f.title then build(f) end
    f.row = row.id
    f.title:SetText(titleOf(entry))
    f.title:SetTextColor(NS.Notify.ColorOf(entry))
    f.line:SetText(NS.Notify.Words(entry))
    local words = math.ceil(f.title:GetStringHeight() + 4 + f.line:GetStringHeight())
    return WIDTH, PAD + math.max(ICON, words) + 8 + NS.UI.BUTTON_H + PAD
end

local function soundKit() return SOUNDKIT and SOUNDKIT.TELL_MESSAGE end

Toast.instance = NS.NewToast({
    name = "ChatSorterToast", build = draw, soundKit = soundKit,
    sound = function() return NS.db.profile.notify.sound == true end,
    debug = function(tag, fmt, ...) NS.Debug(tag, fmt, ...) end,
})

--- Whether toasts wait: in combat, and in an instance.
function Toast.IsHeld() return combat or NS.Compat.IsInInstance() end

--- Hold the toasts back or let them come, as the player is now, and drop them when they are switched off.
function Toast.Sync()
    if not (NS.Notify.IsOn("wanted") and NS.db.profile.notify.toast) then Toast.instance:Clear() end
    if Toast.IsHeld() then Toast.instance:Hold() else Toast.instance:Release() end
end

--- A new ad the player asked for: its toast, or with toasts off its sound alone, which does not wait.
function Toast.Offer(entry)
    local notify = NS.db.profile.notify
    if notify.toast then
        Toast.Sync()
        Toast.instance:Show(entry, { key = entry.key })
    elseif notify.sound and not Toast.IsHeld() and PlaySound and soundKit() then
        PlaySound(soundKit(), "Master")
    end
end

NS.addon.OnNotifyPlace = function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then combat = true
    elseif event == "PLAYER_REGEN_ENABLED" then combat = false end
    Toast.Sync()
end

for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }) do
    NS.FEATURE_EVENTS[#NS.FEATURE_EVENTS + 1] = { event, "OnNotifyPlace" }
end

NS.STAND_UP[#NS.STAND_UP + 1] = function()
    combat = NS.Compat.InCombatLockdown()
    Toast.Sync()
end
NS.STAND_DOWN[#NS.STAND_DOWN + 1] = function() Toast.instance:Clear() end
