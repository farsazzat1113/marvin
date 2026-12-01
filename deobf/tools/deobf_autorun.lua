--[[
    deobf_autorun.lua -- one paste, complete route A (constant-pool recovery).

    The Codium loader rebuilds every string constant out of a byte buffer, so the
    whole protected vocabulary (URLs, UI text, feature names, key-gate strings)
    passes through `string.char`, `table.concat`, `buffer.tostring` or
    `string.format` while the VM runs. This file hooks those four, optionally
    runs the loader itself, then hands you the pool.

        -- 1. paste this whole file into the executor and run it
        -- 2. either let AUTORUN_URL below load the build for you, or run your
               own loadstring(...)() line as usual within a few seconds
        -- 3. then:
        __deobf.dump(40)         -- 40 longest strings, printed
        __deobf.urls()           -- only the http(s) strings
        __deobf.save("pool")     -- writes pool.txt (one string per line)

    Differences from string_pool_dumper.lua:
      * single self-contained file with a stable API, safe to paste twice
        (a second paste re-attaches to the existing pool instead of re-hooking);
      * also captures string.format output, which the VM uses for some constants;
      * keeps length, first-seen order and a call counter per string, so you can
        tell a constant from a randomly assembled buffer;
      * `urls()` and `dump()` sort/filter, which is what you actually read.

    Privacy: nothing here sends data anywhere. It buffers strings in the client
    and writes a local file only when you call save().
]]

local env = _G
if type(getgenv) == "function" then
    pcall(function()
        env = getgenv()
    end)
end

-- Optional: put the loader URL here to have this file fetch and run it.
-- Leave nil to run the loader yourself.
local AUTORUN_URL = nil

local MINLEN, MAXLEN = 5, 20000
local MAX_STRINGS = 50000

if type(env) == "table" and type(env.__deobf) == "table" then
    print("[deobf] pool already installed:", #env.__deobf.order, "strings")
    return env.__deobf
end

local pool = {
    seen = {}, -- [string] = { hits = number, first = number }
    order = {}, -- [i] = string
    dropped = 0,
    installed = true,
}

local function keep(value)
    if type(value) ~= "string" then
        return
    end
    local n = #value
    if n < MINLEN or n > MAXLEN then
        pool.dropped += 1
        return
    end
    local entry = pool.seen[value]
    if entry then
        entry.hits += 1
        return
    end
    if #pool.order >= MAX_STRINGS then
        pool.dropped += 1
        return
    end
    pool.seen[value] = { hits = 1, first = #pool.order + 1 }
    pool.order[#pool.order + 1] = value
end

local function hook(kind, original)
    return function(...)
        local ok, result = pcall(original, ...)
        if ok then
            pcall(keep, result)
            return result
        end
        return original(...)
    end
end

-- string.char / string.format
local char, format = string.char, string.format
string.char = hook("char", char)
string.format = hook("format", format)

-- table.concat
local concat = table.concat
table.concat = hook("concat", concat)

-- buffer.tostring (Luau only)
local bufferTostring = nil
if type(buffer) == "table" and type(buffer.tostring) == "function" then
    bufferTostring = buffer.tostring
    buffer.tostring = hook("buffer", bufferTostring)
end

function pool.stats()
    local total = 0
    for i = 1, #pool.order do
        total += #pool.order[i]
    end
    return {
        strings = #pool.order,
        bytes = total,
        dropped = pool.dropped,
        buffer = bufferTostring ~= nil,
    }
end

local function sorted(limit)
    local copy = {}
    for i = 1, #pool.order do
        copy[i] = pool.order[i]
    end
    table.sort(copy, function(a, b)
        if #a ~= #b then
            return #a > #b
        end
        return a < b
    end)
    if limit and #copy > limit then
        for i = #copy, limit + 1, -1 do
            copy[i] = nil
        end
    end
    return copy
end

function pool.dump(limit)
    limit = limit or 30
    local list = sorted(limit)
    local stats = pool.stats()
    print(string.format("[deobf] %d strings, %d bytes, %d dropped", stats.strings, stats.bytes, stats.dropped))
    for i, value in ipairs(list) do
        print(string.format("%2d. [%4d] %s", i, #value, (string.gsub(value, "%s+", " "))))
    end
    return list
end

function pool.urls()
    local found = {}
    for i = 1, #pool.order do
        local value = pool.order[i]
        if string.find(value, "^https?://") or string.find(value, "^wss?://") then
            found[#found + 1] = value
        end
    end
    table.sort(found)
    for _, value in ipairs(found) do
        print("[deobf][url] " .. value)
    end
    if #found == 0 then
        print("[deobf] no URLs captured yet -- run the loader first")
    end
    return found
end

function pool.save(name)
    local path = (name or "pool") .. ".txt"
    if type(writefile) ~= "function" then
        print("[deobf] writefile is unavailable; use dump() and copy from the console")
        return nil
    end
    local list = sorted(nil)
    local ok, err = pcall(writefile, path, table.concat(list, "\n"))
    if not ok then
        print("[deobf] could not write " .. path .. ": " .. tostring(err))
        return nil
    end
    print(string.format("[deobf] wrote %d strings to %s", #list, path))
    return path
end

if type(env) == "table" then
    env.__deobf = pool
end

print("[deobf] hooks installed -- now run the loader, then call __deobf.dump(40)")

if AUTORUN_URL then
    task.spawn(function()
        task.wait(0.2)
        print("[deobf] loading " .. AUTORUN_URL)
        local ok, err = pcall(function()
            loadstring(game:HttpGet(AUTORUN_URL))()
        end)
        if not ok then
            print("[deobf] loader error: " .. tostring(err))
        end
        task.wait(5)
        pool.dump(25)
        pool.urls()
    end)
end

return pool
