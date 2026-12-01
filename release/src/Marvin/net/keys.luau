--!nonstrict
-- The client-side ad/key gate from the foundation and legacy Finder is retired.
-- This does not authenticate anybody. Roblox and the experience's own server
-- enforce access; optional public-server actions are independently authorized.
local keys = {}
function keys.status()
    return { enabled = false, message = "Legacy key gate retired; no key is requested or stored." }
end
return keys
