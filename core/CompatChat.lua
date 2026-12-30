local _, NS = ...
-- core/CompatChat.lua — the compat family's chat half (compat): the client's slash command tables. Publishes
-- into NS.Compat, which core/Compat.lua creates.
--
-- LOAD-BEARING POSITION: straight after core/Compat.lua and before core/SimSetup.lua, which wraps every
-- NS.Compat member once.
local Compat = NS.Compat

--- Have the client file every slash command that still waits in SlashCmdList now, as it does itself before
--- it runs a typed one (Blizzard_ChatFrameBase's ChatFrameUtil.ImportAllListsToHash, the same on both
--- clients). A command filed later takes the place of one filed before it, so what is registered after this
--- call holds its command. Answers whether the client has the call.
--- @return boolean
function Compat.ImportSlashCommands()
    local util = ChatFrameUtil
    if type(util) ~= "table" or type(util.ImportAllListsToHash) ~= "function" then return false end
    util.ImportAllListsToHash()
    return true
end
