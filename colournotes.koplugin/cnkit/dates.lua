-- Friendly dates for stamps written as "YYYY-MM-DD HH:MM:SS".

local dates = {}

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

local function parse(stamp)
    local y, mo, d, h, mi = (stamp or ""):match("^(%d+)%-(%d+)%-(%d+)%s+(%d+):(%d+)")
    if not y then
        y, mo, d = (stamp or ""):match("^(%d+)%-(%d+)%-(%d+)")
        h, mi = 0, 0
    end
    if not y then
        return nil
    end
    return { year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = tonumber(h), min = tonumber(mi) }
end

-- Day number, for counting days between two dates.
local function dayNumber(t)
    return math.floor(os.time{ year = t.year, month = t.month, day = t.day, hour = 12 } / 86400)
end

-- "Today 13:12", "Yesterday 09:01", "Tue 13:12" within a week,
-- "28 Nov" this year, "28 Nov 2025" before that.
-- now_table is for tests. It defaults to the current time.
function dates.friendly(stamp, now_table)
    local t = parse(stamp)
    if not t then
        return stamp or ""
    end
    local now = now_table or os.date("*t")
    local diff = dayNumber(now) - dayNumber(t)
    local clock = string.format("%02d:%02d", t.hour, t.min)
    if diff == 0 then
        return "Today " .. clock
    elseif diff == 1 then
        return "Yesterday " .. clock
    elseif diff > 1 and diff < 7 then
        return os.date("%a", os.time{ year = t.year, month = t.month, day = t.day, hour = 12 }) .. " " .. clock
    elseif t.year == now.year then
        return string.format("%d %s", t.day, MONTHS[t.month])
    end
    return string.format("%d %s %d", t.day, MONTHS[t.month], t.year)
end

return dates
