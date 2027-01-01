local addonName, NS = ...
-- modules/Diagnostics.lua — this addon's sections of `/cs diagnostics` (debug-logging-§14). The
-- library writes the markers, the identity header, a pcall per section and the cap.
NS.Diagnostics = NS.Diagnostics or {}

local TAG = "Diag"

-- Read state, never act: no hold, no event, no timer. `out:add` formats %s only, so raw values.
local function identity(out)
    local db, LC = NS.db, NS.Lifecycle
    out:add(TAG, "schema stored=%s code=%s", db.global.schemaVersion, NS.SCHEMA_VERSION)
    out:add(TAG, "profile=%s", db:GetCurrentProfile())
    out:add(TAG, "enabled=%s stoodDown=%s", NS.GetSetting("enabled"), NS.IsStoodDown())
    out:joined(TAG, "holds", LC:Holds())
end

local function settings(out)
    -- get(row) is handed the row: read its path.
    out:nonDefaults(NS.Schema, function(row) return NS.GetSetting(row.path) end,
        function(row) return row.default end, nil, { always = { "enabled", "skin.source", "skin.skin" } })
end

local function state(out)
    if NS.IsStoodDown() then out:add(TAG, "stood down: runtime state released") return end
    out:add(TAG, "testMode=%s simMode=%s window=%s folded=%s", NS.IsTestMode(), NS.IsSimMode(), NS.Window.IsShown(),
        NS.Window.IsFolded())
end

local function skin(out)
    local lib = LibStub and LibStub("LibKa0s-Skin-1.0", true)
    out:add(TAG, "skin engine=%s", lib and lib.MINOR or "absent")
    if not lib then return end
    local source, key = NS.SkinChoice()
    local appliedSource, appliedKey = lib:GetChoice(addonName)
    out:add(TAG, "stored=%s:%s applied=%s:%s", source, key, appliedSource, appliedKey)
end

-- Counts and the ids of stopped rules, never a name or a word: the player typed those.
local function rules(out)
    local R, stopped = NS.Rules, {}
    for _, kind in ipairs({ "rules", "tags", "lists" }) do
        local own, changed = 0, 0
        for _, item in ipairs(R.All(kind)) do
            if not item.shipped then own = own + 1 elseif item.changed then changed = changed + 1 end
            if kind == "rules" and R.IsStopped(item.id) then stopped[#stopped + 1] = item.id end
        end
        out:add(TAG, "%s: in use=%s player's own=%s shipped and changed=%s removed=%s", kind, #R.All(kind), own, changed, #R.Removed(kind))
    end
    out:list(TAG, "rules stopped by the step limit", stopped)
    out:add(TAG, "messages with too many patterns to try=%s", R.Crowded())
end

-- Counts, never a player or a line.
local function board(out)
    local brief, always = 0, 0
    for _, mute in ipairs(NS.Store.Mutes()) do
        if mute.session then brief = brief + 1 else always = always + 1 end
    end
    out:add(TAG, "board: rows=%s unfiltered=%s kept for=%ss", NS.Store.Count(), NS.Store.TagCounts()[NS.Store.UNFILTERED] or 0, NS.db.global.keep)
    out:add(TAG, "muted: always=%s this session=%s", always, brief)
end

-- Which chat is read, never what was said.
local function listening(out)
    local s = NS.Listen.Status()
    out:list(TAG, "chat events read", s.events)
    out:add(TAG, "listening: hiding paused=%s chat filters=%s lines left in chat by an error=%s", NS.Listen.IsPaused(), s.filters, s.errors)
end

-- Whether the menu can have our entries, never whose it was.
local function chatMenu(out)
    out:add(TAG, "chat menu: entries on=%s menus taken=%s", NS.GetSetting("chatMenu"), NS.ChatMenu.Status())
end

-- Counts, never an addon's line.
local function addonLines(out)
    local s = NS.AddonLines.Status()
    out:add(TAG, "addon lines: hiding switched on=%s windows heard=%s commands heard=%s", s.hiding, s.windows, s.commands)
    out:add(TAG, "addon lines: filed=%s taken out=%s too many at once=%s left by an error=%s", s.filed, s.taken, s.dropped, s.errors)
end

-- Counts and limits, never a phrase or an example.
local function learning(out)
    local s, l = NS.Learn.Status(), NS.Learn.Limits()
    out:add(TAG, "learning: on=%s messages held=%s phrases=%s suggestions=%s not now=%s never=%s", s.on, s.held, s.phrases, s.open,
        s.later, s.never)
    out:add(TAG, "learning limits: same ad=%s in %ss same phrase=%s by %s in %ss", l.adRepeats, l.adWithin, l.phraseMessages,
        l.phrasePlayers, l.phraseWithin)
end

-- Counts, never what a notification says.
local function notifications(out)
    local N, toast = NS.Notify, NS.NotifyToast.instance:Stats()
    for _, kind in ipairs(N.KINDS) do out:add(TAG, "notifications: %s on=%s new=%s", kind, N.IsOn(kind), N.Count(kind)) end
    out:add(TAG, "notifications: minimap button=%s toasts waiting=%s held=%s", NS.NotifyDots.Button() ~= nil, toast.waiting, toast.held)
end

-- Counts, never what an ad says.
local function floating(out)
    local F, said = NS.Float, {}
    for i, key in ipairs(F.KEYS) do
        said[i] = ("%s on=%s shown=%s moved=%s"):format(key, tostring(F.Config(key).on), tostring(F.IsShown(key)),
            tostring(F.Config(key).point ~= nil))
    end
    out:list(TAG, "floating buttons", said)
    out:add(TAG, "floating buttons: joined=%s new ads=%s latest held=%s", tostring(F.IsJoined()), NS.Fresh.Count(), #NS.Fresh.Latest(NS.Fresh.LATEST))
    local broker = NS.db.profile.broker
    local alerts = {}
    for _, kind in ipairs(NS.Notify.KINDS) do if broker.alerts[kind] then alerts[#alerts + 1] = kind end end
    out:add(TAG, "broker: object=%s title=%s alerts=%s list=%s", tostring(NS.Broker.Object() ~= nil), broker.view, table.concat(alerts, "+"), broker.list)
end

local function rejected(out)
    out:list(TAG, "rejected events", NS.rejectedEvents or {})
end

-- The client and the launcher.
local function integrations(out)
    out:add(TAG, "client=%s", NS.Compat.ClientKey())
    local Lc = NS.Launcher
    out:add(TAG, "launcher: registered=%s shown=%s", Lc:IsRegistered(), Lc:IsShown())
end

-- A section about the player's own rules, board and chat, also while test mode or a simulation shows others.
local function own(fn)
    return function(out) NS.World.Live(fn, out) end
end

--- The sections, in report order (read at RUN time by core/DebugLogSetup.lua's descriptor).
function NS.Diagnostics.Sections()
    return {
        { "identity", identity },
        { "settings", settings },
        { "state", state },
        { "integrations", integrations },
        { "skin", skin },
        { "rules", own(rules) },
        { "board", own(board) },
        { "listening", own(listening) },
        { "chat menu", chatMenu },
        { "addon lines", own(addonLines) },
        { "learning", own(learning) },
        { "notifications", own(notifications) },
        { "floating buttons", own(floating) },
        { "timing", NS.DebugLog.TimingSection },      -- how long the window's opening, a tab and the fold took
        { "rejected", rejected },
    }
end
