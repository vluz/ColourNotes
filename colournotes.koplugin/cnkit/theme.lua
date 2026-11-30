-- Colours, sizes and fonts shared by every screen.
--
-- Colours are chosen for an E Ink Kaleido 3 panel: saturated mid-tones
-- show well, very pale tints look faded, and colour resolution is half the
-- text resolution, so colour goes into fills and text stays black or white.

local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Font = require("ui/font")
local Screen = Device.screen

local Theme = {}

local function rgb(r, g, b)
    return Blitbuffer.ColorRGB32(r, g, b, 0xFF)
end
Theme.rgb = rgb

-- Scales a size given for a 600 pixel wide screen to this screen.
function Theme.S(n)
    return Screen:scaleBySize(n)
end

-- Two palettes: light, and dark for KOReader's night mode. In night mode
-- each screen is drawn dark and then inverted, because the panel inverts
-- everything again. The two inversions keep the accent colours true.
-- "dark", "black" and "white" are the same in both: the picture viewer
-- stays dark either way.
local PALETTES = {
    light = {
        c = {
            paper = rgb(255, 255, 255), ink = rgb(0, 0, 0), on_ink = rgb(255, 255, 255),
            text2 = rgb(85, 85, 85), line = rgb(190, 190, 190), surface = rgb(238, 238, 238),
        },
        grey = {
            ink = Blitbuffer.COLOR_BLACK, on_ink = Blitbuffer.COLOR_WHITE,
            text2 = Blitbuffer.Color8(0x55), faint = Blitbuffer.Color8(0x88),
        },
    },
    dark = {
        c = {
            paper = rgb(22, 22, 22), ink = rgb(238, 238, 238), on_ink = rgb(22, 22, 22),
            text2 = rgb(165, 165, 165), line = rgb(85, 85, 85), surface = rgb(52, 52, 52),
        },
        grey = {
            ink = Blitbuffer.Color8(0xEE), on_ink = Blitbuffer.Color8(0x16),
            text2 = Blitbuffer.Color8(0xA5), faint = Blitbuffer.Color8(0x70),
        },
    },
}

Theme.c = {
    dark = rgb(34, 34, 34),
    black = rgb(0, 0, 0),
    white = rgb(255, 255, 255),
}

-- Greys for the single-line text widget, which draws in grey only.
Theme.grey = {
    white = Blitbuffer.COLOR_WHITE,
}

Theme.night = false

-- The eight accent colours. "solid" is for dots, bars and inks,
-- "tint" for large card backgrounds under black text.
Theme.accents = {
    { id = "red",    name = "Red",    solid = rgb(225, 45, 45),   tint = rgb(255, 170, 160) },
    { id = "orange", name = "Orange", solid = rgb(245, 125, 0),   tint = rgb(255, 196, 120) },
    { id = "yellow", name = "Yellow", solid = rgb(250, 200, 0),   tint = rgb(255, 232, 120) },
    { id = "green",  name = "Green",  solid = rgb(50, 160, 70),   tint = rgb(170, 225, 160) },
    { id = "teal",   name = "Teal",   solid = rgb(0, 160, 160),   tint = rgb(150, 225, 220) },
    { id = "blue",   name = "Blue",   solid = rgb(30, 105, 225),  tint = rgb(160, 200, 255) },
    { id = "purple", name = "Purple", solid = rgb(130, 60, 200),  tint = rgb(210, 180, 250) },
    { id = "pink",   name = "Pink",   solid = rgb(225, 60, 130),  tint = rgb(255, 180, 210) },
}

Theme.accent_by_id = {}
for i, a in ipairs(Theme.accents) do
    a.index = i
    a.light_tint = a.tint
    -- A deep shade of the colour, for card backgrounds under light text.
    a.dark_tint = rgb(
        math.floor(a.solid.r * 0.36 + 14),
        math.floor(a.solid.g * 0.36 + 14),
        math.floor(a.solid.b * 0.36 + 14))
    Theme.accent_by_id[a.id] = a
end

-- Switches every colour in place, so modules that keep a reference to
-- Theme.c or Theme.grey see the change.
function Theme.apply(night)
    Theme.night = night and true or false
    local p = night and PALETTES.dark or PALETTES.light
    for k, v in pairs(p.c) do
        Theme.c[k] = v
    end
    for k, v in pairs(p.grey) do
        Theme.grey[k] = v
    end
    for _, a in ipairs(Theme.accents) do
        a.tint = night and a.dark_tint or a.light_tint
    end
end

Theme.apply(false)

function Theme.accent(id)
    return Theme.accent_by_id[id] or Theme.accents[6]
end

function Theme.font(size, bold)
    return Font:getFace(bold and "tfont" or "cfont", size)
end

-- Layout constants, in screen pixels.
function Theme.metrics()
    local S = Theme.S
    return {
        w = Screen:getWidth(),
        h = Screen:getHeight(),
        pad = S(12),
        gap = S(8),
        bar_h = S(52),
        radius = S(10),
        touch = S(44),
        chip_h = S(32),
        stripe = S(4),
    }
end

return Theme
