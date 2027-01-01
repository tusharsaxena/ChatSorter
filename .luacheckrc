std = "lua51"
max_line_length = false
codes = true

-- Only vendored and frozen trees are out of scope; the test tree is linted (lint).
exclude_files = { "libs/", "docs/audits/", "docs/reviews/", "docs/revendor/", "_dev/", "tests/_kit/" }

globals = {
  "ChatSorterDB",              -- the SavedVariables write target
  "ChatSorterPerfDB",          -- the perf capture ring (core/PerfSetup.lua, performance-§5)
  "BINDING_HEADER_CHATSORTER",   -- the key binding's section title (modules/Window.lua, launcher-§6)
  "StaticPopupDialogs",          -- the reset confirmation (settings/General.lua)
}

read_globals = {
  "_G", "LibStub",
  "InCombatLockdown", "IsInInstance", "IsInGroup", "IsShiftKeyDown", "C_AddOns", "issecretvalue", "GetLocale",
  "CreateFrame", "UIParent", "UISpecialFrames", "tinsert", "GameTooltip",
  -- core/CompatChat.lua: the slash import, the chat windows, their lines and the channels
  "ChatFrameUtil", "DEFAULT_CHAT_FRAME", "CHAT_FRAMES", "COMBATLOG", "FCF_IsChatWindowIndexActive", "FCF_DockFrame", "hooksecurefunc",
  "debugstack", "EnumerateFrames", "GetChannelList", "C_ChatInfo", "EventRegistry",
  "GetTime",                    -- modules/Probe.lua, modules/Listen.lua, modules/AddonLines.lua
  -- core/CompatChat.lua: who said a line, the time, the client's error display
  "C_FriendList", "C_BattleNet", "UnitGUID", "GetPlayerInfoByGUID", "RAID_CLASS_COLORS", "IsGuildMember", "IsGUIDInGroup", "GetServerTime", "time", "geterrorhandler",
  -- core/CompatChat.lua: what a click on the board reaches
  "ChatFrame_SendTell", "C_PartyInfo", "InviteUnit", "BetterWho", "SetItemRef", "Menu", "RegionalUniqueNamesEnabled",
  "ColorPickerFrame",           -- core/CompatChat.lua: a tag's color
  "debugprofilestop",           -- the perf brackets (performance-§2), modules/Learn.lua's steps
  "PlaySound", "SOUNDKIT",      -- modules/NotifyToast.lua
  "Settings", "StaticPopup_Hide", "StaticPopup_Show", "YES", "NO", "ACCEPT", "CANCEL",
  -- the client questions' library-absent stubs (core/Compat.lua, clients-§3)
  "WOW_PROJECT_ID", "WOW_PROJECT_MAINLINE", "WOW_PROJECT_CAMELOT",
}

-- The harness global is declared here, not in read_globals, so addon source cannot reach it (lint).
files["tests/"] = {
  globals = { "_G.CS_TEST", "_G.ChatSorterDB", "_G.ChatSorterPerfDB" },
}

-- Receivers a calling convention forces, ignored per file and never at the top level (lint):
-- NS:InitDB and NS:RunMigrations are colon methods with self unused, and the AceAddon callbacks
-- (addon:OnInitialize, addon:OnEnable) and the combat event method (addon:OnEnterCombat) are
-- called with self by AceAddon and AceEvent.
files["core/Database.lua"] = { ignore = { "212/self" } }
files["core/ChatSorter.lua"] = { ignore = { "212/self" } }
files["modules/Probe.lua"] = { ignore = { "212/self" } }      -- its AceEvent method
