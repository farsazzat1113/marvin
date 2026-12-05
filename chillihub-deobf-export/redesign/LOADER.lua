--================================================================================================--
--  Chilli Hub GLASS EDITION — Loader
--  Paste into your executor. Two variants below; the simple one is enough.
--================================================================================================--

-- [1] Simple loader (paste & execute):
loadstring(game:HttpGet("https://raw.githubusercontent.com/farsazzat1113/marvin/arena/f7db326c-marvin/chillihub-deobf-export/redesign/StealAnEggg.glass.lua?v=" .. os.time()))()

--================================================================================================--
-- [2] Loader with auto re-execute after server hop (use this if you run Auto Hop,
--     so the hub comes back by itself after every teleport):
--[[
local MARVIN_GLASS_URL = "https://raw.githubusercontent.com/farsazzat1113/marvin/arena/f7db326c-marvin/chillihub-deobf-export/redesign/StealAnEggg.glass.lua"
if queue_on_teleport then
    queue_on_teleport(('loadstring(game:HttpGet("%s?v=" .. os.time()))()'):format(MARVIN_GLASS_URL))
end
loadstring(game:HttpGet(MARVIN_GLASS_URL .. "?v=" .. os.time()))()
]]
