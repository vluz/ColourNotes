-- Reusable interface parts: app bar, chips, floating button, pager,
-- bottom sheet, stepper, buttons and empty states. Each one draws itself
-- and registers its own tap targets on the screen it is given.

local base = (...):match("^(.*)[/.][^/.]+$")
local Theme = require(base .. "/theme")
local gfx = require(base .. "/gfx")
local Icons = require(base .. "/icons")

local floor, max, min = math.floor, math.max, math.min
local S = Theme.S

local ui = {}

-- App bar ------------------------------------------------------------------

-- opts: title, subtitle, back (function), actions (list of
-- { icon, fn, on (boolean, draws the icon filled in an accent) }),
-- fill (bar colour, default paper), stripe (false hides the rainbow strip).
-- Returns the y coordinate below the bar.
function ui.appBar(screen, bb, opts)
    local m = screen.m
    local w, h = m.w, m.bar_h
    local fill = opts.fill or Theme.c.paper
    gfx.fill(bb, 0, 0, w, h, fill)

    local x = m.pad
    local icon = S(22)
    if opts.back then
        Icons.draw(bb, "back", x + floor(m.touch / 2) - S(4), floor(h / 2), icon, Theme.c.ink, fill)
        screen:hit(0, 0, m.pad + m.touch, h, opts.back)
        x = x + m.touch
    end

    local right = w - m.pad
    for i = #(opts.actions or {}), 1, -1 do
        local a = opts.actions[i]
        local cx = right - floor(m.touch / 2)
        if a.on then
            gfx.circle(bb, cx, floor(h / 2), floor(m.touch / 2) - S(3), a.on_color or Theme.c.ink)
            Icons.draw(bb, a.icon, cx, floor(h / 2), icon - S(4), a.on_color and Theme.c.white or Theme.c.on_ink,
                a.on_color or Theme.c.ink)
        else
            Icons.draw(bb, a.icon, cx, floor(h / 2), icon, a.color or Theme.c.ink, fill)
        end
        screen:hit(right - m.touch, 0, m.touch, h, a.fn)
        right = right - m.touch - S(2)
    end

    local text_w = right - x - m.gap
    if opts.subtitle then
        local _, th = gfx.measure("Ag", 19, true)
        local _, sh = gfx.measure("Ag", 12, false)
        local top = floor((h - th - sh) / 2) + S(1)
        gfx.text(bb, opts.title, x, top, { size = 19, bold = true, max_width = text_w })
        gfx.text(bb, opts.subtitle, x, top + th - S(2), { size = 12, color = Theme.grey.text2, max_width = text_w })
    else
        gfx.textIn(bb, opts.title, x, 0, text_w, h, { size = 20, bold = true, align = "left" })
        if opts.on_title then
            screen:hit(x, 0, text_w, h, opts.on_title)
        end
    end

    if opts.stripe == false then
        gfx.fill(bb, 0, h, w, S(1), Theme.c.line)
        return h + S(1)
    end
    gfx.spectrum(bb, 0, h, w, m.stripe)
    return h + m.stripe
end

-- Chips --------------------------------------------------------------------

-- items: list of { id, label } or { id, dot = colour }.
-- Draws a single row and returns its height.
function ui.chips(screen, bb, x, y, w, items, selected, on_select)
    local m = screen.m
    local h = m.chip_h
    local cx = x
    for _, item in ipairs(items) do
        local on = item.id == selected
        local cw
        if item.dot then
            cw = h
            local r = floor(h / 2)
            if on then
                gfx.circle(bb, cx + r, y + r, r, Theme.c.ink)
                gfx.circle(bb, cx + r, y + r, r - S(3), Theme.c.paper)
                gfx.circle(bb, cx + r, y + r, r - S(6), item.dot)
            else
                gfx.circle(bb, cx + r, y + r, r - S(4), item.dot)
            end
        else
            cw = gfx.measure(item.label, 14, true) + S(24)
            if on then
                gfx.rrect(bb, cx, y, cw, h, floor(h / 2), Theme.c.ink)
                gfx.textIn(bb, item.label, cx, y, cw, h, { size = 14, bold = true, color = Theme.grey.on_ink })
            else
                gfx.rrectStroke(bb, cx, y, cw, h, floor(h / 2), S(1), Theme.c.line, Theme.c.paper)
                gfx.textIn(bb, item.label, cx, y, cw, h, { size = 14, bold = true })
            end
        end
        local id = item.id
        screen:hit(cx - S(3), y - S(6), cw + S(6), h + S(12), function()
            on_select(id)
        end)
        cx = cx + cw + S(8)
        if cx > x + w then
            break
        end
    end
    return h
end

-- Floating action button ---------------------------------------------------

function ui.fab(screen, bb, icon, color, fn, slot)
    local m = screen.m
    local r = S(30)
    local cx = m.w - m.pad - r - S(4)
    local cy = m.h - m.pad - r - S(8) - (slot or 0) * (2 * r + S(14))
    gfx.circle(bb, cx, cy + S(3), r, Theme.c.line)
    gfx.circle(bb, cx, cy, r, color)
    Icons.draw(bb, icon, cx, cy, S(26), rawequal(color, Theme.c.ink) and Theme.c.on_ink or Theme.c.white, color)
    screen:hit(cx - r - S(6), cy - r - S(6), 2 * r + S(12), 2 * r + S(12), fn)
