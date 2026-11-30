--[[--
Colour Notes: a note taker for colour e-ink readers.

A board of coloured note cards. Each note holds typed text, a finger
sketch in nine inks, or both. Notes are plain Markdown files.
--]]--

local Dispatcher = require("dispatcher")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local _ = require("gettext")

-- Plugin modules load here, while the plugin folder is on package.path.
local Board = require("cn/board")
local Store = require("cn/store")

local ColourNotes = WidgetContainer:extend{
    name = "colournotes",
    is_doc_only = false,
}

function ColourNotes:init()
    Dispatcher:registerAction("colournotes_open", {
        category = "none", event = "ColourNotesOpen", title = _("Colour Notes"), general = true,
    })
    self.ui.menu:registerToMainMenu(self)
end

function ColourNotes:addToMainMenu(menu_items)
    menu_items.colournotes = {
        text = _("Colour Notes"),
        sorting_hint = "tools",
        callback = function()
            self:open()
        end,
    }
end

-- When opened from inside a book, the board offers a "This book" filter
-- and links new notes to that book.
function ColourNotes:currentBook()
    local doc = self.ui and self.ui.document
    if not doc or not doc.file then
        return nil
    end
    local props = self.ui.doc_props
    local title = props and props.display_title
    if not title or title == "" then
        title = doc.file:match("([^/]+)%.[^./]+$") or doc.file
    end
    return { path = doc.file, title = title }
end

function ColourNotes:open()
    Board:new{ store = Store:new(), book = self:currentBook() }:open()
end

function ColourNotes:onColourNotesOpen()
    self:open()
    return true
end

return ColourNotes
