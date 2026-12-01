--[[
    deobf_autorun.lua -- route A in one paste: recover the Codium build's constants.

    The Codium VM rebuilds every string constant out of a byte buffer, so the whole
    protected vocabulary (URLs, UI text, feature names, key-gate strings) passes
    through `string.char`, `string.format`, `table.concat` or `buffer.tostring`
    while the build runs. Hook those four, run the build, read the pool.

    Paste this file (or load it with loadstring(game:HttpGet(<pinned url>))() ),
    then run the protected build as usual, then:

        __deobf.report()        -- summary + URLs + keyword hits   <- start here
        __deobf.dump(40)        -- the 40 longest captured strings
        __deobf.urls()          -- only http(s)/ws(s) strings
        __deobf.save("pool")    -- write pool.txt (every string, one per line)
        __deobf.clip()          -- copy pool.txt to the clipboard, easiest to send back

    Safety: nothing here sends data anywhere. Strings are buffered in the client and
    only written to a local file (or the clipboard) when you ask for it.
]]

local env = _G
if type(getgenv) == "function" then
    pcall(function()
        env = getgenv()
    end)
end

if type(env) == "table" and type(env.__deobf) == "table" then
    print("[deobf] pool already installed with " .. tostring(#env.__deobf.order) .. " strings")
    return env.__deobf
end

-- Optional: set the build's URL here to have this file fetch and run it for you.
-- Leave nil to run the build yourself.
local AUTORUN_URL = nil

local MINLEN, MAXLEN = 5, 20000
local MAX_STRINGS = 50000
local PRINT_LIMIT = 300 -- console lines stay readable; the file gets everything

local KEYWORDS = {
    "http", "token", "license", "licence", "key", "auth", "admin", "owner",
    "discord", "webhook", "teleport", "egg", "gate", "premium", "userId",
}

local pool = { seen = {}, order = {}, dropped = 0, installed = true }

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

local function hook(original)
    return function(...)
        local ok, result = pcall(original, ...)
        if ok then
            pcall(keep, result)
            return result
        end
        return original(...)
    end
end

-- Some sandboxes (and a few executors) make these tables read-only; attach what we can
-- and say so, instead of dying before the build even starts.
local function tryHook(target, name)
    local original = target[name]
    if type(original) ~= "function" then
        return false
    end
    local ok = pcall(function()
        target[name] = hook(original)
    end)
    return ok
end

local hooks = {
    char = tryHook(string, "char"),
    format = tryHook(string, "format"),
    concat = tryHook(table, "concat"),
    buffer = type(buffer) == "table" and tryHook(buffer, "tostring") or false,
}
pool.hooks = hooks

local attached = 0
for _, value in pairs(hooks) do
    if value then
        attached += 1
    end
end
if attached == 0 then
    print("[deobf] WARNING: this environment blocks writes to string/table; hooks are off.")
    print("[deobf] paste this file into the executor console itself, not into a sandboxed script.")
end

local function printable(value, limit)
    local text = string.gsub(value, "[%z\1-\8\11\12\14-\31\127]", ".")
    text = string.gsub(text, "%s+", " ")
    if limit and #text > limit then
        text = string.sub(text, 1, limit) .. "..."
    end
    return text
end

--- public alias: what the hooks call, exposed so it can be exercised without hooks
pool.keep = keep

function pool.stats()
    local bytes = 0
    for i = 1, #pool.order do
        bytes += #pool.order[i]
    end
    return { strings = #pool.order, bytes = bytes, dropped = pool.dropped }
end

local function sorted(limit)
    local copy = table.pack(table.unpack(pool.order, 1, #pool.order))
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
    local list = sorted(limit or 30)
    local stats = pool.stats()
    print(string.format("[deobf] %d strings / %d bytes / %d dropped", stats.strings, stats.bytes, stats.dropped))
    for i, value in ipairs(list) do
        print(string.format("%3d. [%5d] %s", i, #value, printable(value, PRINT_LIMIT)))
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
        print("[deobf][url] " .. printable(value, 400))
    end
    if #found == 0 then
        print("[deobf] no URLs captured yet -- run the build first")
    end
    return found
end

function pool.hits(keyword)
    local found = {}
    local needle = string.lower(keyword)
    for i = 1, #pool.order do
        local value = pool.order[i]
        if string.find(string.lower(value), needle, 1, true) then
            found[#found + 1] = value
        end
    end
    return found
end

function pool.report()
    local stats = pool.stats()
    print(string.rep("=", 60))
    print(string.format("[deobf] %d strings, %d bytes, %d dropped", stats.strings, stats.bytes, stats.dropped))
    print(string.rep("=", 60))
    pool.urls()
    print("[deobf] keyword hits:")
    for _, keyword in ipairs(KEYWORDS) do
        local found = pool.hits(keyword)
        if #found > 0 then
            print(string.format("  %-9s %3d  e.g. %s", keyword, #found, printable(found[1], 120)))
        end
    end
    print("[deobf] longest 10:")
    for i, value in ipairs(sorted(10)) do
        print(string.format("  %2d. [%5d] %s", i, #value, printable(value, 160)))
    end
    return stats
end

local function payloadText()
    local list = sorted(nil)
    return table.concat(list, "\n")
end

function pool.save(name)
    local path = (name or "pool") .. ".txt"
    if type(writefile) ~= "function" then
        print("[deobf] writefile is unavailable -- use dump()/report() and copy from the console")
        return nil
    end
    local ok, err = pcall(writefile, path, payloadText())
    if not ok then
        print("[deobf] could not write " .. path .. ": " .. tostring(err))
        return nil
    end
    print(string.format("[deobf] wrote %d strings to %s", #pool.order, path))
    return path
end

function pool.clip()
    local copy = (type(setclipboard) == "function" and setclipboard)
        or (type(toclipboard) == "function" and toclipboard)
    if not copy then
        print("[deobf] no clipboard function in this executor -- use save() then send the file")
        return nil
    end
    local ok = pcall(copy, payloadText())
    print(ok and "[deobf] pool copied to clipboard" or "[deobf] clipboard copy failed")
    return ok
end

local published = false
if type(env) == "table" then
    published = pcall(function()
        env.__deobf = pool
    end)
end

if attached > 0 then
    print("[deobf] hooks installed. Run the build now, then call: __deobf.report()")
elseif not published then
    print("[deobf] this sandbox blocks all writes; nothing to hook and nowhere to publish.")
end

if AUTORUN_URL then
    task.spawn(function()
        task.wait(0.2)
        print("[deobf] loading " .. AUTORUN_URL)
        local ok, err = pcall(function()
            loadstring(game:HttpGet(AUTORUN_URL))()
        end)
        if not ok then
            print("[deobf] build error: " .. tostring(err))
        end
        task.wait(5)
        pool.report()
    end)
end

return pool
