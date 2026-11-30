-- Home screen: a board of coloured note cards, filtered by colour.

local AppScreen = require("cnkit/screen")
local Icons = require("cnkit/icons")
local Theme = require("cnkit/theme")
local gfx = require("cnkit/gfx")
local ui = require("cnkit/ui")
local dates = require("cnkit/dates")
local Doc = require("cn/doc")
local Ink = require("cn/ink")
local ConfirmBox = require("ui/widget/confirmbox")
local InputDialog = require("ui/widget/inputdialog")
local UIManager = require("ui/uimanager")
local NoteScreen = require("cn/note")
local Strokes = require("cn/strokes")
local _ = require("gettext")

local floor, ceil = math.floor, math.ceil
local S = Theme.S

local COLS, ROWS = 2, 3

local Board = AppScreen:extend{}

function Board:setup()
    self.page = 1
    self.filter = self.book and "book" or "all"
    self.models = {}
    self:reload()
end

function Board:reload()
    self.notes = self.store:list()
    self.models = {}
    self:applyFilter()
end

function Board:matches(note)
    if self.filter == "book" then
        if note.book_path ~= self.book.path then
            return false
        end
    elseif self.filter ~= "all" and note.colour ~= self.filter then
        return false
    end
    if self.query then
        local q = self.query:lower()
        return note.title:lower():find(q, 1, true) ~= nil or note.text:lower():find(q, 1, true) ~= nil
    end
    return true
end

