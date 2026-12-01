--[[
    harness.luau -- sandbox harness for the Codium-protected loader (deobf/loader.original.luau)

    The obfuscated file expects a Roblox/executor environment.  This harness fakes enough of
    that environment (getgenv, game, task, executor functions, Instance.new, Random, ...) that
    the obfuscated VM starts, and it logs every external call it makes, so we can watch what
    the protected script actually touches.

    It also contains the payload dumper that produced deobf/payload.enc.bin.

    Build a runnable file:
        python3 deobf/tools/prettify.py deobf/loader.original.luau deobf/loader.pretty.luau
        { cat deobf/tools/harness.luau
          echo 'local __loader = function(...)'
          cat deobf/loader.pretty.luau
          echo 'end'
          cat deobf/tools/runner.luau
        } > /tmp/run.luau
        luau /tmp/run.luau

    To re-dump the payload, insert `;__dumpdata("d",d);` immediately after the statement
    that builds the data table (search the pretty file for `)(JT,Dr(Dr(Dr(Dr(` -- the
    statement ends with `))X%=58;`).
]]

local print0 = print

-- ============ harness stubs ============
local function P(...)
  local t = {}
  for i = 1, select('#', ...) do
    local v = select(i, ...)
    t[i] = type(v) == 'string' and v or tostring(v)
  end
  print('[H] ' .. table.concat(t, ' '))
end

local PROXY
local function mk(name)
  return setmetatable({}, {
    __index = function(t, k) local v = mk(name .. '.' .. tostring(k)); rawset(t, k, v); return v end,
    __call = function(t, ...) P('CALL', name, ...) return mk('('..name..')') end,
    __tostring = function() return '<' .. name .. '>' end,
    __concat = function(a, b) return tostring(a) .. tostring(b) end,
  })
end
PROXY = mk('PROXY')

getgenv = function() return _G end
getfenv = function() return _G end
setfenv = function() end
getsenv = function() return _G end
shared = {}
identifyexecutor = function() return 'Marvin-Deob', '1.0' end
getexecutorname = function() return 'Marvin-Deob' end
printidentity = function() end
checkcaller = function() return false end
is_synapse_function = function() return false end

local function logs(tag)
  return function(...) P(tag, ...) return PROXY end
end

