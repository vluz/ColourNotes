-- File helpers on top of the LuaFileSystem build that KOReader ships.

local lfs = require("libs/libkoreader-lfs")

local fs = {}

function fs.join(a, b)
    if a:sub(-1) == "/" then
        return a .. b
    end
    return a .. "/" .. b
end

function fs.basename(path)
    return path:match("([^/]+)/*$") or path
end

function fs.stem(path)
    local name = fs.basename(path)
    return name:match("^(.*)%.[^.]+$") or name
end

function fs.ext(path)
    local e = path:match("%.([^./]+)$")
    return e and e:lower() or ""
end

function fs.attr(path)
    return lfs.attributes(path)
end

function fs.isDir(path)
    return lfs.attributes(path, "mode") == "directory"
end

function fs.isFile(path)
    return lfs.attributes(path, "mode") == "file"
end

-- Creates a folder and any missing parents.
function fs.mkdirs(path)
    if fs.isDir(path) then
        return true
    end
    local parent = path:match("^(.*)/[^/]+/?$")
    if parent and parent ~= "" and not fs.isDir(parent) then
        fs.mkdirs(parent)
    end
    lfs.mkdir(path)
    return fs.isDir(path)
end

-- Lists a folder. Returns two sorted lists of names: folders and files.
-- Hidden entries (leading dot) are skipped.
function fs.list(path)
    local dirs, files = {}, {}
    if not fs.isDir(path) then
        return dirs, files
    end
    for name in lfs.dir(path) do
        if name:sub(1, 1) ~= "." then
            local mode = lfs.attributes(fs.join(path, name), "mode")
            if mode == "directory" then
                dirs[#dirs + 1] = name
            elseif mode == "file" then
                files[#files + 1] = name
            end
        end
    end
    local function natural(a, b)
        return a:lower() < b:lower()
    end
    table.sort(dirs, natural)
    table.sort(files, natural)
    return dirs, files
end

function fs.read(path)
    local f = io.open(path, "rb")
    if not f then
        return nil
    end
    local data = f:read("*a")
    f:close()
    return data
end

-- Writes through a temporary file, so a power cut cannot leave half a file.
function fs.write(path, data)
    local tmp = path .. ".tmp"
    local f = io.open(tmp, "wb")
    if not f then
        return false
    end
    f:write(data)
    f:close()
    os.remove(path)
    return os.rename(tmp, path) and true or false
end

function fs.remove(path)
    return os.remove(path) and true or false
end

return fs
