-- The sketch model: a list of strokes with undo and redo. Pure Lua, no
-- drawing here.
--
-- A stroke is { tool = "pen" | "marker", colour = <ink id>, width = <px>,
-- points = { x1, y1, x2, y2, ... } } in the pixel space of the canvas it
-- was drawn on (w by h).

local json = require("cnkit/json")

local Strokes = {}
Strokes.__index = Strokes

function Strokes:new(w, h)
    return setmetatable({ w = w, h = h, paper = "plain", strokes = {}, undo_stack = {}, redo_stack = {} }, self)
end

function Strokes:isEmpty()
    return #self.strokes == 0
end

-- Starts a stroke and returns it. Points are added with addPoint.
function Strokes:begin(tool, colour, width, x, y)
    local stroke = { tool = tool, colour = colour, width = width, points = { x, y } }
    return stroke
end

-- Adds a point unless it is too close to the previous one.
-- Returns true when the point was kept.
function Strokes.addPoint(stroke, x, y)
    local p = stroke.points
    local n = #p
    local dx, dy = x - p[n - 1], y - p[n]
    if dx * dx + dy * dy < 9 then
        return false
    end
    p[n + 1], p[n + 2] = x, y
    return true
end

function Strokes:commit(stroke)
    self.strokes[#self.strokes + 1] = stroke
    self.undo_stack[#self.undo_stack + 1] = { kind = "add", stroke = stroke }
    self.redo_stack = {}
end

local function distToSegment(px, py, x0, y0, x1, y1)
    local dx, dy = x1 - x0, y1 - y0
    local len2 = dx * dx + dy * dy
    local t = 0
    if len2 > 0 then
        t = ((px - x0) * dx + (py - y0) * dy) / len2
        if t < 0 then t = 0 elseif t > 1 then t = 1 end
    end
    local cx, cy = x0 + t * dx, y0 + t * dy
    return math.sqrt((px - cx) ^ 2 + (py - cy) ^ 2)
end

local function hits(stroke, x, y, radius)
    local p = stroke.points
    local reach = radius + stroke.width / 2
    if #p == 2 then
        return distToSegment(x, y, p[1], p[2], p[1], p[2]) <= reach
    end
    for i = 1, #p - 3, 2 do
        if distToSegment(x, y, p[i], p[i + 1], p[i + 2], p[i + 3]) <= reach then
            return true
        end
    end
    return false
end

-- Removes every stroke that passes within radius of the point.
-- Returns the number removed.
function Strokes:eraseAt(x, y, radius)
    local removed = {}
    local kept = {}
    for index, stroke in ipairs(self.strokes) do
        if hits(stroke, x, y, radius) then
            removed[#removed + 1] = { index = index, stroke = stroke }
        else
            kept[#kept + 1] = stroke
        end
    end
    if #removed == 0 then
        return 0
    end
    self.strokes = kept
    self.undo_stack[#self.undo_stack + 1] = { kind = "erase", removed = removed }
    self.redo_stack = {}
    return #removed
end

function Strokes:clear()
    if #self.strokes == 0 then
        return
    end
    local removed = {}
    for index, stroke in ipairs(self.strokes) do
        removed[#removed + 1] = { index = index, stroke = stroke }
    end
    self.strokes = {}
    self.undo_stack[#self.undo_stack + 1] = { kind = "erase", removed = removed }
    self.redo_stack = {}
end

function Strokes:canUndo() return #self.undo_stack > 0 end
function Strokes:canRedo() return #self.redo_stack > 0 end

function Strokes:undo()
    local op = table.remove(self.undo_stack)
    if not op then
        return false
    end
    if op.kind == "add" then
        for i = #self.strokes, 1, -1 do
            if self.strokes[i] == op.stroke then
                table.remove(self.strokes, i)
                break
            end
        end
    else
        for _, r in ipairs(op.removed) do
            table.insert(self.strokes, math.min(r.index, #self.strokes + 1), r.stroke)
        end
    end
    self.redo_stack[#self.redo_stack + 1] = op
    return true
end

function Strokes:redo()
    local op = table.remove(self.redo_stack)
    if not op then
        return false
    end
    if op.kind == "add" then
        self.strokes[#self.strokes + 1] = op.stroke
    else
        local gone = {}
        for _, r in ipairs(op.removed) do
            gone[r.stroke] = true
        end
        local kept = {}
        for _, stroke in ipairs(self.strokes) do
            if not gone[stroke] then
                kept[#kept + 1] = stroke
            end
        end
        self.strokes = kept
    end
    self.undo_stack[#self.undo_stack + 1] = op
    return true
end

-- Bounding box of all strokes: x, y, w, h, or nil when empty.
function Strokes:bounds()
    local x0, y0, x1, y1
    for _, stroke in ipairs(self.strokes) do
        local p = stroke.points
        local half = stroke.width / 2 + 1
        for i = 1, #p, 2 do
            local x, y = p[i], p[i + 1]
            if not x0 or x - half < x0 then x0 = x - half end
            if not y0 or y - half < y0 then y0 = y - half end
            if not x1 or x + half > x1 then x1 = x + half end
            if not y1 or y + half > y1 then y1 = y + half end
        end
    end
    if not x0 then
        return nil
    end
    return math.floor(x0), math.floor(y0), math.ceil(x1 - x0), math.ceil(y1 - y0)
end

function Strokes:encode()
    return json.encode({ version = 1, w = self.w, h = self.h, paper = self.paper, strokes = self.strokes })
end

-- Returns a model, or nil when the data cannot be read.
function Strokes.decode(data)
    local t = data and json.decode(data)
    if type(t) ~= "table" or type(t.strokes) ~= "table" then
        return nil
    end
    local model = Strokes:new(t.w or 1072, t.h or 1200)
    model.paper = t.paper or "plain"
    for _, s in ipairs(t.strokes) do
        if type(s.points) == "table" and #s.points >= 2 then
            model.strokes[#model.strokes + 1] = {
                tool = s.tool or "pen",
                colour = s.colour or "black",
                width = s.width or 4,
                points = s.points,
            }
        end
    end
    return model
end

return Strokes
