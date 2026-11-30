-- Per-pixel work on 24-bit and 32-bit Blitbuffers: colour tuning and
-- colour analysis. Works on the raw bytes for speed.

local base = (...):match("^(.*)[/.][^/.]+$")
local Theme = require(base .. "/theme")

local Blitbuffer = require("ffi/blitbuffer")
local ffi = require("ffi")
local bit = require("bit")

local floor, max, min = math.floor, math.max, math.min
local rshift = bit.rshift

local pixels = {}

-- Returns data pointer, bytes per row, bytes per pixel, width, height,
-- or nil when the buffer is not 24-bit or 32-bit colour.
local function raw(bb)
    local t = bb:getType()
    local bpp
    if t == Blitbuffer.TYPE_BBRGB24 then
        bpp = 3
    elseif t == Blitbuffer.TYPE_BBRGB32 then
        bpp = 4
    else
        return nil
    end
    return ffi.cast("uint8_t*", bb.data), tonumber(bb.stride), bpp, bb:getWidth(), bb:getHeight()
end

pixels.raw = raw

-- Tuning -------------------------------------------------------------------

-- Adjusts a buffer in place.
--   saturation: 0 is grey, 1 leaves colours alone, 2 is the maximum.
--   contrast:   1 leaves it alone.
--   brightness: added to every channel, -255 to 255.
-- Returns false when the buffer type is not supported.
function pixels.tune(bb, saturation, contrast, brightness)
    local data, stride, bpp, w, h = raw(bb)
    if not data then
        return false
    end
    saturation = saturation or 1
    contrast = contrast or 1
    brightness = brightness or 0
    if saturation == 1 and contrast == 1 and brightness == 0 then
        return true
    end

    if contrast ~= 1 or brightness ~= 0 then
        local lut = ffi.new("uint8_t[256]")
        for i = 0, 255 do
            local v = (i - 128) * contrast + 128 + brightness
            lut[i] = max(0, min(255, floor(v + 0.5)))
        end
        for y = 0, h - 1 do
            local p = data + y * stride
            for _ = 0, w - 1 do
                p[0], p[1], p[2] = lut[p[0]], lut[p[1]], lut[p[2]]
                p = p + bpp
            end
        end
    end

    if saturation ~= 1 then
        -- KOReader's own saturation code runs in C on the device, which is
        -- several times faster than a Lua loop (91 ms for a full screen).
        if bb.adjustSaturation then
            bb:adjustSaturation(saturation)
        else
            local s = floor(saturation * 256 + 0.5)
            for y = 0, h - 1 do
                local p = data + y * stride
                for _ = 0, w - 1 do
                    local r, g, b = p[0], p[1], p[2]
                    local grey = rshift(r * 77 + g * 150 + b * 29, 8)
                    r = grey + floor((r - grey) * s / 256)
                    g = grey + floor((g - grey) * s / 256)
                    b = grey + floor((b - grey) * s / 256)
                    p[0] = r < 0 and 0 or (r > 255 and 255 or r)
                    p[1] = g < 0 and 0 or (g > 255 and 255 or g)
                    p[2] = b < 0 and 0 or (b > 255 and 255 or b)
                    p = p + bpp
                end
            end
        end
    end
    return true
end

-- Analysis -----------------------------------------------------------------

-- Hue in degrees (0 to 360), saturation and value (0 to 1).
function pixels.hsv(r, g, b)
    local mx, mn = max(r, g, b), min(r, g, b)
    local d = mx - mn
    local hue = 0
    if d > 0 then
        if mx == r then
            hue = ((g - b) / d) % 6
        elseif mx == g then
            hue = (b - r) / d + 2
        else
            hue = (r - g) / d + 4
        end
        hue = hue * 60
    end
    return hue, (mx == 0) and 0 or d / mx, mx / 255
end

-- Upper hue limit of each accent, walking round the colour wheel.
local hue_ranges = {
    { 15, "red" }, { 42, "orange" }, { 70, "yellow" }, { 165, "green" },
    { 200, "teal" }, { 255, "blue" }, { 290, "purple" }, { 345, "pink" }, { 360, "red" },
}

function pixels.hueBucket(hue)
    for _, range in ipairs(hue_ranges) do
        if hue < range[1] then
            return range[2]
        end
    end
    return "red"
end

-- Samples a buffer and returns:
--   bucket:  the accent id of its dominant colour, or "mono" when it has
--            too little colour to tell.
--   palette: up to `count` distinct { r, g, b } colours, most common first.
function pixels.analyse(bb, count)
    count = count or 5
    local data, stride, bpp, w, h = raw(bb)
    if not data then
        return { bucket = "mono", palette = {} }
    end
    local step = max(1, floor(math.sqrt(w * h / 6000)))
    local weights = {}
    local bins = {}
    local chroma_total, samples = 0, 0
    for y = 0, h - 1, step do
        local p = data + y * stride
        for _ = 0, w - 1, step do
            local r, g, b = p[0], p[1], p[2]
            local hue, sat, val = pixels.hsv(r, g, b)
            local chroma = sat * val
            if chroma > 0.18 then
                local id = pixels.hueBucket(hue)
                weights[id] = (weights[id] or 0) + chroma
            end
            chroma_total = chroma_total + chroma
            samples = samples + 1
            -- 4 bits per channel: 4096 bins.
            local key = rshift(r, 4) * 256 + rshift(g, 4) * 16 + rshift(b, 4)
            local bin = bins[key]
            if not bin then
                bin = { n = 0, r = 0, g = 0, b = 0 }
                bins[key] = bin
            end
            bin.n = bin.n + 1
            bin.r, bin.g, bin.b = bin.r + r, bin.g + g, bin.b + b
            p = p + bpp * step
        end
    end

    local bucket, best = "mono", 0
    for id, weight in pairs(weights) do
        if weight > best then
            bucket, best = id, weight
        end
    end
    if samples == 0 or chroma_total / samples < 0.08 then
        bucket = "mono"
    end

    local list = {}
    for _, bin in pairs(bins) do
        list[#list + 1] = bin
    end
    table.sort(list, function(a, b)
        return a.n > b.n
    end)
    local palette = {}
    for _, bin in ipairs(list) do
        local r, g, b = floor(bin.r / bin.n), floor(bin.g / bin.n), floor(bin.b / bin.n)
        local distinct = true
        for _, c in ipairs(palette) do
            if math.abs(c[1] - r) + math.abs(c[2] - g) + math.abs(c[3] - b) < 96 then
                distinct = false
                break
            end
        end
        if distinct then
            palette[#palette + 1] = { r, g, b }
            if #palette >= count then
                break
            end
        end
    end
    return { bucket = bucket, palette = palette }
end

-- True when black text reads better than white on this colour.
function pixels.isLight(r, g, b)
    return (r * 77 + g * 150 + b * 29) / 256 > 140
end

pixels.Theme = Theme

return pixels
