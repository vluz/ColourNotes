-- Sketch screen: draw with a finger in nine inks, with a pen, a marker
-- and a stroke eraser.
--
-- While a finger moves, each new segment is painted straight onto the
-- screen and refreshed with the fastest mode. When the finger lifts, the
-- stroke area gets one colour-quality refresh.

local AppScreen = require("cnkit/screen")
local Theme = require("cnkit/theme")
local gfx = require("cnkit/gfx")
local ui = require("cnkit/ui")
local Ink = require("cn/ink")
local Strokes = require("cn/strokes")

local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Geom = require("ui/geometry")
local UIManager = require("ui/uimanager")
local _ = require("gettext")

local floor, max, min = math.floor, math.max, math.min
local S = Theme.S

local Canvas = AppScreen:extend{
    wants_pointer = true,
}

function Canvas:setup()
    local m = self.m
    self.cy = m.bar_h + S(1)
    self.tool_h = S(112)
    self.ch = m.h - self.cy - self.tool_h
    self.widths = { S(2), S(4), S(7) }
    self.tool = "pen"
    self.colour = "black"
    self.width_index = 2
    self.dirty = false

    local loaded = self.model
    self.model = Strokes:new(m.w, self.ch)
    if loaded then
        self.model.paper = loaded.paper or "plain"
        -- A sketch made on another screen size is scaled to this one.
        local k = min(m.w / loaded.w, self.ch / loaded.h)
        for _, stroke in ipairs(loaded.strokes) do
            if k ~= 1 then
                for i = 1, #stroke.points do
                    stroke.points[i] = floor(stroke.points[i] * k + 0.5)
                end
                stroke.width = max(2, floor(stroke.width * k + 0.5))
            end
            self.model.strokes[#self.model.strokes + 1] = stroke
        end
    end

    self.buf = Blitbuffer.new(m.w, self.ch, Blitbuffer.TYPE_BBRGB32)
    self:rerender()
end

local PAPERS = { "plain", "dots", "lines", "grid" }
local PAPER_NAMES = { plain = "Plain paper", dots = "Dotted paper", lines = "Lined paper", grid = "Squared paper" }

-- Draws the paper pattern. It is only a guide: the saved picture
-- leaves it out.
function Canvas:paintPaper(bb)
    local paper = self.model.paper
    if paper == "plain" then
        return
    end
    local w, h = bb:getWidth(), bb:getHeight()
    local step = S(28)
    local colour = Theme.c.line
    if paper == "dots" then
        local r = math.max(1, S(1))
        for y = step, h - 1, step do
            for x = step, w - 1, step do
                bb:paintRectRGB32(x - r, y - r, 2 * r + 1, 2 * r + 1, colour)
            end
        end
        return
    end
    for y = step, h - 1, step do
        bb:paintRectRGB32(0, y, w, 1, colour)
    end
    if paper == "grid" then
        for x = step, w - 1, step do
            bb:paintRectRGB32(x, 0, 1, h, colour)
        end
    end
end

function Canvas:rerender()
    self.buf:paintRectRGB32(0, 0, self.buf:getWidth(), self.buf:getHeight(), Theme.c.paper)
    self:paintPaper(self.buf)
    Ink.drawModel(self.buf, self.model, 0, 0, 1)
end

function Canvas:nextPaper()
    local index = 1
    for i, p in ipairs(PAPERS) do
        if p == self.model.paper then
            index = i
        end
    end
    self.model.paper = PAPERS[index % #PAPERS + 1]
    self.dirty = true
    self:rerender()
    self:showToast(_(PAPER_NAMES[self.model.paper]))
end

function Canvas:strokeWidth()
    local w = self.widths[self.width_index]
    if self.tool == "marker" then
        return w * 3
    end
    return w
end

-- Painting -----------------------------------------------------------------

function Canvas:renderToolbar(bb)
    local m = self.m
    local y = self.cy + self.ch
    gfx.fill(bb, 0, y, m.w, self.tool_h, Theme.c.paper)
    gfx.fill(bb, 0, y, m.w, S(1), Theme.c.line)

    local row_h = floor(self.tool_h / 2)
    local cy1 = y + floor(row_h / 2) + S(2)
    local tools = { { "pen", "pen" }, { "marker", "marker" }, { "eraser", "eraser" } }
    for i, t in ipairs(tools) do
        local id = t[1]
        ui.iconButton(self, bb, m.pad + S(24) + (i - 1) * S(58), cy1, t[2], { on = self.tool == id }, function()
            self.tool = id
            self:redrawToolbar()
        end)
    end

    -- Stroke widths, shown as dots of the real pen size.
    for i = 1, 3 do
        local cx = m.w - m.pad - S(24) - (3 - i) * S(52)
        local r = max(3, floor(self.widths[i] * 1.2))
        if i == self.width_index then
            gfx.ring(bb, cx, cy1, S(21), S(2), Theme.c.ink, Theme.c.paper)
        end
        gfx.circle(bb, cx, cy1, r, Theme.c.ink)
        self:hit(cx - S(26), cy1 - S(26), S(52), S(52), function()
            self.width_index = i
            self:redrawToolbar()
        end)
    end

    local cy2 = y + row_h + floor(row_h / 2) - S(2)
    local n = #Ink.ids
    local step = floor((m.w - 2 * m.pad) / n)
    for i, id in ipairs(Ink.ids) do
        local cx = m.pad + (i - 1) * step + floor(step / 2)
        local r = S(17)
        if id == self.colour then
            gfx.circle(bb, cx, cy2, r + S(5), Theme.c.ink)
            gfx.circle(bb, cx, cy2, r + S(2), Theme.c.paper)
        end
        gfx.circle(bb, cx, cy2, r, Ink.pen(id))
        self:hit(cx - floor(step / 2), cy2 - S(26), step, S(52), function()
            self.colour = id
            if self.tool == "eraser" then
                self.tool = "pen"
            end
            self:redrawToolbar()
        end)
    end
end

function Canvas:redrawToolbar()
    self:redraw("ui", { x = 0, y = self.cy + self.ch, w = self.m.w, h = self.tool_h })
end

function Canvas:render(bb)
    local m = self.m
    gfx.fill(bb, 0, 0, m.w, m.h, Theme.c.paper)
    ui.appBar(self, bb, {
        title = _("Sketch"),
        stripe = false,
        back = function() self:done() end,
        actions = {
            { icon = "paper", fn = function() self:nextPaper() end },
            { icon = "undo", color = self.model:canUndo() and Theme.c.ink or Theme.c.line, fn = function() self:undo() end },
            { icon = "redo", color = self.model:canRedo() and Theme.c.ink or Theme.c.line, fn = function() self:redoStroke() end },
            { icon = "trash", fn = function() self:clearAll() end },
        },
    })
    bb:blitFrom(self.buf, 0, self.cy, 0, 0, m.w, self.ch)
    self:renderToolbar(bb)
end

-- Drawing ------------------------------------------------------------------

function Canvas:inCanvas(pos)
    return pos.y >= self.cy and pos.y < self.cy + self.ch
end

-- Paints a segment on the canvas buffer and on the screen, and asks for
-- a fast refresh of that area only.
function Canvas:paintSegment(stroke, x0, y0, x1, y1)
    local colour = Ink.colour(stroke)
    local width = stroke.width
    gfx.line(self.buf, x0, y0, x1, y1, width, colour)
    local pad = width + 2
    local rx = max(0, min(x0, x1) - pad)
    local ry = max(0, min(y0, y1) - pad)
    local rw = min(self.m.w - rx, math.abs(x1 - x0) + 2 * pad)
    local rh = min(self.ch - ry, math.abs(y1 - y0) + 2 * pad)
    if rw <= 0 or rh <= 0 then
        return
    end
    Device.screen.bb:blitFrom(self.buf, rx, self.cy + ry, rx, ry, rw, rh)
    AppScreen.fixNight(Device.screen.bb, rx, self.cy + ry, rw, rh)
    local region = Geom:new{ x = rx, y = self.cy + ry, w = rw, h = rh }
    UIManager:setDirty(nil, function()
        return "fast", region, false
    end)
    local s = self.stroke_box
    if not s then
        self.stroke_box = { x0 = rx, y0 = ry, x1 = rx + rw, y1 = ry + rh }
    else
        s.x0, s.y0 = min(s.x0, rx), min(s.y0, ry)
        s.x1, s.y1 = max(s.x1, rx + rw), max(s.y1, ry + rh)
    end
end

function Canvas:eraseAt(x, y)
    if self.model:eraseAt(x, y, S(10)) > 0 then
        self.dirty = true
        self:rerender()
        self:redraw("ui", { x = 0, y = self.cy, w = self.m.w, h = self.ch })
    end
end

function Canvas:pointerDown(pos)
    if not self:inCanvas(pos) then
        return false
    end
    local x, y = pos.x, pos.y - self.cy
    if self.tool == "eraser" then
        self.erasing = true
        self:eraseAt(x, y)
        return true
    end
    self.stroke = self.model:begin(self.tool, self.colour, self:strokeWidth(), x, y)
    self.stroke_box = nil
    self:paintSegment(self.stroke, x, y, x, y)
    return true
end

function Canvas:pointerMove(pos)
    local x = max(0, min(self.m.w - 1, pos.x))
    local y = max(0, min(self.ch - 1, pos.y - self.cy))
    if self.erasing then
        self:eraseAt(x, y)
        return
    end
    local stroke = self.stroke
    if not stroke then
        return
    end
    local p = stroke.points
    local lx, ly = p[#p - 1], p[#p]
    if Strokes.addPoint(stroke, x, y) then
        self:paintSegment(stroke, lx, ly, x, y)
    end
end

function Canvas:pointerUp(pos)
    if self.erasing then
        self.erasing = false
        return
    end
    local stroke = self.stroke
    if not stroke then
        return
    end
    self.stroke = nil
    self.model:commit(stroke)
    self.dirty = true
    if stroke.tool == "marker" then
        -- Markers sit under pen lines, so redo the layering.
        self:rerender()
    end
    local box = self.stroke_box
    self.stroke_box = nil
    -- The top bar holds the undo and redo icons, and a new stroke
    -- changes their state.
    self:redraw("ui", { x = 0, y = 0, w = self.m.w, h = self.cy })
    if box then
        self:redraw("partial", { x = box.x0, y = self.cy + box.y0, w = box.x1 - box.x0, h = box.y1 - box.y0 })
    end
end

-- Actions ------------------------------------------------------------------

function Canvas:undo()
    if self.model:undo() then
        self.dirty = true
        self:rerender()
        self:redraw()
    end
end

function Canvas:redoStroke()
    if self.model:redo() then
        self.dirty = true
        self:rerender()
        self:redraw()
    end
end

function Canvas:clearAll()
    if self.model:isEmpty() then
        return
    end
    self.model:clear()
    self.dirty = true
    self:rerender()
    self:showToast(_("Cleared. Undo brings it back."))
end

function Canvas:save()
    if not self.dirty then
        return
    end
    self.dirty = false
    local store, note = self.store, self.note
    if self.model:isEmpty() then
        store:removeSketch(note)
        return
    end
    store:writeStrokes(note, self.model:encode())
    -- The PNG is for viewing on a computer: only the drawn area is saved.
    local bx, by, bw, bh = self.model:bounds()
    local margin = S(12)
    bx, by = max(0, bx - margin), max(0, by - margin)
    bw, bh = min(self.m.w - bx, bw + 2 * margin), min(self.ch - by, bh + 2 * margin)
    local crop = Blitbuffer.new(bw, bh, Blitbuffer.TYPE_BBRGB32)
    crop:fill(Blitbuffer.COLOR_WHITE)
    Ink.drawModel(crop, self.model, -bx, -by, 1, true)
    pcall(crop.writePNG, crop, store:path(note, ".png"))
    crop:free()
end

function Canvas:done()
    self:save()
    self:close()
end

function Canvas:onSuspend()
    self:save()
end

function Canvas:onClosing()
    self:save()
end

function Canvas:cleanup()
    if self.buf then
        self.buf:free()
        self.buf = nil
    end
end

return Canvas