end

-- Pager --------------------------------------------------------------------

-- Draws "<  2 / 5  >" centred at y. Returns its height.
function ui.pager(screen, bb, y, page, pages, on_prev, on_next)
    local m = screen.m
    local h = S(40)
    if pages <= 1 then
        return h
    end
    local label = string.format("%d / %d", page, pages)
    local lw = gfx.measure(label, 15, true)
    local cx = floor(m.w / 2)
    gfx.textIn(bb, label, cx - floor(lw / 2), y, lw, h, { size = 15, bold = true })
    local off = floor(lw / 2) + S(34)
    if page > 1 then
        Icons.draw(bb, "back", cx - off, y + floor(h / 2), S(18), Theme.c.ink, Theme.c.paper)
        screen:hit(cx - off - S(40), y - S(8), S(80), h + S(16), on_prev)
    end
    if page < pages then
        Icons.draw(bb, "forward", cx + off, y + floor(h / 2), S(18), Theme.c.ink, Theme.c.paper)
        screen:hit(cx + off - S(40), y - S(8), S(80), h + S(16), on_next)
    end
    return h
end

-- Buttons ------------------------------------------------------------------

-- opts: fill (colour), light (true for white text), icon, size.
function ui.button(screen, bb, x, y, w, h, label, opts, fn)
    opts = opts or {}
    local fill = opts.fill or Theme.c.paper
    if opts.fill then
        gfx.rrect(bb, x, y, w, h, floor(h / 2), fill)
    else
        gfx.rrectStroke(bb, x, y, w, h, floor(h / 2), S(2), Theme.c.ink, fill)
    end
    -- Text on an ink-filled button follows the theme. opts.light is for
    -- white text on a colour fill.
    local on_ink = rawequal(opts.fill, Theme.c.ink)
    local grey = on_ink and Theme.grey.on_ink or (opts.light and Theme.grey.white or Theme.grey.ink)
    local icon_colour = on_ink and Theme.c.on_ink or (opts.light and Theme.c.white or Theme.c.ink)
    local tx, tw = x, w
    if opts.icon then
        local lw = gfx.measure(label, opts.size or 15, true)
        local total = S(20) + S(8) + lw
        local ix = x + floor((w - total) / 2) + S(10)
        Icons.draw(bb, opts.icon, ix, y + floor(h / 2), S(18), icon_colour, fill)
        tx = ix + S(18)
        tw = lw
    end
    gfx.textIn(bb, label, tx, y, tw, h, { size = opts.size or 15, bold = true, color = grey })
    screen:hit(x, y, w, h, fn)
end

-- Round icon button. opts: fill, color, on (draws a ring around it).
function ui.iconButton(screen, bb, cx, cy, icon, opts, fn)
    opts = opts or {}
    local r = opts.r or S(22)
    local fill = opts.fill or Theme.c.paper
    if opts.on then
        gfx.circle(bb, cx, cy, r, Theme.c.ink)
        Icons.draw(bb, icon, cx, cy, opts.size or S(22), Theme.c.on_ink, Theme.c.ink)
    else
        if opts.fill then
            gfx.circle(bb, cx, cy, r, fill)
        end
        Icons.draw(bb, icon, cx, cy, opts.size or S(22), opts.color or Theme.c.ink, fill)
    end
    screen:hit(cx - r - S(3), cy - r - S(3), 2 * r + S(6), 2 * r + S(6), fn)
end

-- Stepper ------------------------------------------------------------------

-- A labelled value with minus and plus buttons and a filled track.
-- frac is the position from 0 to 1. Returns its height.
function ui.stepper(screen, bb, x, y, w, label, value_text, frac, color, on_minus, on_plus)
    local h = S(46)
    local btn = S(40)
    gfx.text(bb, label, x, y, { size = 13, bold = true })
    gfx.text(bb, value_text, x, y, { size = 13, color = Theme.grey.text2, width = w, align = "right" })
    local ty = y + S(22)
    local track_x = x + btn + S(8)
    local track_w = w - 2 * (btn + S(8))
    local track_h = S(10)
    local track_y = ty + floor((S(24) - track_h) / 2)
    gfx.rrect(bb, track_x, track_y, track_w, track_h, floor(track_h / 2), Theme.c.surface)
    local fw = floor(track_w * max(0, min(1, frac)))
    if fw > track_h then
        gfx.rrect(bb, track_x, track_y, fw, track_h, floor(track_h / 2), color)
    end
    gfx.circle(bb, track_x + max(floor(track_h / 2), fw), track_y + floor(track_h / 2), S(9), Theme.c.ink)
    Icons.draw(bb, "minus", x + floor(btn / 2), ty + S(12), S(18), Theme.c.ink, Theme.c.paper)
    Icons.draw(bb, "plus", x + w - floor(btn / 2), ty + S(12), S(18), Theme.c.ink, Theme.c.paper)
    screen:hit(x - S(6), y, btn + S(12), h + S(6), on_minus)
    screen:hit(x + w - btn - S(6), y, btn + S(12), h + S(6), on_plus)
    return h + S(8)
