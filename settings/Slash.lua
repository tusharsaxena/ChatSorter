local _, NS = ...
-- settings/Slash.lua — the ordered NS.COMMANDS table and the LibKa0s-Slash-1.0 dispatcher
-- (slash-commands-§1). NS.Slash IS the dispatcher instance.
local L = NS.L

local SlashLib = LibStub and LibStub("LibKa0s-Slash-1.0", true)
local cli   -- built below, once NS.COMMANDS exists; the handlers reach it at CALL time

local function echo(path) cli:CliGet(path) end

local function setAndEcho(path, value)
    local ok, err = NS.SetByPath(path, value)
    if ok == false then NS.Print(tostring(err)) return end
    echo(path)
end

local ON = { on = true, off = false }

-- A verb that switches something on or off, or, without a word, over.
local function switch(path, rest)
    local on = ON[(rest or ""):lower():match("^%s*(%S*)")]
    if on == nil then on = not NS.GetSetting(path) end
    NS.SetByPath(path, on)
    NS.Helpers.RefreshScalars()
    return on
end

local function runPause(rest)
    NS.Print(switch("paused", rest)
        and L["Hiding is paused: ads and addon messages stay in chat, and still go on the board. `/cs pause` hides them again."]
        or L["Ads are hidden again."])
end

local function runLearn(rest)
    NS.Print(switch("global.learn.on", rest)
        and L["Learning is on: Chat Sorter looks for ads your rules miss and suggests rules for them."]
        or L["Learning is off, and what it had gathered is gone."])
end

local function runFloat(rest)
    local word, state = (rest or ""):lower():match("^%s*(%S*)%s*(%S*)")
    if word == "reset" then
        NS.Float.ResetPosition()
        return NS.Print(L["The floating buttons are back where they started."])
    end
    if NS.Float.NAMES[word] then return NS.Float.Switch(word, ON[state]) end
    local said = {}
    for i, key in ipairs(NS.Float.KEYS) do
        said[i] = ("%s: %s"):format(NS.Float.NAMES[key], NS.Float.Config(key).on and L["on"] or L["off"])
    end
    NS.Print(table.concat(said, ", "))
    NS.Print(L["`/cs float ring`, `ticker` or `stack` turns one on or off, and `/cs float reset` puts them back where they started."])
end

local function runMute(name)
    name = (name or ""):match("^%s*(.-)%s*$")
    if name == "" then
        NS.Print(L["Type a player's name after it: `/cs mute <name>`"])
    elseif NS.MutedTab.Mute(name) then      -- for good, whatever is picked on the tab
        NS.Print((NS.World.Demo() and L["%s is muted until test mode or the simulation ends."] or L["%s is muted."])
            :format((name:gsub("|", " "))))
    else
        NS.Print(L["That is no player's name."])
    end
end

local function runTry(message)
    if not (message or ""):find("%S") then
        NS.Print(L["Type a message after it: `/cs try <message>`"])
        return
    end
    NS.RulesTab.TryMessage(message)
end

local function runPerf(rest)
    for _, line in ipairs(NS.Perf.OnCommand(rest or "")) do NS.Print(line) end
end

local function runResetAll()
    if StaticPopup_Show and StaticPopupDialogs.CHATSORTER_RESET_ALL then
        StaticPopup_Show("CHATSORTER_RESET_ALL")
    else
        NS.Helpers.RestoreAllDefaults()
        NS.Print(L["All settings reset to defaults."])
    end
end

