--!nonstrict
-- The old HTTP client is retired. The release has no HTTP transport, no
-- configured endpoints and no code download mechanism. The explicit empty
-- allowlist is intentional. Do not inject executor or auto-redirect transports.
local http = {}
http.ALLOWED_HOSTS = table.freeze({})
function http.new(_options: any?)
    local self = { enabled = false }
    function self:authorise(_url: any, _purpose: any?)
        return false, "external HTTP is disabled"
    end
    function self:get(_url: any, _options: any?)
        return false, "external HTTP is disabled"
    end
    function self:postJson(_url: any, _payload: any, _options: any?)
        return false, "external HTTP is disabled"
    end
    function self:getStats()
        return { requests = 0, enabled = false }
    end
    return self
end
return http
