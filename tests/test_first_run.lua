-- tests/test_first_run.lua — modules/FirstRun.lua: the message that says once where the ads went.
local T = _G.CS_TEST
local test, assertTrue, assertFalse = T.test, T.assertTrue, T.assertFalse
local Chat = dofile("tests/chat_client.lua")

local function fresh(opts)
    opts = opts or {}
    local w = { combat = false, instance = false }
    local iNS, m = T.newAddon({ mock = function(m)
        Chat.install(m)
        m.InCombatLockdown = function() return w.combat end
        m.IsInInstance = function() return w.instance end
        -- the kit's frames do not tell of their hiding
        local create = m.CreateFrame
        m.CreateFrame = function(...)
            local f = create(...)
            local hide = f.Hide
            rawset(f, "Hide", function(self)
                local was, fn = self:IsShown(), self:GetScript("OnHide")
                hide(self)
                if was and fn then fn(self) end
                return self
            end)
            return f
        end
    end })
    iNS.addon:OnInitialize()
    iNS.db.profile.skin.pickerSeen = opts.picker ~= true
    if opts.before then opts.before(iNS, w) end
    iNS.addon:OnEnable()
    return iNS, w, m
end

local function isUp(iNS) return iNS.FirstRun.toast:Stats().shown end
local function frame(iNS) return iNS.FirstRun.toast:Frame() end
local function press(b) b:GetScript("OnClick")(b, "LeftButton") end

test("first_run_once", function()
    local iNS, _, m = fresh()
    assertTrue(isUp(iNS), "at the first login")
    assertTrue(iNS.FirstRun.toast:Stats().sticky, "until it is answered")
    assertTrue(frame(iNS).line:GetText():find("other addons print", 1, true) ~= nil, "it names all that leaves chat")
    assertTrue(frame(iNS).line:GetText():find("a script other than", 1, true) ~= nil, "plain talk in another script too")
    assertFalse(iNS.db.global.welcomed, "not yet: a player who logs out now has not read it")
    press(frame(iNS).open)
    assertFalse(isUp(iNS))
    assertTrue(iNS.Tabs.OnScreen("board"))
    assertTrue(iNS.db.global.welcomed)
    assertFalse(iNS.Listen.IsPaused(), "ads go on being hidden")
    m.__fire("PLAYER_ENTERING_WORLD")
    assertFalse(isUp(iNS))
    iNS.db:SetProfile("Bank")
    m.__fire("PLAYER_ENTERING_WORLD")
    assertFalse(isUp(iNS), "nor for another profile")
end)

test("first_run_keep_in_chat", function()
    local iNS, _, m = fresh()
    m.__resetPrinted()
    press(frame(iNS).keep)
    assertFalse(isUp(iNS))
    assertTrue(iNS.db.global.welcomed)
    assertTrue(iNS.GetSetting("paused"), "the same switch as Pause hiding and /cs pause")
    assertFalse(iNS.Window.IsShown())
    local said = table.concat(m.__printed(), "\n")
    assertTrue(said:find("/cs pause", 1, true) ~= nil, "it says how to change it")
    assertTrue(said:find("addon messages", 1, true) ~= nil, "and that addon messages stay as well")
end)

test("first_run: closing it is an answer too", function()
    local iNS = fresh()
    iNS.FirstRun.toast:Dismiss()
    assertTrue(iNS.db.global.welcomed)
    assertFalse(iNS.Listen.IsPaused())
end)

test("first_run: hidden with the whole interface it has not been answered", function()
    local iNS = fresh()
    local f = frame(iNS)
    f:GetScript("OnHide")(f)       -- its parent went, and it is still shown itself
    assertFalse(iNS.db.global.welcomed)
end)

test("first_run: it waits for the skin picker", function()
    local iNS = fresh({ picker = true })
    assertFalse(isUp(iNS), "one thing at a time")
    iNS.SkinPickerSpec().onClose()
    assertTrue(isUp(iNS))
end)

test("first_run: combat and an instance take it down, and it comes back", function()
    local iNS, w, m = fresh({ before = function(_, w) w.instance = true end })
    assertFalse(isUp(iNS))
    w.instance = false
    m.__fire("PLAYER_ENTERING_WORLD")
    assertTrue(isUp(iNS))
    m.__fire("PLAYER_REGEN_DISABLED")
    assertFalse(isUp(iNS))
    assertFalse(iNS.db.global.welcomed, "nobody answered it")
    m.__fire("PLAYER_REGEN_ENABLED")
    assertTrue(isUp(iNS))
end)

test("first_run: turning the addon off takes it down, and on again brings it back", function()
    local iNS = fresh()
    iNS.SetByPath("enabled", false)
    assertFalse(isUp(iNS))
    assertFalse(iNS.db.global.welcomed)
    iNS.SetByPath("enabled", true)
    assertTrue(isUp(iNS))
end)

test("first_run: a player who paused hiding before knows already", function()
    local iNS = fresh({ before = function(iNS) iNS.db.profile.paused = true end })
    assertFalse(isUp(iNS))
    assertTrue(iNS.db.global.welcomed)
end)

test("first_run: without the library it is a line in chat, once", function()
    local iNS, m = dofile("tests/degraded_env.lua")()
    iNS.addon:OnInitialize()
    iNS.addon:OnEnable()
    assertTrue(iNS.db.global.welcomed)
    assertTrue(table.concat(m.__quiet, "\n"):find("/cs pause", 1, true) ~= nil)
end)