-- executor / network surface
httpget = logs('httpget')
game_HttpGet = function(self, url, ...) P('game:HttpGet', url); return '--[[DEAD_PAYLOAD]] return nil' end
request = function(t) P('request', t and t.Url); return {StatusCode=200, Body='return nil', Headers={}} end
syn_request = request
http_request = request
HttpGet = game_HttpGet
HttpGetAsync = game_HttpGet
setclipboard = logs('setclipboard')
writefile = function(p, c) P('writefile', p, #tostring(c)); return true end
readfile = function(p) P('readfile', p); return '' end
isfile = function() return false end
isfolder = function() return false end
makefolder = function() return true end
delfile = function() return true end
listfiles = function() return {} end
appendfile = function() return true end
local __real_loadstring = loadstring
loadstring = function(src, name)
  P('LOADSTRING', #tostring(src), tostring(name))
  print('=====LOADSTRING_BEGIN=====')
  print(tostring(src))
  print('=====LOADSTRING_END=====')
  return __real_loadstring(tostring(src), tostring(name))
end
require = function(...) P('require', ...); return PROXY end
getcustomasset = function(p) P('getcustomasset', p); return 'rbxasset://' .. tostring(p) end
getobjects = function() return PROXY end
getnilinstances = function() return {} end
getinstances = function() return {} end
firetouchinterest = function() end
fireclickdetector = function() end
sethiddenproperty = function() return true end
gethiddenproperty = function() return PROXY end
setthreadidentity = function() end
getreg = function() return {} end
getgc = function() return {} end
getupvalue = function() return PROXY end
setupvalue = function() return true end
getconnections = function() return {} end
getcallbackvalue = function() return PROXY end
hookfunction = function(a, b) return a end
newcclosure = function(f) return f end
cloneref = function(x) return x end
compareinstances = function() return false end
syn = PROXY
fluxus = PROXY

-- Roblox surface
task = { wait = function(t) return t end, spawn = function(f, ...) return f(...) end,
         delay = function(t, f, ...) return f(...) end, defer = function(f, ...) return f(...) end,
         synchronize = function() end, cancel = function() end }
wait = function(t) return t or 0 end
spawn = function(f, ...) return f(...) end
delay = function(_, f, ...) return f(...) end
tick = function() return os.clock() end
time = function() return os.time() end
elapsedTime = function() return os.clock() end
warn = function(...) P('WARN', ...) end
typeof = typeof or function(v) return type(v) end

local GameMT
local Game = setmetatable({}, {
  __index = function(t, k)
    local prop = k
    if prop == 'HttpGet' or prop == 'HttpGetAsync' then
      return function(self, url, ...) P('game:' .. prop, url); return '--[[DEAD_PAYLOAD]] return nil' end
    end
    if prop == 'HttpPost' or prop == 'HttpPostAsync' then
      return function(self, url, body, ...) P('game:' .. prop, url, tostring(body):sub(1, 400)); return '{}' end
    end
    P('GAME_INDEX', tostring(k))
    local v = mk('game.' .. tostring(k)); rawset(t, k, v); return v
  end,
})
game = Game
workspace = mk('workspace')
Workspace = workspace
script = mk('script')
Instance = { new = function(c, parent) P('Instance.new', tostring(c)); return mk('Instance:' .. tostring(c)) end }
Enum = mk('Enum')
Color3 = mk('Color3')
UDim2 = mk('UDim2')
UDim = mk('UDim')
Vector2 = mk('Vector2')
Vector3 = mk('Vector3')
CFrame = mk('CFrame')
TweenInfo = mk('TweenInfo')
Ray = mk('Ray')
Random = { new = function(seed)
  local o = {}
  local rng = {}
  rng.NextNumber = function(self, a, b)
    a = tonumber(a) or 0; b = tonumber(b) or 1
    local v = a + math.random() * (b - a)
    P('Random.NextNumber', a, b, '->', v)
    return v
  end
  rng.NextInteger = function(self, a, b)
    a = tonumber(a) or 0; b = tonumber(b) or 1
    local v = math.random(a, b)
    P('Random.NextInteger', a, b, '->', v)
    return v
  end
  rng.Clone = function() return Random.new(seed) end
  return rng
end }
NumberSequence = mk('NumberSequence')
ColorSequence = mk('ColorSequence')
NumberRange = mk('NumberRange')
Rect = mk('Rect')
Font = mk('Font')
BrickColor = mk('BrickColor')
players = mk('players')
game.Players = mk('Players')
game.Workspace = workspace
game.HttpService = { JSONEncode = function() return '{}' end, JSONDecode = function() return {} end,
  HttpGetAsync = function(self, url) P('HttpService:HttpGetAsync', url); return '--[[DEAD]] return nil' end }
game.GetService = function(self, name) P('game:GetService', name); local v = mk('Service:'..tostring(name)); return v end
game.IsLoaded = function() return true end
game.GetChildren = function() return {} end
game.GetDescendants = function() return {} end

-- catch missing globals
local mt = getmetatable(_G)
P('GETMETATABLE_G', tostring(mt))
if type(mt) ~= 'table' then mt = {} end
local oldindex = mt.__index
mt.__index = function(t, k)
  if oldindex then local ok, v = pcall(function() return oldindex(t, k) end); if ok and v ~= nil then return v end end
  P('MISSING_GLOBAL', tostring(k))
  return mk('G.' .. tostring(k))
end
setmetatable(_G, mt)

local function hexof(str)
  local t = {}
  for i = 1, #str do t[i] = string.format('%02x', string.byte(str, i)) end
  return table.concat(t)
end
function __dumpdata(name, d)
  print0('DUMP_BEGIN ' .. name .. ' type=' .. type(d))
  if type(d) == 'string' then
    print0('DUMP_STR_LEN ' .. #d)
    local i = 1
    while i <= #d do
      print0('DUMPHEX ' .. hexof(d:sub(i, i + 2000)))
      i = i + 2001
    end
  elseif type(d) == 'table' then
    local n = 0
    for k, v in pairs(d) do n += 1 end
    print0('DUMP_TABLE_COUNT ' .. n)
    for k, v in pairs(d) do
      if type(v) == 'string' then
        print0('DUMPKV ' .. tostring(k) .. ' S ' .. hexof(v))
      elseif type(v) == 'number' then
        print0('DUMPKV ' .. tostring(k) .. ' N ' .. string.format('%.17g', v))
      elseif type(v) == 'table' then
        print0('DUMPKV ' .. tostring(k) .. ' T ' .. #v)
      else
        print0('DUMPKV ' .. tostring(k) .. ' ' .. type(v))
      end
    end
  end
  print0('DUMP_END')
end

local __xt = {}
local __xn = 0
function __traceX(v)
  __xn += 1
  __xt[__xn % 300] = v
end
function __dumpX()
  local out = {}
  local start = __xn - 299
  if start < 1 then start = 1 end
  for i = start, __xn do
    out[#out + 1] = tostring(__xt[i % 300])
  end
  print('XTRACE ' .. table.concat(out, ' '))
end

local __rc = 0
function __redir() __rc += 1; if __rc > 500 then error('too many redirects') end end
