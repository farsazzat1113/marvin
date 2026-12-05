--!nonstrict
--[[
    marvin/net/http.luau
    The only network primitive the dev tree allows.

    Problems this replaces (all present in the production `network()` closure,
    UNKNOWN.lua ~line 2173):
      * no host allowlist: the URL is whatever the caller passes
      * one global `networkBusy` lock + a 12 s `task.wait(0.1)` polling loop, so a
        slow request both freezes the caller and makes every other request fail
        with "Network request still pending"
      * response bodies are decoded without any size limit
      * no retry/backoff policy, no distinction between transport and HTTP errors
      * telemetry is not opt-in and has no way to be disabled centrally

    Design:
      * transport is injected: `function(request) -> { StatusCode, Body }`
        (exactly the executor `request` shape, so production can pass it in)
      * everything else (policy, retries, decoding) is pure and testable
      * default policy is deny-by-default: https, explicit host allowlist,
        optional path prefixes, no userinfo, no odd ports, size cap
]]

local util = require("../core/util")

local http = {}

http.DEFAULT_TIMEOUT = 8
http.DEFAULT_MAX_BYTES = 512 * 1024
http.MAX_REDIRECTS_NOTE = "redirects are followed by the executor, not by this module"

--- Parse "https://host:port/path?query" into parts, or nil + reason.
function http.parseUrl(url: any): (any?, string?)
    if type(url) ~= "string" or url == "" then
        return nil, "url must be a non-empty string"
    end
    local scheme, rest = string.match(url, "^(%a[%w+.-]*)://(.+)$")
    if scheme == nil then
        return nil, "url has no scheme"
    end
    scheme = string.lower(scheme)
    local authority, path = string.match(rest, "^([^/]*)(.*)$")
    if authority == nil or authority == "" then
        return nil, "url has no host"
    end
    if string.find(authority, "@", 1, true) then
        return nil, "url must not contain credentials"
    end
    local host, port = string.match(authority, "^([^:]+):(%d+)$")
    if host == nil then
        host = authority
    end
    if port ~= nil and port ~= "443" and port ~= "80" then
        return nil, "non-standard port " .. port
    end
    host = string.lower(host)
    if not string.match(host, "^[%w%.%-]+$") then
        return nil, "invalid host"
    end
    if path == "" then
        path = "/"
    end
    return { scheme = scheme, host = host, path = path, port = port }, nil
end

