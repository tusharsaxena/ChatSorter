-- tests/wow_mock.lua — Ka0s Chat Sorter's WoW-API mock: the kit's shared base
-- (tests/_kit/mock_base.lua) plus the handful of APIs that are this addon's own.
--
-- Returns a builder, so each run gets a fresh, isolated environment.

local base = dofile("tests/_kit/mock_base.lua")
local installBindings = dofile("tests/_kit/mock_bindings.lua")
local installLayers = dofile("tests/_kit/mock_layers.lua")
local installPaint  = dofile("tests/_kit/mock_paint.lua")

return function()
    local M = base()
    M.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
    M.UISpecialFrames = {}
    M.YES, M.NO = "Yes", "No"
    M.StaticPopupDialogs = {}
    M.__popups = {}
    M.StaticPopup_Show = function(name) M.__popups[#M.__popups + 1] = name end
    -- The TOC fields the addon reads through NS.Meta.
    M.__metadata = {
        Version = "0.1.0",
        Notes   = "Moves the spam out of your chat and into a window of its own, sorted by what it is.",
    }
    M.C_AddOns = M.C_AddOns or {}
    M.C_AddOns.GetAddOnMetadata = function(_, field) return M.__metadata[field] end
    -- The launcher's two libraries, as fakes that record what the addon hands them.
    M.__ldbObjects = {}
    M.__libs["LibDataBroker-1.1"] = {
        NewDataObject = function(_, name, tbl)
            if M.__ldbObjects[name] then return nil end
            M.__ldbObjects[name] = tbl
            return tbl
        end,
        GetDataObjectByName = function(_, name) return M.__ldbObjects[name] end,
    }
    M.__minimapButtons = {}
    -- The button is a frame on the minimap, as LibDBIcon's is, so what the addon hangs on it can be looked at.
    M.__libs["LibDBIcon-1.0"] = {
        Register = function(_, name, object, db)
            M.Minimap = M.Minimap or M.CreateFrame("Frame")
            local b = M.CreateFrame("Button", "LibDBIcon10_" .. name, M.Minimap)
            rawset(b, "GetWidth", function() return 31 end)
            b:SetFrameLevel(8)
            b.object, b.db = object, db
            b:SetShown(not (db and db.hide))
            M.__minimapButtons[name] = b
        end,
        IsRegistered = function(_, name) return M.__minimapButtons[name] ~= nil end,
        Show = function(_, name) local b = M.__minimapButtons[name] if b then b:Show() end end,
        Hide = function(_, name) local b = M.__minimapButtons[name] if b then b:Hide() end end,
        GetMinimapButton = function(_, name) return M.__minimapButtons[name] end,
    }
    -- AceDB's `factionrealm` part and its `keys`, which the kit's fake does not have: made on the saved table under
    -- "Faction - Realm" and filled with the defaults, as AceDB-3.0's initSection does. `M.__faction` picks the side.
    local aceDB = M.__libs["AceDB-3.0"]
    local newDB = aceDB.New
    local function fill(dest, src)
        for k, v in pairs(src or {}) do
            if type(v) == "table" then
                if type(dest[k]) ~= "table" then dest[k] = {} end
                fill(dest[k], v)
            elseif dest[k] == nil then
                dest[k] = v
            end
        end
    end
    function aceDB.New(self, sv, defaults, ...)
        local db = newDB(self, sv, defaults, ...)
        local realm = M.GetRealmName()
        db.keys = { char = os.getenv("KA0S_KIT_CLIENT") == "forever" and "Mockself Sampler" or "Mockself - " .. realm, realm = realm, factionrealm = (M.__faction or "Alliance") .. " - " .. realm }
        local all = db.sv.factionrealm or {}
        db.sv.factionrealm = all
        all[db.keys.factionrealm] = all[db.keys.factionrealm] or {}
        db.factionrealm = all[db.keys.factionrealm]
        fill(db.factionrealm, defaults and defaults.factionrealm)
        return db
    end
    installBindings(M)
    -- Real parents and levels, so a suite can tell a top-level frame from a child.
    installLayers(M)
    -- Distinct, recording regions: the console's title is read back.
    installPaint(M)
    -- A texture's animation group, which the kit does not model: `M.__onWave()` hears each one that is played.
    local create = M.CreateFrame
    local ANIMATION = setmetatable({}, { __index = function() return function() end end })
    M.CreateFrame = function(...)
        local f = create(...)
        local texture = f.CreateTexture
        rawset(f, "CreateTexture", function(...)
            local t = texture(...)
            if type(t) == "table" then
                rawset(t, "CreateAnimationGroup", function()
                    return { CreateAnimation = function() return ANIMATION end, Stop = function() end,
                             Play = function() if M.__onWave then M.__onWave() end end }
                end)
            end
            return t
        end)
        return f
    end
    return M
end
