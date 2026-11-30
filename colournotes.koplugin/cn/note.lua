-- One note: a coloured header, typed text and an optional sketch.

local AppScreen = require("cnkit/screen")
local Icons = require("cnkit/icons")
local Theme = require("cnkit/theme")
local gfx = require("cnkit/gfx")
local ui = require("cnkit/ui")
local dates = require("cnkit/dates")
local Canvas = require("cn/canvas")
local Doc = require("cn/doc")
local Ink = require("cn/ink")
local Strokes = require("cn/strokes")

local ConfirmBox = require("ui/widget/confirmbox")
local InputDialog = require("ui/widget/inputdialog")
local UIManager = require("ui/uimanager")
local _ = require("gettext")

local floor = math.floor
local S = Theme.S

local NoteScreen = AppScreen:extend{}

function NoteScreen:setup()
    self:loadSketch()
end

function NoteScreen:loadSketch()
    self.model = nil
    if self.note.has_sketch then
        self.model = Strokes.decode(self.store:readStrokes(self.note))
    end
end

function NoteScreen:titleText()
    if self.note.title ~= "" then
        return self.note.title
    end
    return _("Untitled")
end

-- Painting -----------------------------------------------------------------

function NoteScreen:render(bb)
    local m = self.m
    local note = self.note
    local accent = Theme.accent(note.colour)
    gfx.fill(bb, 0, 0, m.w, m.h, Theme.c.paper)

    local y = ui.appBar(self, bb, {
        title = self:titleText(),
        fill = accent.tint,
        stripe = false,
        back = function() self:close() end,
        on_title = function() self:editTitle() end,
        actions = {
            { icon = "pin", on = note.pinned, fn = function() self:togglePin() end },
            { icon = "palette", fn = function() self:colourSheet() end },
            { icon = "trash", fn = function() self:confirmDelete() end },
        },
    })
    gfx.fill(bb, 0, y - S(1), m.w, S(5), accent.solid)
    y = y + S(4)

    local done, total = Doc.progress(note.text)
    y = self:renderInfoRow(bb, y, accent, done, total)
    if note.book and note.book ~= "" then
        local x = m.pad + S(4)
        Icons.draw(bb, "book", x + S(9), y + S(10), S(18), Theme.c.text2, Theme.c.paper)
        gfx.text(bb, note.book, x + S(26), y, { size = 12, bold = true, color = Theme.grey.text2,
            max_width = m.w - 2 * m.pad - S(30) })
        y = y + S(30)
    end

    local has_text = note.text ~= ""
    local has_sketch = self.model ~= nil and not self.model:isEmpty()
    local bottom = m.h - m.pad
    local button_h = S(46)

    local buttons = {}
    if total > 0 then
        buttons[#buttons + 1] = { _("Add item"), "plus", function() self:addItems() end }
    end
    if not has_sketch then
        buttons[#buttons + 1] = { _("Sketch"), "sketch", function() self:openCanvas() end }
    elseif not has_text then
        buttons[#buttons + 1] = { _("Add text"), "text", function() self:editText() end }
    end
    local buttons_h = #buttons > 0 and (button_h + m.pad) or 0

    -- Split the page between text and sketch.
    local text_h, sketch_h
    local avail = bottom - y - buttons_h
    if has_sketch and has_text then
        text_h = floor(avail * 0.45)
        sketch_h = avail - text_h - m.pad
    elseif has_sketch then
        sketch_h, text_h = avail, 0
    else
        text_h, sketch_h = avail, 0
    end

    if text_h > 0 then
        if has_text then
            self:renderBlocks(bb, y, text_h, accent)
        else
            gfx.text(bb, _("Tap here to write"), m.pad + S(4), y + S(6), { size = 16, color = Theme.grey.faint })
            self:hit(0, y, m.w, text_h, function() self:editText() end)
        end
        y = y + text_h + m.pad
    end

    if sketch_h > 0 then
        gfx.rrectStroke(bb, m.pad, y, m.w - 2 * m.pad, sketch_h, m.radius, S(2), accent.solid, Theme.c.paper)
        Ink.drawFitted(bb, self.model, m.pad + S(8), y + S(8), m.w - 2 * m.pad - S(16), sketch_h - S(16), true)
        self:hit(m.pad, y, m.w - 2 * m.pad, sketch_h, function() self:openCanvas() end)
    end

    if #buttons > 0 then
        local gap = m.gap
        local bw = floor((m.w - 2 * m.pad - (#buttons - 1) * gap) / #buttons)
        for i, b in ipairs(buttons) do
            ui.button(self, bb, m.pad + (i - 1) * (bw + gap), bottom - button_h, bw, button_h, b[1],
                { icon = b[2] }, b[3])
        end
    end
end

-- Date line, and for checklists a progress bar with a "clear ticked" link.
function NoteScreen:renderInfoRow(bb, y, accent, done, total)
    local m = self.m
    local x = m.pad + S(4)
    local row_h = S(38)
    local label = _("Edited") .. " " .. dates.friendly(self.note.modified)
    local lw = gfx.text(bb, label, x, y + S(8), { size = 12, color = Theme.grey.text2 })
    if total > 0 then
        local bar_x = x + lw + S(18)
        local count = string.format("%d / %d", done, total)
        local cw = gfx.measure(count, 12, true)
        local right = m.w - m.pad - S(4)
        local clear_w = 0
        if done > 0 then
            local clear = _("Clear ticked")
            clear_w = gfx.measure(clear, 12, true) + S(16)
            gfx.text(bb, clear, right - clear_w + S(16), y + S(8), { size = 12, bold = true })
            self:hit(right - clear_w, y, clear_w + m.pad, row_h, function() self:clearTicked() end)
        end
        local bar_w = right - clear_w - cw - S(12) - bar_x
        if bar_w > S(40) then
            local bar_y = y + S(14)
            local bar_h = S(8)
            gfx.rrect(bb, bar_x, bar_y, bar_w, bar_h, floor(bar_h / 2), Theme.c.surface)
            local fw = floor(bar_w * done / total)
            if fw >= bar_h then
                gfx.rrect(bb, bar_x, bar_y, fw, bar_h, floor(bar_h / 2), accent.solid)
            end
            gfx.text(bb, count, bar_x + bar_w + S(8), y + S(8), { size = 12, bold = true })
        end
    end
    return y + row_h
end

-- Draws the note text as paragraphs and checklist items.
function NoteScreen:renderBlocks(bb, top, height, accent)
    local m = self.m
    local x, w = m.pad + S(4), m.w - 2 * m.pad - S(8)
    local y, bottom = top, top + height
    local box = S(26)
    local blocks = Doc.parse(self.note.text)
    for i, block in ipairs(blocks) do
        local room = bottom - y
        if room < S(30) then
            gfx.text(bb, _("More below. Tap to see all."), x, bottom - S(24), { size = 12, color = Theme.grey.faint })
            break
        end
        local block_top = y
        if block.kind == "check" then
            local tx = x + box + S(14)
            local fg = block.done and Theme.c.text2 or Theme.c.ink
            local text = block.text ~= "" and block.text or " "
            local th = gfx.textblock(bb, text, tx, y + S(2), w - box - S(14), room, { size = 16, fg = fg })
            if block.done then
                gfx.rrect(bb, x, y + S(4), box, box, S(6), accent.solid)
                Icons.draw(bb, "check", x + floor(box / 2), y + S(4) + floor(box / 2), S(18), Theme.c.white, accent.solid)
            else
                gfx.rrectStroke(bb, x, y + S(4), box, box, S(6), S(2), accent.solid, Theme.c.paper)
            end
            local item_h = math.max(box + S(6), th + S(4))
            local line = block.line
            self:hit(0, block_top, x + box + S(14), item_h, function() self:toggleItem(line) end)
            self:hit(x + box + S(14), block_top, m.w, item_h, function() self:editText() end)
            y = y + item_h + S(8)
        else
            local th = gfx.textblock(bb, block.text, x, y, w, room, { size = 16 })
            self:hit(0, block_top, m.w, th, function() self:editText() end)
            y = y + th + S(12)
        end
        if i == #blocks and y < bottom then
            self:hit(0, y, m.w, bottom - y, function() self:editText() end)
        end
    end
end

-- Actions ------------------------------------------------------------------

function NoteScreen:saveNote()
    self.store:save(self.note)
    self.changed = true
end

function NoteScreen:editText()
    local dialog
    dialog = InputDialog:new{
        title = self:titleText(),
        input = self.note.text,
        fullscreen = true,
        condensed = true,
        allow_newline = true,
        cursor_at_end = true,
        add_nav_bar = true,
        save_callback = function(content)
            self.note.text = content or ""
            self:saveNote()
            return true, _("Note saved")
        end,
        close_callback = function()
            self:redraw("full")
        end,
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

function NoteScreen:editTitle()
    local dialog
    dialog = InputDialog:new{
        title = _("Note title"),
        input = self.note.title,
        buttons = { {
            {
                text = _("Cancel"),
                id = "close",
                callback = function()
                    UIManager:close(dialog)
                end,
            },
            {
                text = _("Save"),
                is_enter_default = true,
                callback = function()
                    self.note.title = dialog:getInputText()
                    UIManager:close(dialog)
                    self:saveNote()
                    self:redraw("full")
                end,
            },
        } },
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

function NoteScreen:toggleItem(line)
    self.note.text = Doc.toggle(self.note.text, line)
    self:saveNote()
    self:redraw()
end

function NoteScreen:clearTicked()
    self.note.text = Doc.clearDone(self.note.text)
    self:saveNote()
    self:redraw()
end

-- Asks for checklist items one after another. The keyboard stays open
-- until Done is pressed.
function NoteScreen:addItems()
    local dialog
    dialog = InputDialog:new{
        title = _("New item"),
        input = "",
        input_hint = _("Type an item, then Add"),
        buttons = { {
            {
                text = _("Done"),
                id = "close",
                callback = function()
                    UIManager:close(dialog)
                    self:redraw("full")
                end,
            },
            {
                text = _("Add"),
                is_enter_default = true,
                callback = function()
                    local item = dialog:getInputText()
                    if item:match("%S") then
                        self.note.text = Doc.addItem(self.note.text, item)
                        self:saveNote()
                    end
                    dialog:setInputText("")
                end,
            },
        } },
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

function NoteScreen:togglePin()
    self.note.pinned = not self.note.pinned
    self:saveNote()
    self:redraw("ui", { x = 0, y = 0, w = self.m.w, h = self.m.bar_h })
end

function NoteScreen:colourSheet()
    self:showOverlay(ui.sheet{
        title = _("Note colour"),
        height = S(76),
        draw = function(_sheet, screen, bb, x, y, w)
            ui.colourRow(screen, bb, x, y, w, self.note.colour, function(id)
                self.note.colour = id
                self.store.last_colour = id
                self.store:saveSettings()
                self:saveNote()
                self.overlay = nil
                self:redraw()
            end)
        end,
    })
end

function NoteScreen:confirmDelete()
    UIManager:show(ConfirmBox:new{
        text = _("Delete this note? This cannot be undone."),
        ok_text = _("Delete"),
        ok_callback = function()
            self.store:delete(self.note)
            self.changed = true
            self.deleted = true
            self:close()
        end,
    })
end

function NoteScreen:openCanvas()
    self:push(Canvas:new{ store = self.store, note = self.note, model = self.model })
end

function NoteScreen:onChildClosed()
    self.changed = true
    self:loadSketch()
    self:redraw("full")
end

-- A new note with nothing in it is not worth keeping.
function NoteScreen:onClosing()
    local note = self.note
    if not self.deleted and self.is_new and note.title == "" and note.text == "" and not note.has_sketch then
        self.store:delete(note)
        self.changed = true
    end
end

return NoteScreen
