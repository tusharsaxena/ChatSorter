local _, NS = ...
-- modules/NotifyDots.lua — NS.NotifyDots, up to four dots with a number on the rim of the minimap button, one for each kind
-- of notification with something new (modules/Notify.lua). A click on one opens the list, where all of them are seen, so the dots go.
--
-- THE BUTTON IS LIBDBICON'S AND STAYS AS IT IS. A dot is this addon's own small frame with the button as its parent, so it
-- moves, hides and fades with it. Nothing is hooked, and no field or script of the button is written.
-- That a dot takes a click is a documented deviation (docs/ARCHITECTURE.md): launcher-§2 leaves the clicks to the library.
--
-- LOAD ORDER. Conventional: everything here is reached at CALL time.
local Dots = {}
NS.NotifyDots = Dots

local L = NS.L

local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"      -- a white disc, the client's own on both
local RIM = 1
local MOST = 99
local WIDTHS = { 14, 16, 20 }      -- a dot's size, by how many signs its number has
local BRIGHT = 0.6                 -- from this brightness on, a dot's number is dark

-- Where each dot's center is, from the button's, on a button 31 wide.
local PLACE = { warning = { 13, 13 }, wanted = { 18, -1 }, addon = { 12, -14 }, suggestion = { -10, -14 } }

--- The white disc itself, for modules/Float.lua.
Dots.ROUND = ROUND

local dots = {}

--- The minimap button, or nil when there is none.
function Dots.Button()
    if not NS.Launcher:IsRegistered() then return nil end
    local icons = LibStub and LibStub("LibDBIcon-1.0", true)
    return icons and icons:GetMinimapButton(NS.name) or nil
end

--- A kind's dot, or nil before it was first shown.
function Dots.Dot(kind) return dots[kind] end

--- Color a disc and the number on it so that the number can be read.
function Dots.Tint(disc, text, r, g, b)
    disc:SetVertexColor(r, g, b)
    local bright = 0.3 * r + 0.59 * g + 0.11 * b >= BRIGHT
    text:SetTextColor(NS.SkinColor(bright and "cs.chipOn" or "cs.dotText"))
end

--- A disc with a number in the middle, on `parent`.
function Dots.MakeDisc(parent, layer)
    local disc = parent:CreateTexture(nil, layer)
    disc:SetTexture(ROUND)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("CENTER", disc, "CENTER", 0, 0)
    text:SetWordWrap(false)
    NS.Skin.Font(text)
    return disc, text
end

--- A round spot with a rim and a number on it, over `parent`: a frame of `frameType` with `rim`, `disc` and `text`.
function Dots.MakeSpot(parent, frameType)
    local dot = CreateFrame(frameType or "Frame", nil, parent)
    dot:SetFrameLevel(parent:GetFrameLevel() + NS.Constants.LAYERS.LEVEL.OVERLAY)
    dot.rim = dot:CreateTexture(nil, "BACKGROUND")
    dot.rim:SetTexture(ROUND)
    dot.rim:SetAllPoints(dot)
    dot.disc, dot.text = Dots.MakeDisc(dot, "ARTWORK")
    dot.disc:SetPoint("TOPLEFT", dot, "TOPLEFT", RIM, -RIM)
    dot.disc:SetPoint("BOTTOMRIGHT", dot, "BOTTOMRIGHT", -RIM, RIM)
    return dot
end

--- Put a number on a spot, which is as large as the number takes. Answers its size.
function Dots.SetNumber(dot, n)
    local words = n > MOST and MOST .. "+" or tostring(n)
    local size = WIDTHS[#words] or WIDTHS[#WIDTHS]
    dot:SetSize(size, size)
    dot.text:SetText(words)
    return size
end

--- A kind's dot on `parent`. A click opens the list beside `anchor`, by default the minimap button.
function Dots.Make(parent, kind, anchor)
    local dot = Dots.MakeSpot(parent, "Button")
    dot:SetScript("OnClick", function()
        NS.FreshList.Close()      -- the ring's own, which the mouse on the dot keeps open
        NS.NotifyList.Show(anchor)
    end)
    NS.Tip.Attach(dot, function()
        return L["%s: %d"]:format(NS.Notify.NAMES[kind], NS.Notify.Count(kind)) .. "\n" .. L["Click for the list."]
    end)
    return dot
end

--- Show a kind's dot with its number, in the kind's color. Answers its size.
function Dots.Fill(dot, kind, n)
    local size = Dots.SetNumber(dot, n)
    dot.rim:SetVertexColor(NS.SkinColor("cs.chipOn"))
    Dots.Tint(dot.disc, dot.text, NS.Notify.Color(kind))
    dot:Show()
    return size
end

local function paint(button, kind, n)
    local dot = dots[kind] or Dots.Make(button, kind)
    dots[kind] = dot
    local place, scale = PLACE[kind], button:GetWidth() / 31
    dot:ClearAllPoints()
    dot:SetPoint("CENTER", button, "CENTER", place[1] * scale, place[2] * scale)
    Dots.Fill(dot, kind, n)
end

--- Draw the dots as the counts are now. None while the addon is off.
function Dots.Paint()
    local button = not NS.IsStoodDown() and Dots.Button() or nil
    for _, kind in ipairs(NS.Notify.KINDS) do
        local n = button and NS.Notify.Count(kind) or 0
        if n > 0 then
            paint(button, kind, n)
        elseif dots[kind] then
            dots[kind]:Hide()
        end
    end
end