-- Positional triples {name, desc, fn}. `skin` sits directly after `config` (skinning-§3). Every
-- example names /cs, the primary.
NS.COMMANDS = {
    {"help",        L["List available commands"],                 function() cli:PrintHelp() end},
    {"config",      L["Open the settings panel"],                 function() NS.OpenOptionsPanel() end},
    {"skin",        L["Choose a skin: open the skin picker"],     function() NS.RunSkinVerb() end},
    {"show",        L["Show the Chat Sorter window"],             function() NS.Window.Show() end},
    {"hide",        L["Hide the Chat Sorter window"],             function() NS.Window.Hide() end},
    -- The one toggle handler the launcher's Show window entry and the key binding share (launcher-§6).
    {"toggle",      L["Show or hide the Chat Sorter window"],     function() NS.Window.Toggle() end},
    {"alerts",      L["Open the list of notifications"],          function() NS.NotifyList.Show() end},
    {"float",       L["Turn a floating button on or off \226\128\148 `/cs float ring`, `ticker` or `stack`"],
                                                                  function(rest) runFloat(rest) end},
    {"pause",       L["Stop hiding ads, or hide them again; they go on the board either way"],
                                                                  function(rest) runPause(rest) end},
    {"mute",        L["Mute a player for good \226\128\148 `/cs mute <name>`"],
                                                                  function(rest) runMute(rest) end},
    {"try",         L["See which rules match a message \226\128\148 `/cs try <message>`"],
                                                                  function(rest) runTry(rest) end},
    {"learn",       L["Turn learning on or off"],                 function(rest) runLearn(rest) end},
    {"lock",        L["Lock the window in place"],                function() setAndEcho("locked", true) end},
    {"unlock",      L["Unlock the window so it can be dragged"],  function() setAndEcho("locked", false) end},
    {"test",        L["Turn test mode on or off"],                function() NS.ToggleTestMode() end},
    -- The simulator (preview-mode, *The in-game simulator*): the library's verb tree, one handler with the
    -- launcher's Sim mode entry and the Master controls box (core/SimSetup.lua).
    {"sim",         L["Run a simulated session \226\128\148 try `/cs sim` for the scenarios"],
                                                                  function(rest) NS.Sim:RunVerb(rest or "") end},
    {"enable",      L["Turn the addon on"],                       function() setAndEcho("enabled", true) end},
    {"disable",     L["Turn the addon off \226\128\148 `/cs enable` turns it back on"],
                                                                  function() setAndEcho("enabled", false) end},
    {"list",        L["List every setting and its current value"], function() cli:CliList() end},
    {"get",         L["Print a setting's current value \226\128\148 `/cs get <path>`"],
                                                                  function(rest) cli:CliGet(rest) end},
    {"set",         L["Set a setting \226\128\148 `/cs set <path> <value>` (try /cs list)"],
                                                                  function(rest) cli:CliSet(rest) end},
    {"reset",       L["Reset one setting to its default \226\128\148 `/cs reset <path>`"],
                                                                  function(rest) cli:CliReset(rest) end},
    {"resetall",    L["Reset this profile to defaults"],          function() runResetAll() end},
    {"debug",       L["Toggle the debug console \226\128\148 `on`/`off` enable/disable logging"],
        function(rest)
            -- DebugVerb tests `diagnostics` FIRST, then on/off; any other word toggles the window.
            if not NS.DebugLog:DebugVerb(rest) then NS.DebugLog:Toggle() end
        end},
    {"diagnostics", L["Write the diagnostics report to the debug console"],
                                                                  function() NS.DebugLog:RunDiagnostics() end},
    {"perf",        L["Measure performance \226\128\148 try `/cs perf` for the workflow"],
                                                                  function(rest) runPerf(rest) end},
    -- The in-game check of how this client treats chat (modules/Probe.lua, docs/*-probes.md).
    {"probe",       L["Check how this client handles chat \226\128\148 then `/cs probe lines` and `/cs probe watch`"],
                                                                  function(rest) NS.Probe.Verb(rest) end},
    {"version",     L["Print the addon version"],                 function() cli:CliVersion() end},
}

-- The chat commands (slash-commands-§1): /cs, taken from any addon that had it (the owner's ruling, a
-- documented deviation: docs/ARCHITECTURE.md), and /chatsorter, which nothing else has.
local SLASH, SLASH_LONG = "/cs", "/chatsorter"

if not SlashLib then
    -- Degrade, never error: the host's own minimal routing (sanctioned, slash-commands-§1). The
    -- schema CLI verbs NAME the missing library. The one library string carried is
    -- DISABLED_LINE_FORMAT, pinned against the live major by tests/test_slash.lua.
    local DISABLED_LINE_FORMAT = "%s is disabled \226\128\148 enable it with |cFFFFFF00%s|r"
    local function absent(verb)
        return function()
            NS.Print(L["%s is unavailable: the LibKa0s library did not load."]:format(SLASH .. " " .. verb))
        end
    end
    local function rows(indent)
        local out = {}
        for i, e in ipairs(NS.COMMANDS) do out[i] = indent .. SLASH .. " " .. e[1] .. "  " .. e[2] end
        return out
    end
    cli = {
        __disabledLineFormat = DISABLED_LINE_FORMAT,
        OnSlash = function(self, msg)
            local name, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
            name = (name or ""):lower()
            if name == "" then return NS.OpenOptionsPanel() end
            for _, e in ipairs(NS.COMMANDS) do
                if e[1] == name then return e[3](rest or "") end
            end
            NS.Print(L["unknown command '%s'"]:format(name))
            self:PrintHelp()
        end,
        PrintHelp = function()
            NS.Print(L["v%s slash commands"]:format(NS.Version()))
            for _, line in ipairs(rows("  ")) do NS.Print(line) end
        end,
        HelpHeader      = function() return L["v%s slash commands"]:format(NS.Version()) end,
        HelpRows        = function() return rows("  ") end,
        LandingRows     = function() return rows("") end,
        DisabledLine    = function() return DISABLED_LINE_FORMAT:format(NS.Constants.BRAND, SLASH .. " enable") end,
        -- Slash 24 (LibKa0s v1.129.0): the perf-hold refusal line; nothing holds perf without the library.
        PerfHeldLine    = function() return L["Not available during a performance capture."] end,
        CliList         = absent("list"),
        CliGet          = absent("get"),
        CliSet          = absent("set"),
        CliReset        = absent("reset"),
        CliResetAll     = absent("resetall"),
        CliProfile      = absent("profile"),
        ProfileSwitch   = function() absent("profile")() return false end,
        CliVersion      = function() NS.Print("v" .. NS.Version()) end,
        BuildListLines  = function() return {} end,
        SetRowAnnotator = function() end,
        Text            = function(_, key) return key end,
    }
else
    cli = SlashLib:New({
        slash        = SLASH,
        slashAliases = { SLASH_LONG },
        commands     = NS.COMMANDS,                       -- passed IN, never owned by the library
        aliases      = { options = "config" },
        -- The disabled gate (slash-commands-§7): every verb but the live ones refuses on one line.
        isEnabled    = function() return not NS.Lifecycle:IsHeld(NS.HOLD_DISABLED) end,
        -- The perf hold (Slash 24, LIB-ABT-6): under it alone a feature verb answers the capture line
        -- before its handler runs; the disabled line wins when both holds are taken.
        isPerfHeld   = function() return NS.Lifecycle:IsHeld(NS.HOLD_PERF) end,
        brandName    = NS.Constants.BRAND,
        print        = function(line) NS.Print(line) end,
        version      = NS.Version,
        get          = function(path) return NS.GetSetting(path) end,
        set          = function(path, v) return NS.SetByPath(path, v) end,
        findRow      = function(path) return NS.FindSchemaRow(path) end,
        applyDefault = function(row) return NS.ApplyDefault(row) end,
        allRows      = function() return NS.Schema end,
        -- A table is written out; the library would call it <secret>.
        format       = function(row, value)
            return row and row.type == "map" and NS.ShownValue(row, value) or SlashLib.FormatValue(row, value)
        end,
        groupKey     = function(row) return row.page end,
        bulkBegin    = NS.SchemaRuntime.BulkBegin,
        bulkEnd      = NS.SchemaRuntime.BulkEnd,
        -- The dispatcher's own refusals land in the console as [Cmd] lines (debug-logging-§4).
        debug        = function(tag, message) NS.Debug(tag, "%s", message) end,
    })
end

NS.Slash = cli

local function dispatch(msg) cli:OnSlash(msg) end

--- /cs and /chatsorter, both onto one dispatcher. Called from OnInitialize.
function NS.RegisterSlash()
    NS.addon:RegisterChatCommand(SLASH:sub(2), dispatch)
    NS.addon:RegisterChatCommand(SLASH_LONG:sub(2), dispatch)
end

--- Take /cs. Called from OnEnable (PLAYER_LOGIN), once every addon that loads with the game has registered
--- its commands, and whether this addon is on or off, so `/cs enable` always reaches it. When two addons hold
--- one command the client keeps the one it filed last, and it files what waits in SlashCmdList in no fixed
--- order. So everything that waits is filed first, ours included, and then /cs is registered again: it is
--- filed alone, last, at the next command typed. An addon loaded on demand later that registers /cs takes it
--- for the session; /chatsorter still works then.
function NS.ClaimSlash()
    if not NS.Compat.ImportSlashCommands() then return end
    NS.addon:RegisterChatCommand(SLASH:sub(2), dispatch)
end
