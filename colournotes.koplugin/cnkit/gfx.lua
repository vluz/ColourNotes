-- Drawing primitives on a KOReader Blitbuffer: fills, rounded shapes,
-- thick lines, text and pictures. Everything else in the kit draws
-- through this module.

local base = (...):match("^(.*)[/.][^/.]+$")
local Theme = require(base .. "/theme")

local TextBoxWidget = require("ui/widget/textboxwidget")
local TextWidget = require("ui/widget/textwidget")

local floor, ceil, sqrt, max, min, abs = math.floor, math.ceil, math.sqrt, math.max, math.min, math.abs

local gfx = {}

gfx.rgb = Theme.rgb

-- The preview harness sets this global to track which text a fill covers.
local function hook(bb, x, y, w, h)
    local fn = rawget(_G, "PREVIEW_FILL_HOOK")
    if fn then
        fn(bb, x, y, w, h)
    end
end

function gfx.fill(bb, x, y, w, h, color)
    if w <= 0 or h <= 0 then
        return
    end
    bb:paintRectRGB32(x, y, w, h, color)
    hook(bb, x, y, w, h)
end

-- Horizontal inset of a rounded corner of radius r at row i (0 is the outer edge).
local function inset(r, i)
    local dy = r - i - 0.5
    return r - floor(sqrt(max(0, r * r - dy * dy)) + 0.5)
end

-- Filled rectangle with rounded corners.
function gfx.rrect(bb, x, y, w, h, r, color)
    if w <= 0 or h <= 0 then
        return
    end
    r = floor(min(r or 0, w / 2, h / 2))
    if r <= 0 then
        return gfx.fill(bb, x, y, w, h, color)
    end
    for i = 0, r - 1 do
        local d = inset(r, i)
        bb:paintRectRGB32(x + d, y + i, w - 2 * d, 1, color)
        bb:paintRectRGB32(x + d, y + h - 1 - i, w - 2 * d, 1, color)
    end
    bb:paintRectRGB32(x, y + r, w, h - 2 * r, color)
    hook(bb, x, y, w, h)
end

-- Rounded rectangle with a border: outer shape in the stroke colour,
-- inner shape in the fill colour.
function gfx.rrectStroke(bb, x, y, w, h, r, bw, stroke, fill)
    gfx.rrect(bb, x, y, w, h, r, stroke)
    gfx.rrect(bb, x + bw, y + bw, w - 2 * bw, h - 2 * bw, max(0, r - bw), fill)
end

-- Card with a soft drop edge: a grey shape offset down, then the card.
function gfx.card(bb, x, y, w, h, r, fill, lift)
    lift = lift or Theme.S(2)
    gfx.rrect(bb, x, y + lift, w, h, r, Theme.c.line)
    gfx.rrect(bb, x, y, w, h, r, fill)
end

function gfx.circle(bb, cx, cy, r, color)
    for dy = -r, r do
        local half = floor(sqrt(max(0, r * r - dy * dy)) + 0.5)
        if half > 0 then
            bb:paintRectRGB32(cx - half, cy + dy, 2 * half, 1, color)
        end
    end
    hook(bb, cx - r, cy - r, 2 * r, 2 * r)
end

function gfx.ring(bb, cx, cy, r, bw, stroke, fill)
    gfx.circle(bb, cx, cy, r, stroke)
    gfx.circle(bb, cx, cy, r - bw, fill)
end

-- Thick line made of round dots. Used for icons and ink strokes.
function gfx.line(bb, x0, y0, x1, y1, width, color)
    local dx, dy = x1 - x0, y1 - y0
    local dist = sqrt(dx * dx + dy * dy)
    local r = max(1, floor(width / 2))
    local steps = max(1, ceil(dist / max(1, r * 0.6)))
    for i = 0, steps do
        local px = floor(x0 + dx * i / steps + 0.5)
        local py = floor(y0 + dy * i / steps + 0.5)
        if width <= 2 then
            bb:paintRectRGB32(px, py, width, width, color)
        else
            for sy = -r, r do
                local half = floor(sqrt(max(0, r * r - sy * sy)) + 0.5)
                if half > 0 then
                    bb:paintRectRGB32(px - half, py + sy, 2 * half, 1, color)
                end
            end
        end
    end
end

function gfx.polyline(bb, points, width, color)
    for i = 2, #points do
        gfx.line(bb, points[i - 1][1], points[i - 1][2], points[i][1], points[i][2], width, color)
    end
end

-- Text ---------------------------------------------------------------------

function gfx.measure(text, size, bold, max_width)
    local tw = TextWidget:new{ text = text, face = Theme.font(size, bold), max_width = max_width }
    local s = tw:getSize()
    tw:free()
    return s.w, s.h
end

-- Draws one line of text. opts: size, bold, color (a grey), max_width,
-- align ("left", "center", "right") within opts.width.
-- Returns the drawn width and height.
function gfx.text(bb, text, x, y, opts)
    opts = opts or {}
    local tw = TextWidget:new{
        text = text,
        face = Theme.font(opts.size or 16, opts.bold),
        fgcolor = opts.color or Theme.grey.ink,
        max_width = opts.max_width or opts.width,
    }
    local s = tw:getSize()
    local tx = x
    if opts.width and opts.align == "center" then
        tx = x + floor((opts.width - s.w) / 2)
    elseif opts.width and opts.align == "right" then
        tx = x + opts.width - s.w
    end
    tw:paintTo(bb, tx, y)
    tw:free()
    return s.w, s.h