local function hostAllowed(host: string, rules: { any }): (boolean, { string }?)
    for _, rule in ipairs(rules or {}) do
        if type(rule) == "string" then
            if host == rule then
                return true, nil
            end
        elseif type(rule) == "table" then
            local ruleHost = rule.host
            local matches = host == ruleHost
                or (string.sub(ruleHost, 1, 2) == "*." and string.sub(host, -(#ruleHost - 1)) == string.sub(ruleHost, 2))
            if matches then
                return true, rule.paths
            end
        end
    end
    return false, nil
end

local function pathAllowed(path: string, prefixes: { string }?): boolean
    if prefixes == nil or #prefixes == 0 then
        return true
    end
    for _, prefix in ipairs(prefixes) do
        if string.sub(path, 1, #prefix) == prefix then
            return true
        end
    end
    return false
end

local function decodeBody(codec: any, body: string): (any?, string?)
    if codec == nil then
        return body, nil
    end
    local ok, decoded = pcall(codec.decode, body)
    if not ok then
        return nil, "invalid JSON"
    end
    if decoded == nil then
        return nil, "empty JSON"
    end
    return decoded, nil
end

--- Create a client.
--- options = {
---   transport = function(request) -> { StatusCode, Body } | nil, error,
---   allowedHosts = { "host", { host = "*.example.com", paths = { "/prefix/" } } },
---   allowHttp = boolean (default false),
---   timeoutSeconds, maxBytes, retries (default 1), backoffSeconds (default 0.5),
---   sleep = function(seconds), clock = function() -> seconds,
---   codec = { decode = fn, encode = fn }, logger = <marvin/core/log>,
---   allowTelemetry = boolean (default false),
---   telemetryHosts = { "host" } -- hosts that only receive telemetry posts
--- }
function http.new(options: any)
    local opts = options or {}
    local self = {
        transport = opts.transport,
        allowedHosts = opts.allowedHosts or {},
        allowHttp = opts.allowHttp == true,
        timeoutSeconds = util.tonumberSafe(opts.timeoutSeconds) or http.DEFAULT_TIMEOUT,
        maxBytes = util.tonumberSafe(opts.maxBytes) or http.DEFAULT_MAX_BYTES,
        retries = opts.retries == nil and 1 or math.max(math.floor(util.tonumberSafe(opts.retries) or 0), 0),
        backoffSeconds = util.tonumberSafe(opts.backoffSeconds) or 0.5,
        sleep = opts.sleep or function() end,
        clock = opts.clock or function()
            return 0
        end,
        codec = opts.codec,
        logger = opts.logger,
        allowTelemetry = opts.allowTelemetry == true,
        telemetryHosts = opts.telemetryHosts or {},
        inFlight = {},
        stats = { requests = 0, failures = 0, retries = 0, blocked = 0, bytes = 0 },
    }

    local function logWarn(message, fields)
        if self.logger and self.logger.warn then
            self.logger:warn(message, fields)
        end
    end

    --- Validate a URL against policy.
    --- Returns (true, parts) when allowed, (false, reason) when blocked.
    function self:authorise(url: string, purpose: string?): (boolean, any)
        local parts, reason = http.parseUrl(url)
        if parts == nil then
            self.stats.blocked += 1
            return false, "invalid url: " .. tostring(reason)
        end
        if parts.scheme ~= "https" and not self.allowHttp then
            self.stats.blocked += 1
            return false, "scheme not allowed: " .. parts.scheme
        end
        local allowed, prefixes = hostAllowed(parts.host, self.allowedHosts)
        if not allowed then
            self.stats.blocked += 1
            logWarn("blocked request to non-allowlisted host", { host = parts.host })
            return false, "host not allowlisted: " .. parts.host
        end
        if not pathAllowed(parts.path, prefixes) then
            self.stats.blocked += 1
            return false, "path not allowlisted: " .. parts.path
        end
        if purpose == "telemetry" and not self.allowTelemetry then
            self.stats.blocked += 1
            return false, "telemetry is disabled"
        end
        return true, parts
    end

    local function attempt(kind, url, body, headers, expectJson)
        if type(self.transport) ~= "function" then
            return nil, "no transport", false
        end
        local request = {
            Url = url,
            Method = kind,
            Headers = headers or {},
            Body = body,
            Timeout = self.timeoutSeconds,
        }
        local ok, response, err = pcall(self.transport, request)
        if not ok then
            return nil, "transport error: " .. tostring(response), true
        end
        if type(response) ~= "table" then
            return nil, "transport error: " .. tostring(err or "no response"), true
        end
        local status = util.tonumberSafe(response.StatusCode or response.Status) or 0
        local responseBody = response.Body or ""
        if type(responseBody) ~= "string" then
            responseBody = tostring(responseBody)
        end
        if #responseBody > self.maxBytes then
            return nil, "response too large (" .. #responseBody .. " bytes)", false
        end
        self.stats.bytes += #responseBody
        if status < 200 or status > 299 then
            local retryable = status == 429 or status >= 500
            return nil, "http " .. tostring(status), retryable
        end
        if expectJson then
            local decoded, decodeErr = decodeBody(self.codec, responseBody)
            if decoded == nil then
                return nil, decodeErr, false
            end
            return { value = decoded, status = status, bytes = #responseBody }, nil, false
        end
        return { value = responseBody, status = status, bytes = #responseBody }, nil, false
    end

    local function run(kind, url, body, headers, options)
        local requestOptions = options or {}
        local allowed, partsOrReason = self:authorise(url, requestOptions.purpose)
        if not allowed then
            return false, partsOrReason
        end
        -- cheap single-flight: duplicate concurrent requests are rejected instead
        -- of blocking the caller (production blocks for up to 12 seconds here)
        if self.inFlight[url] then
            return false, "request already in flight"
        end
        self.inFlight[url] = true
        self.stats.requests += 1

        local maxAttempts = 1 + (requestOptions.retries ~= nil and requestOptions.retries or self.retries)
        local lastError
        for attemptIndex = 1, maxAttempts do
            local result, err, retryable = attempt(kind, url, body, headers, requestOptions.expectJson ~= false)
            if result ~= nil then
                self.inFlight[url] = nil
                return true, result
            end
            lastError = err
            if not retryable or attemptIndex == maxAttempts then
                break
            end
            self.stats.retries += 1
            self.sleep(self.backoffSeconds * attemptIndex)
        end
        self.inFlight[url] = nil
        self.stats.failures += 1
        return false, lastError
    end

    --- GET. options = { expectJson = true, purpose = nil, retries = n }
    function self:get(url: string, options: any?)
        return run("GET", url, nil, nil, options)
    end

    --- POST JSON. `purpose = "telemetry"` requires the client to be opted in.
    function self:postJson(url: string, payload: any, options: any?)
        local body
        if self.codec and self.codec.encode then
            body = self.codec.encode(payload)
        else
            return false, "no JSON encoder configured"
        end
        local requestOptions = options or {}
        if requestOptions.headers == nil then
            requestOptions.headers = {}
        end
        requestOptions.headers["Content-Type"] = "application/json"
        return run("POST", url, body, requestOptions.headers, requestOptions)
    end

    function self:getStats()
        return table.clone(self.stats)
    end

    return self
end

return http
