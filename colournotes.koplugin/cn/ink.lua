-- Ink colours and stroke rendering, shared by the canvas and by the
-- small sketch previews on cards.

local Theme = require("cnkit/theme")
local gfx = require("cnkit/gfx")

local floor, max = math.floor, math.max

local Ink = {}

-- Ink ids in toolbar order: black first, then the eight accents.
Ink.ids = { "black" }
for _, a in ipairs(Theme.accents) do
    Ink.ids[#Ink.ids + 1] = a.id
end

local EXPORT_BLACK = gfx.rgb(0, 0, 0)
local EXPORT_GREY = gfx.rgb(190, 190, 190)

-- "Black" ink follows the theme, so it shows on dark paper at night.
-- With export set, the daylight colours are used whatever the theme.
function Ink.pen(id, export)
    if id == "black" then
        return export and EXPORT_BLACK or Theme.c.ink
    end
    return Theme.accent(id).solid
end

-- Markers use the lighter tint, like a highlighter. Black becomes grey.
function Ink.marker(id, export)
    if id == "black" then
        return export and EXPORT_GREY or Theme.c.line
    end
    local a = Theme.accent(id)
    return export and a.light_tint or a.tint
end

function Ink.colour(stroke, export)
    if stroke.tool == "marker" then
        return Ink.marker(stroke.colour, export)
    end
    return Ink.pen(stroke.colour, export)
end

-- Draws one stroke. Points are scaled by k and moved by (ox, oy).
function Ink.drawStroke(bb, stroke, ox, oy, k, export)
    local p = stroke.points
    local width = max(2, floor(stroke.width * k + 0.5))
    local colour = Ink.colour(stroke, export)
    if #p == 2 then
        gfx.line(bb, ox + floor(p[1] * k), oy + floor(p[2] * k), ox + floor(p[1] * k), oy + floor(p[2] * k), width, colour)
        return
    end
    for i = 1, #p - 3, 2 do
        gfx.line(bb,
            ox + floor(p[i] * k), oy + floor(p[i + 1] * k),
            ox + floor(p[i + 2] * k), oy + floor(p[i + 3] * k),
            width, colour)
    end
end

-- Draws a whole model: markers first, so pen lines stay on top of them.
function Ink.drawModel(bb, model, ox, oy, k, export)
    for _, stroke in ipairs(model.strokes) do
        if stroke.tool == "marker" then
            Ink.drawStroke(bb, stroke, ox, oy, k, export)
        end
    end
    for _, stroke in ipairs(model.strokes) do
        if stroke.tool ~= "marker" then
            Ink.drawStroke(bb, stroke, ox, oy, k, export)
        end
    end
end

-- Draws a model scaled to fit a rectangle, centred. With crop set, the
-- drawing's own bounding box is fitted instead of the whole canvas.
function Ink.drawFitted(bb, model, x, y, w, h, crop)
    local sx, sy, sw, sh = 0, 0, model.w, model.h
    if crop then
        local bx, by, bw, bh = model:bounds()
        if not bx then
            return
        end
        local margin = 12
        sx, sy, sw, sh = bx - margin, by - margin, bw + 2 * margin, bh + 2 * margin
    end
    local k = math.min(w / sw, h / sh, 1)
    local ox = x + floor((w - sw * k) / 2) - floor(sx * k)
    local oy = y + floor((h - sh * k) / 2) - floor(sy * k)
    Ink.drawModel(bb, model, ox, oy, k)
end

return Ink
