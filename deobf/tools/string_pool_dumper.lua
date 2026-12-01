--[[
    string_pool_dumper.lua  --  finish the deobfuscation inside a real executor.

    The Codium VM decrypts its Lua/Luau bytecode inside the Roblox process.  Outside Roblox
    its environment checks fail and it takes a decoy path (see deobf/REPORT.md), so the last
    step has to be done where the script is meant to run.

    The VM rebuilds every string constant out of a byte buffer -- it always funnels through
    string.char / table.concat / buffer.tostring.  Hooking those three is enough to capture the
    whole constant pool of the protected script (URLs, UI text, feature names, key-gate text).

    Usage (executor console):

        -- 1) paste this file and run it, then run the obfuscated loader normally, e.g.
        loadstring(game:HttpGet(".../loader.luau"))()

        -- 2) after a few seconds:
        dumpStrings()          -- prints the biggest recovered constants
        saveStrings("pool.txt")-- writes every captured string to the workspace folder

    Nothing here sends data anywhere; it only buffers strings in memory.
]]

local seen, order, hookLog = {}, {}, {}
local MAXLEN = 4000      -- ignore absurd buffers
local MINLEN = 5         -- ignore 1-4 char noise

local function keep(s)
    if type(s) ~= "string" then return end
    local n = #s
    if n < MINLEN or n > MAXLEN then return end
    if not seen[s] then
        seen[s] = true
        order[#order + 1] = s
    end
end

-- string.char(...)
local oldChar = string.char
string.char = newcclosure(function(...)
    local ok, res = pcall(oldChar, ...)
    if ok then keep(res) end
    return oldChar(...)
end)

-- table.concat(t, sep)
local oldConcat = table.concat
table.concat = newcclosure(function(t, sep, i, j)
    local res = oldConcat(t, sep, i, j)
    keep(res)
    return res
end)

-- buffer.tostring(b, offset, count)
if buffer and buffer.tostring then
    local oldBuf = buffer.tostring
    buffer.tostring = newcclosure(function(b, o, c)
        local ok, res = pcall(oldBuf, b, o, c)
        if ok then keep(res) end
        return oldBuf(b, o, c)
    end)
end

-- optional: catch HttpGet URLs / loadstring'd source as well
local oldLoadstring = loadstring
if type(oldLoadstring) == "function" then
    loadstring = newcclosure(function(src, name)
        keep(src)
        return oldLoadstring(src, name)
    end)
end

function dumpStrings(limit)
    limit = limit or 150
    table.sort(order, function(a, b) return #a > #b end)
    for i = 1, math.min(limit, #order) do
        print(("[%d] (%d) %s"):format(i, #order[i], order[i]:gsub("\n", "\\n")))
    end
    print(("captured %d unique strings"):format(#order))
end

function saveStrings(path)
    if type(writefile) ~= "function" then
        print("writefile is not available in this executor")
        return
    end
    local out = table.concat(order, "\n===\n")
    writefile(path or "codium_strings.txt", out)
    print(("saved %d strings (%d bytes) to %s"):format(#order, #out, path or "codium_strings.txt"))
end

print("[dumper] string pool hooks installed -- run the obfuscated loader now")
