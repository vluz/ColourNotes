-- Small line icons drawn with primitives, so they need no image files
-- and scale to any size. Coordinates are in a box from -1 to 1.

local base = (...):match("^(.*)[/.][^/.]+$")
local gfx = require(base .. "/gfx")

local floor, max, abs = math.floor, math.max, math.abs

local Icons = {}

-- Shape kinds: l = line, c = filled circle, o = ring, r = filled rectangle.
local defs = {
    back = { { "l", 0.35, -0.7, -0.4, 0 }, { "l", -0.4, 0, 0.35, 0.7 } },
    forward = { { "l", -0.35, -0.7, 0.4, 0 }, { "l", 0.4, 0, -0.35, 0.7 } },
    close = { { "l", -0.6, -0.6, 0.6, 0.6 }, { "l", 0.6, -0.6, -0.6, 0.6 } },
    plus = { { "l", 0, -0.7, 0, 0.7 }, { "l", -0.7, 0, 0.7, 0 } },
    minus = { { "l", -0.7, 0, 0.7, 0 } },
    check = { { "l", -0.7, 0.05, -0.2, 0.55 }, { "l", -0.2, 0.55, 0.7, -0.5 } },
    pause = { { "r", -0.55, -0.7, 0.38, 1.4 }, { "r", 0.17, -0.7, 0.38, 1.4 } },
    tune = {
        { "l", -0.8, -0.55, 0.8, -0.55 }, { "c", 0.3, -0.55, 0.22 },
        { "l", -0.8, 0, 0.8, 0 }, { "c", -0.35, 0, 0.22 },
        { "l", -0.8, 0.55, 0.8, 0.55 }, { "c", 0.1, 0.55, 0.22 },
    },
    trash = {
        { "l", -0.75, -0.5, 0.75, -0.5 }, { "l", -0.25, -0.8, 0.25, -0.8 },
        { "l", -0.55, -0.5, -0.45, 0.8 }, { "l", 0.55, -0.5, 0.45, 0.8 },
        { "l", -0.45, 0.8, 0.45, 0.8 }, { "l", 0, -0.2, 0, 0.5 },
    },
    edit = {
        { "l", -0.7, 0.7, -0.5, 0.2 }, { "l", -0.5, 0.2, 0.45, -0.75 },
        { "l", 0.45, -0.75, 0.75, -0.45 }, { "l", 0.75, -0.45, -0.2, 0.5 },
        { "l", -0.2, 0.5, -0.7, 0.7 },
    },
    pen = {
        { "l", -0.7, 0.7, 0.5, -0.5 }, { "c", 0.6, -0.6, 0.22 }, { "l", -0.75, 0.75, -0.55, 0.45 },
    },
    marker = {
        { "l", -0.3, 0.3, 0.5, -0.5 }, { "l", -0.1, 0.5, 0.7, -0.3 }, { "l", -0.3, 0.3, -0.1, 0.5 },
        { "l", 0.5, -0.5, 0.7, -0.3 }, { "l", -0.8, 0.8, 0.2, 0.8 },
    },
    eraser = {
        { "l", -0.1, -0.7, 0.7, 0.1 }, { "l", 0.7, 0.1, 0.1, 0.7 }, { "l", 0.1, 0.7, -0.7, -0.1 },
        { "l", -0.7, -0.1, -0.1, -0.7 }, { "l", -0.4, 0.2, 0.2, -0.4 }, { "l", -0.8, 0.8, 0.8, 0.8 },
    },
    undo = {
        { "l", -0.7, -0.2, 0.25, -0.2 }, { "l", 0.25, -0.2, 0.6, 0.15 }, { "l", 0.6, 0.15, 0.25, 0.5 },
        { "l", 0.25, 0.5, -0.3, 0.5 }, { "l", -0.7, -0.2, -0.3, -0.6 }, { "l", -0.7, -0.2, -0.3, 0.2 },
    },
    redo = {
        { "l", 0.7, -0.2, -0.25, -0.2 }, { "l", -0.25, -0.2, -0.6, 0.15 }, { "l", -0.6, 0.15, -0.25, 0.5 },
        { "l", -0.25, 0.5, 0.3, 0.5 }, { "l", 0.7, -0.2, 0.3, -0.6 }, { "l", 0.7, -0.2, 0.3, 0.2 },
    },
    pin = { { "c", 0, -0.35, 0.42 }, { "l", 0, 0, 0, 0.85 } },
    more = { { "c", 0, -0.6, 0.17 }, { "c", 0, 0, 0.17 }, { "c", 0, 0.6, 0.17 } },
    folder = {
        { "l", -0.8, -0.55, -0.2, -0.55 }, { "l", -0.2, -0.55, 0, -0.3 }, { "l", 0, -0.3, 0.8, -0.3 },
        { "l", 0.8, -0.3, 0.8, 0.6 }, { "l", 0.8, 0.6, -0.8, 0.6 }, { "l", -0.8, 0.6, -0.8, -0.55 },
    },
    image = {
        { "l", -0.8, -0.65, 0.8, -0.65 }, { "l", 0.8, -0.65, 0.8, 0.65 }, { "l", 0.8, 0.65, -0.8, 0.65 },
        { "l", -0.8, 0.65, -0.8, -0.65 }, { "l", -0.6, 0.45, -0.15, -0.05 }, { "l", -0.15, -0.05, 0.15, 0.25 },
        { "l", 0.15, 0.25, 0.35, 0.05 }, { "l", 0.35, 0.05, 0.6, 0.45 }, { "c", 0.4, -0.3, 0.14 },
    },
    text = { { "l", -0.6, -0.65, 0.6, -0.65 }, { "l", 0, -0.65, 0, 0.7 } },
    sketch = {
        { "l", -0.8, 0.3, -0.5, -0.4 }, { "l", -0.5, -0.4, -0.15, 0.35 }, { "l", -0.15, 0.35, 0.2, -0.4 },
        { "l", 0.2, -0.4, 0.5, 0.3 }, { "l", 0.5, 0.3, 0.8, -0.2 },
    },
    info = { { "o", 0, 0, 0.85 }, { "c", 0, -0.42, 0.13 }, { "l", 0, -0.1, 0, 0.5 } },
    palette = { { "o", 0, 0, 0.85 }, { "c", -0.35, -0.25, 0.16 }, { "c", 0.3, -0.35, 0.16 }, { "c", 0.4, 0.2, 0.16 } },
    grid = {
        { "r", -0.75, -0.75, 0.6, 0.6 }, { "r", 0.15, -0.75, 0.6, 0.6 },
        { "r", -0.75, 0.15, 0.6, 0.6 }, { "r", 0.15, 0.15, 0.6, 0.6 },
    },
    stop = { { "r", -0.6, -0.6, 1.2, 1.2 } },
    book = {
        { "l", 0, -0.55, 0, 0.75 }, { "l", 0, -0.55, -0.8, -0.7 }, { "l", -0.8, -0.7, -0.8, 0.6 },
        { "l", -0.8, 0.6, 0, 0.75 }, { "l", 0, -0.55, 0.8, -0.7 }, { "l", 0.8, -0.7, 0.8, 0.6 },
        { "l", 0.8, 0.6, 0, 0.75 },
    },
    search = { { "o", -0.18, -0.18, 0.55 }, { "l", 0.22, 0.22, 0.75, 0.75 } },
    checklist = {
        { "r", -0.8, -0.7, 0.38, 0.38 }, { "l", -0.2, -0.51, 0.8, -0.51 },
        { "r", -0.8, -0.05, 0.38, 0.38 }, { "l", -0.2, 0.14, 0.8, 0.14 },
        { "r", -0.8, 0.6, 0.38, 0.38 }, { "l", -0.2, 0.79, 0.8, 0.79 },
    },
    shuffle = {
        { "l", -0.8, -0.5, -0.3, -0.5 }, { "l", -0.3, -0.5, 0.3, 0.5 }, { "l", 0.3, 0.5, 0.75, 0.5 },
        { "l", -0.8, 0.5, -0.3, 0.5 }, { "l", -0.3, 0.5, 0.3, -0.5 }, { "l", 0.3, -0.5, 0.75, -0.5 },
        { "l", 0.5, -0.75, 0.78, -0.5 }, { "l", 0.5, 0.75, 0.78, 0.5 },
    },
    sort = {
        { "l", -0.4, -0.75, -0.4, 0.75 }, { "l", -0.75, 0.4, -0.4, 0.75 }, { "l", -0.05, 0.4, -0.4, 0.75 },
        { "l", 0.4, 0.75, 0.4, -0.75 }, { "l", 0.75, -0.4, 0.4, -0.75 }, { "l", 0.05, -0.4, 0.4, -0.75 },
    },
    paper = {
        { "l", -0.7, -0.8, 0.7, -0.8 }, { "l", 0.7, -0.8, 0.7, 0.8 }, { "l", 0.7, 0.8, -0.7, 0.8 },
        { "l", -0.7, -0.8, -0.7, 0.8 }, { "c", -0.27, -0.3, 0.14 }, { "c", 0.27, -0.3, 0.14 },
        { "c", -0.27, 0.3, 0.14 }, { "c", 0.27, 0.3, 0.14 },
    },
}

