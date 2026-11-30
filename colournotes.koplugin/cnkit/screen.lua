-- Base class for a full-screen app screen.
--
-- A screen draws itself in render(bb) and registers tap targets with
-- hit() while it draws, so the layout and the touch handling always match.
-- An overlay (bottom sheet) and a toast are drawn on top when set.

local base = (...):match("^(.*)[/.][^/.]+$")
local Theme = require(base .. "/theme")
local gfx = require(base .. "/gfx")

local Device = require("device")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local Screen = Device.screen

local AppScreen = InputContainer:extend{
    covers_fullscreen = true,
    dithered = true,
    -- Set to true in screens that draw with the finger.
    wants_pointer = false,
    -- Every Nth whole-screen redraw flashes, to clear ghosting.
    flash_every = 8,
}

function AppScreen:init()
    Theme.apply(Screen.night_mode)
    self.m = Theme.metrics()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    self.hits = {}
    self.redraws = 0
    local range = self.dimen
    local function ges(name)
        return { GestureRange:new{ ges = name, range = range } }
    end
    self.ges_events = {
        Tap = ges("tap"),
        Hold = ges("hold"),
        HoldPan = ges("hold_pan"),
        HoldRelease = ges("hold_release"),
        Swipe = ges("swipe"),
        Touch = ges("touch"),
        Pan = ges("pan"),
        PanRelease = ges("pan_release"),
        Spread = ges("spread"),
        Pinch = ges("pinch"),
    }
    if self.setup then
        self:setup()
    end
end

-- Painting -----------------------------------------------------------------

function AppScreen:paintTo(bb, x, y)
    self.hits = {}
    self:render(bb)
    if self.overlay then
        self.overlay:render(self, bb)
    end
    if self.toast_text then
        self:renderToast(bb)
    end
    -- Night mode inverts the whole panel. Inverting here first makes the
    -- dark palette and the accent colours come out as drawn, which is
    -- what KOReader's own image widget does with pictures.
    if Screen.night_mode then
        bb:invertRect(0, 0, self.dimen.w, self.dimen.h)
    end
end

-- For screens that paint straight onto the screen between repaints.
function AppScreen.fixNight(bb, x, y, w, h)
    if Screen.night_mode then
        bb:invertRect(x, y, w, h)
    end
end

function AppScreen:render(bb)
    gfx.fill(bb, 0, 0, self.dimen.w, self.dimen.h, Theme.c.paper)
end

function AppScreen:renderToast(bb)
    local S = Theme.S
    local w = gfx.measure(self.toast_text, 14, true) + S(32)
    local h = S(40)
    local x = math.floor((self.dimen.w - w) / 2)
    local y = self.dimen.h - h - S(90)
    gfx.rrect(bb, x, y, w, h, math.floor(h / 2), Theme.c.ink)
    gfx.textIn(bb, self.toast_text, x, y, w, h, { size = 14, bold = true, color = Theme.grey.on_ink })
end