end

-- Bottom sheet -------------------------------------------------------------

local Sheet = {}
Sheet.__index = Sheet

-- opts: title, rows (list of { icon, text, sub, dot, fn, danger }) or
-- height plus draw(sheet, screen, bb, x, y, w, h) for custom content.
function ui.sheet(opts)
    return setmetatable(opts, Sheet)
end

function Sheet:render(screen, bb)
    local m = screen.m
    local row_h = S(52)
    local title_h = self.title and S(46) or S(14)
    local header_h = self.header and (self.header_h or 0) or 0
    local body_h = self.height or (header_h + #(self.rows or {}) * row_h)
    local h = title_h + body_h + m.pad
    local y = m.h - h
    local r = S(18)

    -- Taps outside the sheet close it. Taps on the sheet itself do nothing.
    screen.hits = {}
    screen:hit(0, 0, m.w, m.h, function()
        screen:closeOverlay()
    end)
    screen:hit(0, y, m.w, h, function() end)

    gfx.rrect(bb, 0, y - S(3), m.w, h + S(3) + r, r, Theme.c.ink)
    gfx.rrect(bb, 0, y, m.w, h + r, r, Theme.c.paper)
    gfx.rrect(bb, floor(m.w / 2) - S(22), y + S(8), S(44), S(5), S(2), Theme.c.line)

    if self.title then
        gfx.textIn(bb, self.title, m.pad + S(4), y + S(10), m.w - 2 * m.pad, title_h - S(10),
            { size = 16, bold = true, align = "left" })
    end

    local cy = y + title_h
    if self.draw then
        self.draw(self, screen, bb, m.pad, cy, m.w - 2 * m.pad, body_h)
        return
    end
    if self.header then
        self.header(self, screen, bb, m.pad, cy, m.w - 2 * m.pad)
        cy = cy + header_h
    end
    for _, row in ipairs(self.rows) do
        local tx = m.pad + S(4)
        if row.dot then
            gfx.circle(bb, tx + S(13), cy + floor(row_h / 2), S(13), row.dot)
            tx = tx + S(40)
        elseif row.icon then
            Icons.draw(bb, row.icon, tx + S(13), cy + floor(row_h / 2), S(22), Theme.c.ink, Theme.c.paper)
            tx = tx + S(40)
        end
        if row.sub then
            gfx.text(bb, row.text, tx, cy + S(6), { size = 16, bold = true })
            gfx.text(bb, row.sub, tx, cy + S(28), { size = 12, color = Theme.grey.text2 })
        else
            gfx.textIn(bb, row.text, tx, cy, m.w - tx - m.pad, row_h, { size = 16, bold = true, align = "left" })
        end
        if row.checked then
            Icons.draw(bb, "check", m.w - m.pad - S(20), cy + floor(row_h / 2), S(20), Theme.c.ink, Theme.c.paper)
        end
        local fn = row.fn
        screen:hit(0, cy, m.w, row_h, function()
            screen.overlay = nil
            if fn then
                fn()
            end
            screen:redraw()
        end)
        cy = cy + row_h
    end
end

-- Colour row ---------------------------------------------------------------

-- A row of the eight accent colours as large dots. The selected one is
-- ringed and ticked. Returns its height.
function ui.colourRow(screen, bb, x, y, w, selected, on_select)
    local n = #Theme.accents
    local step = floor(w / n)
    local r = min(S(24), floor(step / 2) - S(8))
    local h = 2 * r + S(24)
    local cy = y + floor(h / 2)
    for i, a in ipairs(Theme.accents) do
        local cx = x + (i - 1) * step + floor(step / 2)
        if a.id == selected then
            gfx.circle(bb, cx, cy, r + S(6), Theme.c.ink)
            gfx.circle(bb, cx, cy, r + S(3), Theme.c.paper)
        end
        gfx.circle(bb, cx, cy, r, a.solid)
        if a.id == selected then
            Icons.draw(bb, "check", cx, cy, floor(r * 0.9), Theme.c.white, a.solid)
        end
        local id = a.id
        screen:hit(cx - floor(step / 2), y, step, h, function()
            on_select(id)
        end)
    end
    return h
end

-- Empty state --------------------------------------------------------------

function ui.empty(bb, x, y, w, h, icon, title, text)
    local cy = y + floor(h / 2) - S(60)
    gfx.circle(bb, x + floor(w / 2), cy, S(44), Theme.c.surface)
    Icons.draw(bb, icon, x + floor(w / 2), cy, S(40), Theme.c.text2, Theme.c.surface)
    gfx.text(bb, title, x, cy + S(60), { size = 18, bold = true, width = w, align = "center" })
    if text then
        gfx.textbox(bb, text, x + S(40), cy + S(92), w - S(80), S(80), { size = 13, fg = Theme.c.text2, align = "center" })
    end
end

return ui