local function drawHeart(bb, cx, cy, s, color)
    local r = floor(s * 0.42)
    gfx.circle(bb, cx - floor(s * 0.38), cy - floor(s * 0.25), r, color)
    gfx.circle(bb, cx + floor(s * 0.38), cy - floor(s * 0.25), r, color)
    local top, bottom = cy - floor(s * 0.1), cy + floor(s * 0.8)
    local half0 = s * 0.78
    for y = top, bottom do
        local t = (y - top) / max(1, bottom - top)
        local half = floor(half0 * (1 - t) + 0.5)
        if half > 0 then
            bb:paintRectRGB32(cx - half, y, 2 * half, 1, color)
        end
    end
end

local function drawPlay(bb, cx, cy, s, color)
    local h = floor(s * 0.75)
    local x0 = cx - floor(s * 0.45)
    for dy = -h, h do
        local w = floor(s * 1.15 * (1 - abs(dy) / h) + 0.5)
        if w > 0 then
            bb:paintRectRGB32(x0, cy + dy, w, 1, color)
        end
    end
end

-- Draws an icon centred on (cx, cy). size is the full extent in pixels.
-- bg is only needed for icons with hollow parts drawn as rings.
function Icons.draw(bb, name, cx, cy, size, color, bg)
    local s = size / 2
    if name == "heart" then
        return drawHeart(bb, cx, cy, s, color)
    elseif name == "heart_outline" then
        drawHeart(bb, cx, cy, s, color)
        return drawHeart(bb, cx, cy + floor(s * 0.04), s * 0.66, bg)
    elseif name == "play" then
        return drawPlay(bb, cx, cy, s, color)
    end
    local def = defs[name]
    if not def then
        return
    end
    local lw = max(2, floor(size / 9 + 0.5))
    for _, p in ipairs(def) do
        local kind = p[1]
        if kind == "l" then
            gfx.line(bb, cx + floor(p[2] * s), cy + floor(p[3] * s), cx + floor(p[4] * s), cy + floor(p[5] * s), lw, color)
        elseif kind == "c" then
            gfx.circle(bb, cx + floor(p[2] * s), cy + floor(p[3] * s), max(1, floor(p[4] * s)), color)
        elseif kind == "o" then
            gfx.ring(bb, cx + floor(p[2] * s), cy + floor(p[3] * s), max(2, floor(p[4] * s)), lw, color, bg)
        elseif kind == "r" then
            gfx.fill(bb, cx + floor(p[2] * s), cy + floor(p[3] * s), max(1, floor(p[4] * s)), max(1, floor(p[5] * s)), color)
        end
    end
end

return Icons