end

-- Draws one line of text centred in a rectangle, both ways.
function gfx.textIn(bb, text, x, y, w, h, opts)
    opts = opts or {}
    local tw = TextWidget:new{
        text = text,
        face = Theme.font(opts.size or 16, opts.bold),
        fgcolor = opts.color or Theme.grey.ink,
        max_width = w,
    }
    local s = tw:getSize()
    local tx = x + floor((w - s.w) / 2)
    if opts.align == "left" then
        tx = x
    end
    tw:paintTo(bb, tx, y + floor((h - s.h) / 2))
    tw:free()
    return s.w, s.h
end

-- Draws wrapped text in a box. opts: size, bold, fg, bg (RGB colours).
-- Text that does not fit ends in an ellipsis.
function gfx.textbox(bb, text, x, y, w, h, opts)
    opts = opts or {}
    local face = Theme.font(opts.size or 15, opts.bold)
    local line_px = floor(1.3 * face.size + 0.5)
    local fit_h = max(line_px, floor(h / line_px) * line_px)
    local tb = TextBoxWidget:new{
        text = text,
        face = face,
        width = w,
        height = fit_h,
        height_overflow_show_ellipsis = true,
        fgcolor = opts.fg or Theme.c.ink,
        bgcolor = opts.bg or Theme.c.paper,
        alignment = opts.align or "left",
    }
    tb:paintTo(bb, x, y)
    tb:free()
    return fit_h
end

-- Height that wrapped text needs at a given width, without drawing it.
function gfx.measureBlock(text, w, size, bold)
    local tb = TextBoxWidget:new{
        text = text,
        face = Theme.font(size or 15, bold),
        width = w,
    }
    local h = tb:getSize().h
    tb:free()
    return h
end

-- Draws wrapped text without a fixed height, at most max_h tall.
-- Returns the height used. opts as for gfx.textbox.
function gfx.textblock(bb, text, x, y, w, max_h, opts)
    opts = opts or {}
    local face = Theme.font(opts.size or 15, opts.bold)
    local line_px = floor(1.3 * face.size + 0.5)
    local tb = TextBoxWidget:new{
        text = text,
        face = face,
        width = w,
        fgcolor = opts.fg or Theme.c.ink,
        bgcolor = opts.bg or Theme.c.paper,
        alignment = opts.align or "left",
    }
    local h = tb:getSize().h
    tb:free()
    if h > max_h then
        return gfx.textbox(bb, text, x, y, w, max_h, opts) or max(line_px, floor(max_h / line_px) * line_px)
    end
    gfx.textbox(bb, text, x, y, w, h, opts)
    return h
end

-- Pictures -----------------------------------------------------------------

-- Blits a picture so that it covers the rectangle, cropped at the centre.
-- The picture must already be at least as large as the rectangle.
function gfx.cover(bb, src, x, y, w, h)
    local sw, sh = src:getWidth(), src:getHeight()
    local ox = max(0, floor((sw - w) / 2))
    local oy = max(0, floor((sh - h) / 2))
    local dw, dh = min(w, sw), min(h, sh)
    bb:blitFrom(src, x + floor((w - dw) / 2), y + floor((h - dh) / 2), ox, oy, dw, dh)
end

-- Paints the four corners outside a rounded rectangle in the background
-- colour, which rounds whatever was drawn there before.
-- With top_only set, the bottom corners are left square.
function gfx.roundCorners(bb, x, y, w, h, r, bg, top_only)
    r = floor(min(r, w / 2, h / 2))
    for i = 0, r - 1 do
        local d = inset(r, i)
        if d > 0 then
            bb:paintRectRGB32(x, y + i, d, 1, bg)
            bb:paintRectRGB32(x + w - d, y + i, d, 1, bg)
            if not top_only then
                bb:paintRectRGB32(x, y + h - 1 - i, d, 1, bg)
                bb:paintRectRGB32(x + w - d, y + h - 1 - i, d, 1, bg)
            end
        end
    end
end

-- Scale that fits (sw, sh) inside (w, h) keeping the aspect ratio.
function gfx.fitInside(sw, sh, w, h)
    local k = min(w / sw, h / sh)
    return max(1, floor(sw * k + 0.5)), max(1, floor(sh * k + 0.5))
end

-- Scale that makes (sw, sh) cover (w, h) keeping the aspect ratio.
function gfx.fitCover(sw, sh, w, h)
    local k = max(w / sw, h / sh)
    return max(1, ceil(sw * k)), max(1, ceil(sh * k))
end

-- The rainbow strip used as the signature of the apps.
function gfx.spectrum(bb, x, y, w, h)
    local n = #Theme.accents
    local seg = floor(w / n)
    for i, a in ipairs(Theme.accents) do
        local sw = (i == n) and (w - seg * (n - 1)) or seg
        bb:paintRectRGB32(x + (i - 1) * seg, y, sw, h, a.solid)
    end
    hook(bb, x, y, w, h)
end

gfx.abs = abs

return gfx
