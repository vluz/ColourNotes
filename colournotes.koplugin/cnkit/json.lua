-- Small JSON encoder and decoder. Handles the plain data this project
-- stores: tables, strings, numbers, booleans and null.

local json = {}

local escapes = {
    ['"'] = '\\"', ["\\"] = "\\\\", ["\b"] = "\\b", ["\f"] = "\\f",
    ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t",
}

local function encodeString(s)
    return '"' .. s:gsub('[%c"\\]', function(c)
        return escapes[c] or string.format("\\u%04x", c:byte())
    end) .. '"'
end

local function isArray(t)
    local n = 0
    for k in pairs(t) do
        if type(k) ~= "number" or k < 1 or k % 1 ~= 0 then
            return false
        end
        if k > n then
            n = k
        end
    end
    return n == #t
end

local function encode(v, out)
    local tv = type(v)
    if tv == "table" then
        if isArray(v) then
            out[#out + 1] = "["
            for i = 1, #v do
                if i > 1 then
                    out[#out + 1] = ","
                end
                encode(v[i], out)
            end
            out[#out + 1] = "]"
        else
            local keys = {}
            for k in pairs(v) do
                keys[#keys + 1] = tostring(k)
            end
            table.sort(keys)
            out[#out + 1] = "{"
            for i, k in ipairs(keys) do
                if i > 1 then
                    out[#out + 1] = ","
                end
                out[#out + 1] = encodeString(k)
                out[#out + 1] = ":"
                encode(v[k], out)
            end
            out[#out + 1] = "}"
        end
    elseif tv == "string" then
        out[#out + 1] = encodeString(v)
    elseif tv == "number" then
        if v % 1 == 0 and v > -1e15 and v < 1e15 then
            out[#out + 1] = string.format("%d", v)
        else
            out[#out + 1] = string.format("%.6g", v)
        end
    elseif tv == "boolean" then
        out[#out + 1] = v and "true" or "false"
    else
        out[#out + 1] = "null"
    end
end

function json.encode(v)
    local out = {}
    encode(v, out)
    return table.concat(out)
end

local function utf8(cp)
    if cp < 0x80 then
        return string.char(cp)
    elseif cp < 0x800 then
        return string.char(0xC0 + math.floor(cp / 0x40), 0x80 + cp % 0x40)
    end
    return string.char(0xE0 + math.floor(cp / 0x1000), 0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
end

local unescapes = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }

-- Returns the decoded value, or nil and an error message.
function json.decode(s)
    local pos = 1

    local function skip()
        pos = s:find("[^ \t\r\n]", pos) or (#s + 1)
    end

    local value

    local function str()
        local out = {}
        pos = pos + 1
        while true do
            local a, b = s:find('[\\"]', pos)
            if not a then
                error("unterminated string")
            end
            out[#out + 1] = s:sub(pos, a - 1)
            if s:sub(a, a) == '"' then
                pos = b + 1
                return table.concat(out)
            end
            local e = s:sub(a + 1, a + 1)
            if e == "u" then
                out[#out + 1] = utf8(tonumber(s:sub(a + 2, a + 5), 16) or 63)
                pos = a + 6
            else
                out[#out + 1] = unescapes[e] or e
                pos = a + 2
            end
        end
    end

    function value()
        skip()
        local c = s:sub(pos, pos)
        if c == "{" then
            local t = {}
            pos = pos + 1
            skip()
            if s:sub(pos, pos) == "}" then
                pos = pos + 1
                return t
            end
            while true do
                skip()
                local k = str()
                skip()
                pos = pos + 1
                t[k] = value()
                skip()
                local d = s:sub(pos, pos)
                pos = pos + 1
                if d == "}" then
                    return t
                elseif d ~= "," then
                    error("expected , or } at " .. pos)
                end
            end
        elseif c == "[" then
            local t = {}
            pos = pos + 1
            skip()
            if s:sub(pos, pos) == "]" then
                pos = pos + 1
                return t
            end
            while true do
                t[#t + 1] = value()
                skip()
                local d = s:sub(pos, pos)
                pos = pos + 1
                if d == "]" then
                    return t
                elseif d ~= "," then
                    error("expected , or ] at " .. pos)
                end
            end
        elseif c == '"' then
            return str()
        elseif s:sub(pos, pos + 3) == "true" then
            pos = pos + 4
            return true
        elseif s:sub(pos, pos + 4) == "false" then
            pos = pos + 5
            return false
        elseif s:sub(pos, pos + 3) == "null" then
            pos = pos + 4
            return nil
        end
        local num = s:match("^-?%d+%.?%d*[eE]?[+-]?%d*", pos)
        if not num or num == "" then
            error("unexpected character at " .. pos)
        end
        pos = pos + #num
        return tonumber(num)
    end

    local ok, result = pcall(value)
    if not ok then
        return nil, result
    end
    return result
end

return json
