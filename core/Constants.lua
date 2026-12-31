local addonName, NS = ...
-- core/Constants.lua — the brand, the logo paths, the monospace face, the one layers table and the
-- window's metrics.
NS.Constants = NS.Constants or {}
local C = NS.Constants

-- The brand in plain text (launcher-§1): the LDB label, the skin picker's owner label, the Options
-- parent title and the diagnostics markers, the surfaces that list this addon among others. Never the
-- TOC ## Title, never the folder name.
C.BRAND = "Ka0s Chat Sorter"
-- The bare addon name, the brand inside this addon's own windows (standalone-windows, *Title text*):
-- the Chat Sorter window's title, the debug console's, the perf window's and the sim panel's.
C.BRAND_SHORT = "Chat Sorter"

-- A real client font as the last rung, never nil (debug-logging-§2).
C.FALLBACK_FONT = "Fonts\\FRIZQT__.TTF"
C.FONT_MONO_NAME = "JetBrains Mono"
C.FONT_MONO = NS.MediaFont and NS.MediaFont(C.FONT_MONO_NAME) or C.FALLBACK_FONT

-- The landing page's logo (300x300) and the icon-sized one (128x128, uncompressed 32-bit) that is
-- also the TOC's ## IconTexture, the minimap button and the broker icon (layout-§4, launcher-§4).
C.LOGO_PATH = ("Interface\\AddOns\\%s\\media\\logos\\%s.logo.tga"):format(addonName, addonName:lower())
C.LOGO_ICON_PATH = ("Interface\\AddOns\\%s\\media\\logos\\%s.logo.128.tga")
    :format(addonName, addonName:lower())

-- The minimap button's visibility as the CLI path reads it (launcher-§3). The stored key stays
-- LibDBIcon's own `global.minimap.hide`; the row's get/set invert onto it.
C.MINIMAP_PATH = "global.minimap.shown"

-- The script a game client is itself in, by its locale: a key of NS.Script.KEYS (modules/Script.lua). The language filter
-- starts with that one off (defaults/Profile.lua).
C.OWN_SCRIPT = { ruRU = "cyrillic", zhCN = "chinese", zhTW = "chinese", koKR = "korean" }

-- The layers table (frame-layering-§5). Every SetFrameStrata / SetFrameLevel in this addon reads it.
-- This addon's stack, bottom to top (frame-layering-§1 tiers):
--   T4 window  WINDOW_PERSISTENT, MEDIUM: the Chat Sorter window (modules/Window.lua), toplevel, clamped;
--              its title-bar marks + CHROME and its test and sim strips + OVERLAY over the window's own level
--   T1 HUD     HUD, MEDIUM: the floating ring, ticker and tag stack (modules/Float.lua), clamped, the ring + RING so that the
--              joined ticker starts under it; the numbers and dots on them + OVERLAY over their own level, their test and sim strips the library's five
--   T3 popup   HUD_POPUP, HIGH: the list of new ads on the ring (modules/FreshList.lua), clamped, takes the mouse while it is open
--   T8 popup   POPUP, FULLSCREEN_DIALOG: the notification list (modules/NotifyList.lua), clamped, gone at the next press outside
--   on the minimap button, in its strata, + OVERLAY over its level: the dots (modules/NotifyDots.lua)
-- Library- and Blizzard-owned tiers this addon relies on (frame-layering-§6): the debug console, the perf
-- panel and the sim panel DIALOG, toplevel; the skin picker and menus FULLSCREEN_DIALOG; the Settings
-- panel and the toast HIGH; GameTooltip TOOLTIP.
C.LAYERS = {
    STRATA = { HUD = "MEDIUM", HUD_POPUP = "HIGH", WINDOW_PERSISTENT = "MEDIUM", POPUP = "FULLSCREEN_DIALOG" },
    LEVEL  = { RING = 1, OVERLAY = 4, CHROME = 10 },
}

-- The window's metrics (modules/Window.lua): its global name (the UISpecialFrames entry), what it first opens at and the
-- least it may have (a screen smaller than that wins). The chrome heights (title bar, strips, footer) are the library's
-- (standalone-windows, *Window chrome geometry*), never restated here.
C.WINDOW = {
    NAME = "ChatSorterWindow",
    WIDTH = 1160, HEIGHT = 600, MIN_W = 900, MIN_H = 460,
    INSET = 6,      -- the body's side margin
}

-- WHETHER ANOTHER ADDON'S LINE MAY BE TAKEN OUT OF CHAT (modules/AddonLines.lua). On since `/cs probe` was run on both
-- clients (2026-12-30): the game's own lines were never taken for an addon's, and a line goes without breaking chat. Set
-- to false, such a line is still traced to its addon and filed, and stays in chat (docs/common-tasks.md).
C.HIDE_ADDON_LINES = true
