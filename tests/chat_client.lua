-- tests/chat_client.lua — a model of the client's chat for the suites that need one: a chat window with the
-- line buffer Blizzard_SharedXML's ScrollingMessageFrame and CircularBuffer keep (oldest line first,
-- RemoveMessagesByPredicate walking it in that order), hooksecurefunc that calls through, print onto the main
-- window, the chat filters and the frame list. Every line and name in it is made up.
--
-- It returns install(mock). The mock gets __stack, what debugstack answers for the next lines.
local STACK = "[Interface/AddOns/ChatSorter/modules/Probe.lua]:300: in function <Probe>\n[C]: ?"

local Chat = { STACK = STACK }

--- A chat window over the kit's frame stub. `store` is its buffer: { text, r, g, b, extra... }.
function Chat.window(m, name)
    local f = m.__stubFrame()
    f.store = {}
    f.GetName = function() return name end
    f.IsForbidden = function() return false end
    f.AddMessage = function(self, ...) self.store[#self.store + 1] = { ... } end
    f.GetNumMessages = function(self) return #self.store end
    f.GetMessageInfo = function(self, i) return unpack(self.store[i], 1, 10) end
    f.RemoveMessagesByPredicate = function(self, predicate)
        self.passes = (self.passes or 0) + 1
        local kept = {}
        for _, line in ipairs(self.store) do
            if not predicate(unpack(line, 1, 10)) then kept[#kept + 1] = line end
        end
        self.store = kept
    end
    return f
end

function Chat.install(m)
    m.__stack = STACK
    m.debugstack = function() return m.__stack end
    m.hooksecurefunc = function(target, key, fn)
        if type(target) == "string" then target, key, fn = m, target, key end      -- a global's name
        local real = target[key]
        target[key] = function(...)
            real(...)
            fn(...)
        end
    end
    local main, second, log = Chat.window(m, "ChatFrame1"), Chat.window(m, "ChatFrame3"), Chat.window(m, "ChatFrame2")
    local closed, whispers = Chat.window(m, "ChatFrame4"), Chat.window(m, "ChatFrame5")
    whispers.isTemporary = true
    local add = main.AddMessage
    main.AddMessage = function(self, text, ...)
        m.__recordPrint(text)
        add(self, text, ...)
    end
    m.DEFAULT_CHAT_FRAME, m.COMBATLOG = main, log
    m.CHAT_FRAMES = { "ChatFrame1", "ChatFrame2", "ChatFrame3", "ChatFrame4", "ChatFrame5" }
    -- the windows that are open, and the client's ways to open and close one (Blizzard_ChatFrameBase's FloatingChatFrame.lua)
    m.__open = { true, true, true, false, true }
    m.FCF_IsChatWindowIndexActive = function(i) return m.__open[i] == true end
    m.FCF_DockFrame = function(frame) if not frame.isTemporary then m.__open[tonumber(frame:GetName():match("%d+"))] = true end end
    m.FCF_Close = function(frame) m.__open[tonumber(frame:GetName():match("%d+"))] = false end
    m.FCF_OpenNewWindow = function()
        local i = 1
        while m.__open[i] do i = i + 1 end
        local frame = m._G["ChatFrame" .. i]
        frame.store = {}
        m.FCF_DockFrame(frame)
        return frame, i
    end
    -- a conversation popped out: a window of its own, numbered past the ten the player can open
    m.FCF_OpenTemporaryWindow = function()
        local frame = Chat.window(m, "ChatFrame11")
        frame.isTemporary = true
        rawset(m._G, "ChatFrame11", frame)
        m.CHAT_FRAMES[#m.CHAT_FRAMES + 1] = "ChatFrame11"
        m.FCF_DockFrame(frame)
        return frame
    end
    m.print = function(...) m.DEFAULT_CHAT_FRAME:AddMessage(table.concat({ ... }, " ")) end
    -- what another chat addon draws: a window of its own, fed by its own hook on the game's
    m.__copy = Chat.window(m, nil)
    m.__frames = { main, second, m.__copy, m.__stubFrame() }
    m.EnumerateFrames = function(after)
        if after == nil then return m.__frames[1] end
        for i, f in ipairs(m.__frames) do if f == after then return m.__frames[i + 1] end end
    end
    m.__filters = {}
    m.ChatFrameUtil = m.ChatFrameUtil or {}
    m.ChatFrameUtil.AddMessageEventFilter = function(event, fn) m.__filters[event] = fn end
    m.ChatFrameUtil.RemoveMessageEventFilter = function(event, fn)
        if m.__filters[event] == fn then m.__filters[event] = nil end
    end
    -- the addon reads some globals by name through _G, which the loader hands it as the real one
    m._G = setmetatable({ ChatFrame1 = main, ChatFrame2 = log, ChatFrame3 = second, ChatFrame4 = closed,
                          ChatFrame5 = whispers }, {
        __index = function(_, k)
            local v = rawget(m, k)
            if v ~= nil then return v end
            return _G[k]
        end,
        __newindex = function(_, k, v) _G[k] = v end,
    })
    return main
end

return Chat