-- Registers a tap target. fn runs on tap, hold_fn (optional) on long press.
function AppScreen:hit(x, y, w, h, fn, hold_fn)
    self.hits[#self.hits + 1] = { x = x, y = y, w = w, h = h, fn = fn, hold_fn = hold_fn }
end

function AppScreen:hitAt(pos)
    for i = #self.hits, 1, -1 do
        local t = self.hits[i]
        if pos.x >= t.x and pos.x < t.x + t.w and pos.y >= t.y and pos.y < t.y + t.h then
            return t
        end
    end
end

-- Refreshing ---------------------------------------------------------------

-- Requests a repaint. mode is a KOReader refresh mode. The default is a
-- colour-capable partial refresh with an occasional flash.
function AppScreen:redraw(mode, rect)
    if not mode then
        self.redraws = self.redraws + 1
        mode = (self.redraws % self.flash_every == 0) and "full" or "partial"
    end
    local region = self.dimen
    if rect then
        region = Geom:new{ x = rect.x, y = rect.y, w = rect.w, h = rect.h }
    end
    UIManager:setDirty(self, function()
        return mode, region, true
    end)
end

function AppScreen:onShow()
    self:redraw("full")
    return true
end

-- Navigation ---------------------------------------------------------------

function AppScreen:open()
    UIManager:show(self)
    return self
end

-- Opens another screen above this one.
function AppScreen:push(screen)
    screen.parent = self
    UIManager:show(screen)
    return screen
end

function AppScreen:close()
    if self.closed then
        return
    end
    self.closed = true
    if self.onClosing then
        self:onClosing()
    end
    UIManager:close(self, "partial", nil, true)
    if self.parent and self.parent.onChildClosed then
        self.parent:onChildClosed(self)
    end
end

function AppScreen:onCloseWidget()
    if self.toast_timer then
        UIManager:unschedule(self.toast_timer)
        self.toast_timer = nil
    end
    if self.cleanup then
        self:cleanup()
    end
end

-- Overlay and toast --------------------------------------------------------

function AppScreen:showOverlay(overlay)
    self.overlay = overlay
    self:redraw("ui")
end

function AppScreen:closeOverlay()
    if self.overlay then
        self.overlay = nil
        self:redraw()
    end
end

-- Never name a field or method of a screen `toast` or `modal`: KOReader's
-- UIManager reads those to stack windows and route taps.
function AppScreen:showToast(text, seconds)
    self.toast_text = text
    if self.toast_timer then
        UIManager:unschedule(self.toast_timer)
    end
    self.toast_timer = function()
        self.toast_timer = nil
        self.toast_text = nil
        if not self.closed then
            self:redraw("ui")
        end
    end
    UIManager:scheduleIn(seconds or 2, self.toast_timer)
    self:redraw("ui")
end

-- Gestures -----------------------------------------------------------------

function AppScreen:onTap(_, ges)
    if self.wants_pointer and self.pointer_active then
        self.pointer_active = false
        self:pointerUp(ges.pos)
        return true
    end
    local t = self:hitAt(ges.pos)
    if t then
        if t.fn then
            t.fn(ges)
        end
    elseif self.backgroundTap then
        self:backgroundTap(ges)
    end
    return true
end

function AppScreen:onHold(_, ges)
    if self.wants_pointer and self.pointer_active then
        return true
    end
    local t = self:hitAt(ges.pos)
    if t and t.hold_fn then
        t.hold_fn(ges)
    end
    return true
end

function AppScreen:onSwipe(_, ges)
    if self.wants_pointer and self.pointer_active then
        self.pointer_active = false
        self:pointerUp(ges.pos)
        return true
    end
    if self.overlay then
        self:closeOverlay()
    elseif self.swiped then
        self:swiped(ges.direction, ges)
    end
    return true
end

function AppScreen:onTouch(_, ges)
    if self.wants_pointer and not self.overlay and self:pointerDown(ges.pos) then
        self.pointer_active = true
    end
    return true
end

function AppScreen:onPan(_, ges)
    if self.pointer_active then
        self:pointerMove(ges.pos)
    end
    return true
end

function AppScreen:onHoldPan(_, ges)
    if self.pointer_active then
        self:pointerMove(ges.pos)
    end
    return true
end

function AppScreen:onPanRelease(_, ges)
    if self.pointer_active then
        self.pointer_active = false
        self:pointerUp(ges.pos)
    end
    return true
end

function AppScreen:onHoldRelease(_, ges)
    if self.pointer_active then
        self.pointer_active = false
        self:pointerUp(ges.pos)
    end
    return true
end

-- Two-finger zoom. Screens that zoom override pinched(direction, ges)
-- where direction is "in" for spread and "out" for pinch.
function AppScreen:onSpread(_, ges)
    if self.pinched and not self.overlay then
        self.pointer_active = false
        self:pinched("in", ges)
    end
    return true
end

function AppScreen:onPinch(_, ges)
    if self.pinched and not self.overlay then
        self.pointer_active = false
        self:pinched("out", ges)
    end
    return true
end

-- Screens that draw with the finger override these three.
function AppScreen:pointerDown(pos) return false end
function AppScreen:pointerMove(pos) end
function AppScreen:pointerUp(pos) end

return AppScreen
