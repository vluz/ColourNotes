-- Note storage. Each note is a Markdown file with a short header block,
-- so notes open on a computer without special software. A sketch adds a
-- stroke file (editable) and a PNG (viewable) next to it.

local DataStorage = require("datastorage")
local LuaSettings = require("luasettings")
local fs = require("cnkit/fs")

local Store = {}
Store.__index = Store

Store.DEFAULT_DIR = "/mnt/onboard/Notes"

function Store:new()
    local o = setmetatable({}, self)
    o.settings = LuaSettings:open(DataStorage:getSettingsDir() .. "/colournotes.lua")
    o.dir = o.settings:readSetting("dir") or Store.DEFAULT_DIR
    o.last_colour = o.settings:readSetting("last_colour") or "yellow"
    o.sort = o.settings:readSetting("sort") or "edited"
    fs.mkdirs(o.dir)
    return o
end

function Store:saveSettings()
    self.settings:saveSetting("dir", self.dir)
    self.settings:saveSetting("last_colour", self.last_colour)
    self.settings:saveSetting("sort", self.sort)
    self.settings:flush()
end

function Store:setDir(dir)
    self.dir = dir
    fs.mkdirs(dir)
    self:saveSettings()
end

local function now()
    return os.date("%Y-%m-%d %H:%M:%S")
end

function Store:path(note, suffix)
    return fs.join(self.dir, note.id .. suffix)
end

-- Splits a note file into header fields and body text.
local function parse(id, data)
    local note = { id = id, title = id, colour = "yellow", pinned = false, text = "" }
    local body = data
    local header, rest = data:match("^%-%-%-\r?\n(.-)\r?\n%-%-%-\r?\n?(.*)$")
    if header then
        body = rest
        for line in (header .. "\n"):gmatch("(.-)\r?\n") do
            local key, value = line:match("^([%w_]+):%s*(.*)$")
            if key == "title" then
                note.title = value
            elseif key == "colour" then
                note.colour = value
            elseif key == "created" then
                note.created = value
            elseif key == "modified" then
                note.modified = value
            elseif key == "pinned" then
                note.pinned = value == "true"
            elseif key == "book" then
                note.book = value
            elseif key == "book_path" then
                note.book_path = value
            end
        end
    end
    -- The link to the sketch picture is written by save(), not by the user.
    body = body:gsub("\r?\n?!%[sketch%]%([^)]*%)%s*$", "")
    note.text = (body:gsub("^%s+", ""):gsub("%s+$", ""))
    return note
end

function Store:load(id)
    local data = fs.read(fs.join(self.dir, id .. ".md"))
    if not data then
        return nil
    end
    local note = parse(id, data)
    note.has_sketch = fs.isFile(self:path(note, ".strokes.json"))
    local attr = fs.attr(fs.join(self.dir, id .. ".md"))
    note.created = note.created or ""
    note.modified = note.modified or note.created
    note.stamp = attr and attr.modification or 0
    return note
end

-- Returns all notes: pinned first, then newest first.
function Store:list()
    local _dirs, files = fs.list(self.dir)
    local notes = {}
    for _, name in ipairs(files) do
        if fs.ext(name) == "md" then
            local note = self:load(fs.stem(name))
            if note then
                notes[#notes + 1] = note
            end
        end
    end
    table.sort(notes, Store.comparator(self.sort))
    return notes
end

-- Sort orders: "edited" and "created" put the newest first, "title"
-- is A to Z with untitled notes last, "colour" follows the palette.
-- Pinned notes always come first.
Store.SORTS = { "edited", "created", "title", "colour" }

function Store.comparator(sort)
    local Theme = require("cnkit/theme")
    local function colourIndex(note)
        local a = Theme.accent_by_id[note.colour]
        return a and a.index or 99
    end
    return function(a, b)
        if a.pinned ~= b.pinned then
            return a.pinned
        end
        if sort == "created" and a.created ~= b.created then
            return (a.created or "") > (b.created or "")
        elseif sort == "title" then
            local ta, tb = a.title:lower(), b.title:lower()
            if (ta == "") ~= (tb == "") then
                return tb == ""
            end
            if ta ~= tb then
                return ta < tb
            end
        elseif sort == "colour" and a.colour ~= b.colour then
            return colourIndex(a) < colourIndex(b)
        end
        if a.modified ~= b.modified then
            return a.modified > b.modified
        end
        return a.id > b.id
    end
end

function Store:save(note)
    note.modified = now()
    local out = {
        "---",
        "title: " .. (note.title:gsub("[\r\n]", " ")),
        "colour: " .. note.colour,
        "created: " .. (note.created or note.modified),
        "modified: " .. note.modified,
        "pinned: " .. (note.pinned and "true" or "false"),
    }
    if note.book_path then
        out[#out + 1] = "book: " .. ((note.book or ""):gsub("[\r\n]", " "))
        out[#out + 1] = "book_path: " .. note.book_path
    end
    for _, line in ipairs{
        "---",
        "",
        note.text or "",
    } do
        out[#out + 1] = line
    end
    if note.has_sketch then
        out[#out + 1] = ""
        out[#out + 1] = string.format("![sketch](%s.png)", note.id)
    end
    out[#out + 1] = ""
    return fs.write(self:path(note, ".md"), table.concat(out, "\n"))
end

function Store:create(colour, title)
    local stamp = os.date("%Y%m%d-%H%M%S")
    local id, n = stamp, 1
    while fs.isFile(fs.join(self.dir, id .. ".md")) do
        n = n + 1
        id = stamp .. "-" .. n
    end
    local note = {
        id = id,
        title = title or "",
        colour = colour or self.last_colour,
        created = now(),
        pinned = false,
        text = "",
        has_sketch = false,
    }
    self:save(note)
    return note
end

function Store:delete(note)
    fs.remove(self:path(note, ".md"))
    fs.remove(self:path(note, ".strokes.json"))
    fs.remove(self:path(note, ".png"))
end

function Store:readStrokes(note)
    return fs.read(self:path(note, ".strokes.json"))
end

function Store:writeStrokes(note, data)
    note.has_sketch = true
    fs.write(self:path(note, ".strokes.json"), data)
    return self:save(note)
end

function Store:removeSketch(note)
    note.has_sketch = false
    fs.remove(self:path(note, ".strokes.json"))
    fs.remove(self:path(note, ".png"))
    return self:save(note)
end

return Store
