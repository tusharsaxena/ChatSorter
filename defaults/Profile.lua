local _, NS = ...
-- defaults/Profile.lua — the AceDB defaults tree, the only place a default is written
-- (savedvariables-§2). Every schema row's `default` reads it.

local own = NS.Constants.OWN_SCRIPT[NS.Compat.Locale() or ""]      -- the script of the client's own language

NS.defaults = {
    profile = {
        enabled = true,     -- the Enable Ka0s Chat Sorter row (slash `enable` / `disable`)
        scale   = 1,        -- the Chat Sorter window's scale (0.5 .. 2)
        alpha   = 1,        -- the Chat Sorter window's opacity (0 .. 1)
        locked  = false,    -- the Chat Sorter window cannot be dragged or resized while true
        -- The window (modules/Window.lua). `point` and `size` are drag- and resize-only state no control sets,
        -- written by modules/Window.lua alone (architecture-§5's named-owner rule), with no default: it opens
        -- centered at C.WINDOW's size. `minimized` is the window folded to its title bar (the minimize mark's state),
        -- written there too.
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
        -- Each tag's chat setting where it differs from the tag's own start: id -> { chat = "show" | "once" | "hide" |
        -- "block", alert = true for one the player wants to be told about } (modules/Judge.lua, the one writer).
        tags = {},
        -- The rules the player wants to be told about: id -> { alert = true } (modules/Judge.lua, the one writer).
        rules = {},
        -- The notifications (modules/Notify.lua): which kinds there are, each kind's color, and whether an ad the player
        -- wants also shows a message on the screen and plays a sound.
        notify = {
            warning = true, wanted = true, addon = true, suggestion = true,
            warningColor = { 0.90, 0.28, 0.23, 1 }, wantedColor = { 0.94, 0.71, 0.16, 1 },
            addonColor = { 0.25, 0.56, 0.88, 1 }, suggestionColor = { 0.25, 0.62, 0.28, 1 },
            toast = true, sound = false,
        },
        -- The floating ring, ticker and tag stack (modules/Float.lua). `dots`: the notifications' dots on them. `skip`: the
        -- tags that do not count, id -> true. For each: on or off, its scale and opacity, whether it can be moved,
        -- when it fades or hides, and what it alone has. `hold` is how long the ticker keeps an ad, in seconds; 0 is until
        -- the next one. Where it stands, `point`, has no default: drag-only state, modules/Float.lua the one writer.
        float = {
            dots = true, join = true, side = "right", skip = {},
            ring = { on = true, scale = 1, opacity = 1, lock = false, fade = true, hideCombat = false, hideInstance = true,
                     number = true, anim = "wave", animTime = 0.9, animCount = 1, animStrength = 0.6, peek = 10 },
            ticker = { on = true, scale = 1, opacity = 1, lock = false, fade = true, hideCombat = false, hideInstance = true,
                       width = 300, name = true, hold = 0, anim = "flash", animTime = 0.9, animCount = 1, animStrength = 0.6 },
            stack = { on = false, scale = 1, opacity = 1, lock = false, fade = true, hideCombat = false, hideInstance = true,
                      rows = 6, order = "busy", grow = "down", anim = "flash", animTime = 0.9, animCount = 1, animStrength = 0.6 },
        },
        -- The broker (modules/Broker.lua): what its title says, `count`, `latest` or `tags`, how many letters of the latest ad and
        -- whether its player's name is there, how many tags, and which kinds of alerts follow (NS.Notify.KINDS); what its list shows,
        -- `both`, `tags` or `ads`, how many ads and how wide it is; and the order of the tags in both, `busy`, `newest` or `tags`.
        broker = { view = "count", letters = 40, name = true, tags = 3, list = "both", ads = 10, width = 380, order = "busy",
                   alerts = { warning = true, wanted = true, addon = true, suggestion = true } },
        -- What chat does with each addon's own lines where the player chose: name -> "show"; hidden is the start and is
        -- not saved (modules/AddonLines.lua, the one writer).
        addons = {},
        -- Which chat is read (modules/Listen.lua). `custom` is every channel a player made; one of them can be set on
        -- its own as ["#name"], the name in lower case. Whispers are not here because they are never read.
        watch = {
            trade = true, services = true, lfg = true, general = true, custom = true, say = true, yell = true,
            guild = false, party = false, raid = false, system = false,
        },
        -- The language filter (modules/Script.lua): which scripts it looks for, and the share of a message's letters that
        -- have to be in them. The one of the client's own language starts off.
        languages = {
            cyrillic = own ~= "cyrillic", chinese = own ~= "chinese", korean = own ~= "korean", japanese = own ~= "japanese",
            share = 0.5,
        },
        -- Whose ads are never hidden (modules/Listen.lua). The player's own messages never are, and that is no setting.
        neverHide = { friend = true, guild = true, group = true },
        chatMenu = true,    -- Filter and Mute in the menu of a player's name in chat (modules/ChatMenu.lua)
        paused = false,     -- hiding is paused: ads are still filed, and chat shows them (modules/Listen.lua, the one writer)
    },
    -- The board of one realm and faction, the people this character can reach (modules/Store.lua, the one writer).
    -- `lastRow` is the newest row's id; no id is used twice.
    factionrealm = { rows = {}, lastRow = 0 },
    global = {
        schemaVersion = 0,             -- raised by the migration runner (core/Database.lua)
        minimap = { hide = false },    -- LibDBIcon's own table (launcher-§3)
        -- What the player changed in the shipped rules, tags and lists, and their own (modules/Rules.lua, the one
        -- writer). `lastId` numbers the player's own rules and tags.
        content = { rules = {}, tags = {}, lists = {}, lastId = 0 },
        keep = 3600,                   -- how long an ad stays after it was last seen, in seconds; 0 = this session only
        welcomed = false,              -- the first-run message was answered (modules/FirstRun.lua, the one writer)
        -- Learning mode (modules/Learn.lua): the switch and its limits, times in seconds. What each may be is
        -- Learn.LIMITS.
        learn = { on = true, adRepeats = 4, adWithin = 3600, phraseMessages = 5, phrasePlayers = 3, phraseWithin = 86400 },
        -- What it holds between sessions (modules/Learn.lua, the one writer): when each phrase was said, the open
        -- suggestions, and those answered with "not now" and "never". `lastId` numbers them.
        learned = { phrases = {}, open = {}, later = {}, never = {}, lastId = 0 },
        mutes = {},                    -- players muted for good (modules/Store.lua, the one writer)
    },
}
