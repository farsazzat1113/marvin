--================================================================================================--
--  DEPRECATED — this static rebuild was superseded by ChilliGlass.lua
--  (runtime glass overlay over the ORIGINAL, always-live Chilli Hub script).
--
--  The static build can never contain the VM-internal / newest event features.
--  This stub simply forwards to ChilliGlass.lua so old loader lines keep working
--  and automatically deliver the full-featured, always-updated experience.
--================================================================================================--
loadstring(game:HttpGet("https://raw.githubusercontent.com/farsazzat1113/marvin/arena/f7db326c-marvin/chillihub-deobf-export/redesign/ChilliGlass.lua?v=" .. os.time()))()
