local _, NS = ...
-- defaults/Profile.lua — the AceDB defaults tree, the only place a default is written
-- (savedvariables-§2). Every schema row's `default` reads it.

NS.defaults = {
    profile = {
        enabled = true,     -- the Enable Ka0s Chat Sorter row (slash `enable` / `disable`)
        scale   = 1,        -- the Chat Sorter window's scale (0.5 .. 2)
        alpha   = 1,        -- the Chat Sorter window's opacity (0 .. 1)
        locked  = false,    -- the Chat Sorter window cannot be dragged or resized while true
        -- The window (modules/Window.lua). `point` and `size` are drag- and resize-only state no control sets,
        -- written by modules/Window.lua alone (architecture-§5's named-owner rule), with no default: it opens
        -- centered at C.WINDOW's size. `minimized` is the window folded to its title bar (the minimize mark's
        -- state, written there too).
        window = { minimized = false },
        -- The General > Window tab (options-ui-§24): windows fade in on show and out on hide, the
        -- durations in seconds (0 = no fade). LibKa0s-Widgets-1.0's fader reads this table at every
        -- show and hide (W.RegisterFade, core/WidgetsSetup.lua); the library's own windows follow it.
        -- `toolScale` (LibKa0s#167) is the size of those library windows, read from the same table.
        general = { fade = true, fadeIn = 0.2, fadeOut = 0.2, toolScale = 1 },
        -- The skin (core/SkinSetup.lua). `pickerSeen` marks the first-run picker closed on this profile.
        skin = {
            source = "ka0s", skin = NS.DEFAULT_SKIN, ignorePanel = true, ignoreFonts = false,
            font = "", texture = "", outline = "hud", pickerSeen = false,
        },
    },
    global = {
        schemaVersion = 0,             -- raised by the migration runner (core/Database.lua)
        minimap = { hide = false },    -- LibDBIcon's own table (launcher-§3)
        -- What the player changed in the shipped rules, tags and lists, and their own (modules/Rules.lua, the one
        -- writer). `lastId` numbers the player's own rules and tags.
        content = { rules = {}, tags = {}, lists = {}, lastId = 0 },
    },
}