function Board:applyFilter()
    local items = {}
    for _i, note in ipairs(self.notes) do
        if self:matches(note) then
            items[#items + 1] = note
        end
    end
    self.items = items
    if self.page > self:pages() then
        self.page = self:pages()
    end
end

function Board:subtitle(n)
    if self.book and self.filter == "book" then
        return self.book.title
    end
    if n > 0 then
        return string.format(n == 1 and _("%d note") or _("%d notes"), n)
    end
end

local SORT_NAMES = {
    edited = "Last edited", created = "Newest first", title = "By title", colour = "By colour",
}

function Board:nextSort()
    local sorts = self.store.SORTS
    local index = 1
    for i, id in ipairs(sorts) do
        if id == self.store.sort then
            index = i
        end
    end
    self.store.sort = sorts[index % #sorts + 1]
    self.store:saveSettings()
    self:reload()
    self:showToast(_(SORT_NAMES[self.store.sort]))
end

function Board:pages()
    return math.max(1, ceil(#self.items / (COLS * ROWS)))
end

-- Sketch models are loaded on first use and kept while the board is open.
function Board:modelOf(note)
    if not note.has_sketch then
        return nil
    end
    local cached = self.models[note.id]
    if cached == nil then
        cached = Strokes.decode(self.store:readStrokes(note)) or false
        self.models[note.id] = cached
    end
    return cached or nil
end

-- Painting -----------------------------------------------------------------

-- Card body text: checklist items as one line each with a small box,
-- paragraphs wrapped. Returns the height used.
function Board:cardText(bb, note, x, y, w, max_h, accent)
    local line_h = floor(1.3 * Theme.font(12).size + 0.5)
    local top, bottom = y, y + max_h
    local box = S(13)
    for _i, block in ipairs(Doc.parse(note.text)) do
        if bottom - y < line_h then
            break
        end
        if block.kind == "check" then
            local by = y + floor((line_h - box) / 2)
            if block.done then
                gfx.rrect(bb, x, by, box, box, S(3), accent.solid)
            else
                gfx.rrectStroke(bb, x, by, box, box, S(3), S(2), Theme.c.ink, accent.tint)
            end
            gfx.text(bb, block.text, x + box + S(7), y, {
                size = 12, max_width = w - box - S(7),
                color = block.done and Theme.grey.text2 or Theme.grey.ink,
            })
            y = y + line_h
        else
            y = y + gfx.textblock(bb, block.text, x, y, w, bottom - y, { size = 12, bg = accent.tint }) + S(2)
        end
    end
    return y - top
end

function Board:card(bb, note, x, y, w, h)
    local m = self.m
    local accent = Theme.accent(note.colour)
    local pad = S(12)
    gfx.card(bb, x, y, w, h, m.radius, accent.tint, S(3))
    gfx.rrect(bb, x, y, w, S(10), m.radius, accent.solid)
    gfx.fill(bb, x, y + S(5), w, S(5), accent.solid)

    local ty = y + S(18)
    local title = note.title ~= "" and note.title or _("Untitled")
    local title_w = w - 2 * pad - (note.pinned and S(24) or 0)
    local _tw, th = gfx.text(bb, title, x + pad, ty, { size = 15, bold = true, max_width = title_w })
    if note.pinned then
        Icons.draw(bb, "pin", x + w - pad - S(8), ty + floor(th / 2), S(16), Theme.c.ink, accent.tint)
    end
    ty = ty + th + S(4)

    local date_h = S(24)
    local body_h = y + h - date_h - ty - S(4)
    local model = self:modelOf(note)
    local has_text = note.text ~= ""
    local line_h = floor(1.3 * Theme.font(12).size + 0.5)
    if model and not model:isEmpty() then
        local text_h = 0
        if has_text then
            text_h = self:cardText(bb, note, x + pad, ty, w - 2 * pad, line_h * 2, accent) + S(6)
        end
        local sy, sh = ty + text_h, body_h - text_h
        gfx.rrect(bb, x + pad, sy, w - 2 * pad, sh, S(6), Theme.c.paper)
        Ink.drawFitted(bb, model, x + pad + S(4), sy + S(4), w - 2 * pad - S(8), sh - S(8), true)
    elseif has_text then
        self:cardText(bb, note, x + pad, ty, w - 2 * pad, body_h, accent)
    end

    local date_y = y + h - date_h - S(2)
    local dw = gfx.text(bb, dates.friendly(note.modified), x + pad, date_y, { size = 11, color = Theme.grey.text2 })
    local done, total = Doc.progress(note.text)
    if total > 0 then
        -- A small progress bar for checklists, next to the date.
        local count = string.format("%d/%d", done, total)
        local cw = gfx.measure(count, 11, true)
        gfx.text(bb, count, x + w - pad - cw, date_y, { size = 11, bold = true })
        local bx = x + pad + dw + S(10)
        local bw = x + w - pad - cw - S(8) - bx
        if bw > S(24) then
            local bh = S(6)
            local by = date_y + S(7)
            gfx.rrect(bb, bx, by, bw, bh, floor(bh / 2), Theme.c.paper)
            local fw = floor(bw * done / total)
            if fw >= bh then
                gfx.rrect(bb, bx, by, fw, bh, floor(bh / 2), accent.solid)
            end
        end
    end

    self:hit(x, y, w, h, function()
        self:openNote(note, false)
    end, function()
        self:cardMenu(note)
    end)
end

function Board:render(bb)
    local m = self.m
    gfx.fill(bb, 0, 0, m.w, m.h, Theme.c.paper)

    local n = #self.notes
    local y = ui.appBar(self, bb, {
        title = _("Notes"),
        subtitle = self:subtitle(n),
        back = function() self:close() end,
        actions = {
            { icon = "search", on = self.query ~= nil, fn = function() self:search() end },
            { icon = "more", fn = function() self:menu() end },
        },
    })

    local chips = { { id = "all", label = _("All") } }
    if self.book then
        chips[#chips + 1] = { id = "book", label = _("This book") }
    end
    for _i, a in ipairs(Theme.accents) do
        chips[#chips + 1] = { id = a.id, dot = a.solid }
    end
    y = y + m.gap + S(4)
    ui.chips(self, bb, m.pad, y, m.w - 2 * m.pad, chips, self.filter, function(id)
        self.filter = id
        self.page = 1
        self:applyFilter()
        self:redraw()
    end)
    y = y + m.chip_h + m.gap + S(4)

    if self.query then
        -- Search banner: tap the text to search again, the cross to stop.
        local h = S(40)
        local label = string.format(_("Search: %s"), self.query)
        gfx.rrect(bb, m.pad, y, m.w - 2 * m.pad, h, floor(h / 2), Theme.c.surface)
        Icons.draw(bb, "search", m.pad + S(22), y + floor(h / 2), S(18), Theme.c.ink, Theme.c.surface)
        gfx.textIn(bb, label, m.pad + S(42), y, m.w - 2 * m.pad - S(100), h, { size = 14, bold = true, align = "left" })
        Icons.draw(bb, "close", m.w - m.pad - S(22), y + floor(h / 2), S(14), Theme.c.ink, Theme.c.surface)
        self:hit(m.pad, y, m.w - 2 * m.pad - S(50), h, function() self:search() end)
        self:hit(m.w - m.pad - S(50), y - S(6), S(50) + m.pad, h + S(12), function()
            self.query = nil
            self.page = 1
            self:applyFilter()
            self:redraw()
        end)
        y = y + h + m.gap
    end

    if #self.items == 0 then
        if n == 0 then
            ui.empty(bb, 0, y, m.w, m.h - y - S(80), "edit", _("No notes yet"),
                _("Tap the plus button to write a note, start a checklist or draw a sketch."))
        elseif self.query then
            ui.empty(bb, 0, y, m.w, m.h - y - S(80), "search", _("Nothing found"), nil)
        elseif self.filter == "book" then
            ui.empty(bb, 0, y, m.w, m.h - y - S(80), "book", _("No notes for this book yet"),
                _("Notes you add here are linked to the book you are reading."))
        else
            ui.empty(bb, 0, y, m.w, m.h - y - S(80), "palette", _("No notes in this colour"), nil)
        end
    else
        local pager_h = S(40)
        local area_h = m.h - y - pager_h - S(14)
        local card_w = floor((m.w - (COLS + 1) * m.pad) / COLS)
        local card_h = floor((area_h - ROWS * m.pad) / ROWS)
        local first = (self.page - 1) * COLS * ROWS
        for i = 1, COLS * ROWS do
            local note = self.items[first + i]
            if not note then
                break
            end
            local col = (i - 1) % COLS
            local row = floor((i - 1) / COLS)
            self:card(bb, note, m.pad + col * (card_w + m.pad), y + row * (card_h + m.pad), card_w, card_h)
        end
        ui.pager(self, bb, m.h - pager_h - S(8), self.page, self:pages(),
            function() self:turn(-1) end, function() self:turn(1) end)
    end

    local accent = Theme.accent_by_id[self.filter]
    local fab_colour = accent and accent.solid or Theme.c.ink
    ui.fab(self, bb, "plus", fab_colour, function() self:newSheet() end)
end

-- Actions ------------------------------------------------------------------

function Board:turn(delta)
    local page = self.page + delta
    if page < 1 or page > self:pages() then
        return
    end
    self.page = page
    self:redraw()
end

function Board:swiped(direction)
    if direction == "west" then
        self:turn(1)
    elseif direction == "east" then
        self:turn(-1)
    end
end

function Board:openNote(note, is_new, start)
    local screen = NoteScreen:new{ store = self.store, note = note, is_new = is_new }
    self:push(screen)
    if start == "text" then
        screen:editText()
    elseif start == "checklist" then
        screen:addItems()
    elseif start == "sketch" then
        screen:openCanvas()
    end
end

function Board:search()
    local dialog
    dialog = InputDialog:new{
        title = _("Search notes"),
        input = self.query or "",
        input_hint = _("Words in the title or text"),
        buttons = { {
            {
                text = _("Cancel"),
                id = "close",
                callback = function()
                    UIManager:close(dialog)
                end,
            },
            {
                text = _("Search"),
                is_enter_default = true,
                callback = function()
                    local q = dialog:getInputText():gsub("^%s+", ""):gsub("%s+$", "")
                    UIManager:close(dialog)
                    self.query = q ~= "" and q or nil
                    self.page = 1
                    self:applyFilter()
                    self:redraw("full")
                end,
            },
        } },
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

function Board:newNote(start)
    local colour = Theme.accent_by_id[self.filter] and self.filter or self.store.last_colour
    local note = self.store:create(colour, "")
    if self.book and self.filter == "book" then
        note.book, note.book_path = self.book.title, self.book.path
        self.store:save(note)
    end
    self:openNote(note, true, start)
end

function Board:newSheet()
    self:showOverlay(ui.sheet{
        title = _("New note"),
        rows = {
            { icon = "text", text = _("Text note"), sub = _("Type with the on-screen keyboard"),
              fn = function() self:newNote("text") end },
            { icon = "checklist", text = _("Checklist"), sub = _("Items to tick off"),
              fn = function() self:newNote("checklist") end },
            { icon = "sketch", text = _("Sketch"), sub = _("Draw with a finger, in colour"),
              fn = function() self:newNote("sketch") end },
        },
    })
end

-- Long press on a card: colour, pin, delete.
function Board:cardMenu(note)
    self:showOverlay(ui.sheet{
        title = note.title ~= "" and note.title or _("Untitled"),
        header_h = S(76),
        header = function(_sheet, screen, bb, x, y, w)
            ui.colourRow(screen, bb, x, y, w, note.colour, function(id)
                note.colour = id
                self.store:save(note)
                self:reload()
                screen:closeOverlay()
            end)
        end,
        rows = {
            { icon = "pin", text = note.pinned and _("Unpin") or _("Pin to the top"), fn = function()
                note.pinned = not note.pinned
                self.store:save(note)
                self:reload()
            end },
            { icon = "trash", text = _("Delete"), fn = function()
                UIManager:show(ConfirmBox:new{
                    text = _("Delete this note? This cannot be undone."),
                    ok_text = _("Delete"),
                    ok_callback = function()
                        self.store:delete(note)
                        self:reload()
                        self:redraw("full")
                    end,
                })
            end },
        },
    })
end

function Board:chooseFolder()
    local ok, DownloadMgr = pcall(require, "ui/downloadmgr")
    if not ok then
        self:showToast(_("Folder chooser not available"))
        return
    end
    DownloadMgr:new{
        onConfirm = function(path)
            self.store:setDir(path)
            self.page = 1
            self:reload()
            self:redraw("full")
        end,
    }:chooseDir(self.store.dir)
end

function Board:menu()
    self:showOverlay(ui.sheet{
        title = _("Notes"),
        rows = {
            { icon = "folder", text = _("Notes folder"), sub = self.store.dir, fn = function() self:chooseFolder() end },
            { icon = "sort", text = _("Order"), sub = _(SORT_NAMES[self.store.sort] or "Last edited"),
              fn = function() self:nextSort() end },
        },
    })
end

function Board:onChildClosed(child)
    if child.changed then
        self:reload()
    end
    self:redraw("full")
end

function Board:onClosing()
    self.store:saveSettings()
end

return Board
