-- Reads note text as a list of blocks: checklist items written the
-- Markdown way ("- [ ] milk", "- [x] eggs") and plain paragraphs.
-- Pure Lua.

local Doc = {}

local function splitLines(text)
    local lines = {}
    for line in ((text or "") .. "\n"):gmatch("(.-)\r?\n") do
        lines[#lines + 1] = line
    end
    if lines[#lines] == "" then
        lines[#lines] = nil
    end
    return lines
end

-- Returns done (boolean) and item text, or nil when the line is not an item.
function Doc.item(line)
    local mark, rest = line:match("^%s*[-*+]%s+%[([ xX])%]%s?(.*)$")
    if not mark then
        return nil
    end
    return mark ~= " ", rest
end

-- Blocks: { kind = "check", done, text, line } or { kind = "para", text }.
-- Consecutive plain lines form one paragraph. Blank lines separate them.
function Doc.parse(text)
    local blocks = {}
    local para
    for i, line in ipairs(splitLines(text)) do
        local done, item = Doc.item(line)
        if done ~= nil then
            para = nil
            blocks[#blocks + 1] = { kind = "check", done = done, text = item, line = i }
        elseif line:match("^%s*$") then
            para = nil
        elseif para then
            para.text = para.text .. "\n" .. line
        else
            para = { kind = "para", text = line, line = i }
            blocks[#blocks + 1] = para
        end
    end
    return blocks
end

-- Number of ticked items and number of items.
function Doc.progress(text)
    local done, total = 0, 0
    for _, line in ipairs(splitLines(text)) do
        local is_done = Doc.item(line)
        if is_done ~= nil then
            total = total + 1
            if is_done then
                done = done + 1
            end
        end
    end
    return done, total
end

-- Returns the text with the item on line number `line` ticked or unticked.
function Doc.toggle(text, line)
    local lines = splitLines(text)
    local current = lines[line]
    if not current then
        return text
    end
    local done = Doc.item(current)
    if done == nil then
        return text
    end
    lines[line] = current:gsub("%[[ xX]%]", done and "[ ]" or "[x]", 1)
    return table.concat(lines, "\n")
end

-- Returns the text with a new unticked item added after the last item,
-- or at the end when there are no items yet.
function Doc.addItem(text, item)
    local lines = splitLines(text)
    local last
    for i, line in ipairs(lines) do
        if Doc.item(line) ~= nil then
            last = i
        end
    end
    local new = "- [ ] " .. item:gsub("[\r\n]+", " ")
    if last then
        table.insert(lines, last + 1, new)
    else
        lines[#lines + 1] = new
    end
    return table.concat(lines, "\n")
end

-- Returns the text with every ticked item removed.
function Doc.clearDone(text)
    local kept = {}
    for _, line in ipairs(splitLines(text)) do
        if Doc.item(line) ~= true then
            kept[#kept + 1] = line
        end
    end
    return table.concat(kept, "\n")
end

return Doc
