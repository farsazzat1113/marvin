--!nonstrict
local t = require("./framework")
local http = require("../src/marvin/net/http")

local function makeClient(overrides)
    local options = {
        allowedHosts = { "raw.githubusercontent.com", { host = "*.example.com", paths = { "/ok/" } } },
        codec = {
            decode = function(text)
                return { decoded = text }
            end,
            encode = function(value)
                return "encoded"
            end,
        },
        sleep = function() end,
        music = nil,
    }
    for key, value in pairs(overrides or {}) do
        options[key] = value
    end
    return http.new(options)
end

return function()
    t.describe("http.parseUrl", function()
        t.it("splits scheme, host and path", function()
            local parts = http.parseUrl("https://raw.githubusercontent.com/a/b?c=1")
            t.eq(parts.scheme, "https")
            t.eq(parts.host, "raw.githubusercontent.com")
            t.eq(parts.path, "/a/b?c=1")
        end)
        t.it("rejects credentials, odd ports and junk", function()
            t.isNil(http.parseUrl("https://user:pass@host/x"))
            t.isNil(http.parseUrl("https://host:8080/x"))
            t.isNil(http.parseUrl("not a url"))
            t.isNil(http.parseUrl(nil))
        end)
        t.it("defaults an empty path to /", function()
            t.eq(http.parseUrl("https://example.com").path, "/")
        end)
    end)

    t.describe("http policy", function()
        t.it("blocks non-https schemes", function()
            local client = makeClient()
            local ok, err = client:authorise("http://raw.githubusercontent.com/x")
            t.isFalse(ok)
            t.contains(err, "scheme")
        end)
        t.it("blocks hosts outside the allowlist", function()
            local client = makeClient()
            local ok, err = client:authorise("https://evil.test/x")
            t.isFalse(ok)
            t.contains(err, "allowlisted")
        end)
        t.it("allows wildcard hosts only on allowed paths", function()
            local client = makeClient()
            t.isTrue((client:authorise("https://cdn.example.com/ok/file.json")))
            local ok, err = client:authorise("https://cdn.example.com/other/file.json")
            t.isFalse(ok)
            t.contains(err, "path")
        end)
        t.it("blocks telemetry unless opted in", function()
            local client = makeClient()
            local ok, err = client:authorise("https://raw.githubusercontent.com/x", "telemetry")
            t.isFalse(ok)
            t.contains(err, "telemetry")
        end)
    end)

    t.describe("http requests", function()
        t.it("returns decoded JSON on success", function()
            local client = makeClient({
                transport = function()
                    return { StatusCode = 200, Body = "hello" }
                end,
            })
            local ok, result = client:get("https://raw.githubusercontent.com/x")
            t.isTrue(ok)
            t.eq(result.value.decoded, "hello")
            t.eq(client:getStats().requests, 1)
        end)
        t.it("returns the raw body when JSON is not expected", function()
            local client = makeClient({
                transport = function()
                    return { StatusCode = 200, Body = "raw" }
                end,
            })
            local ok, result = client:get("https://raw.githubusercontent.com/x", { expectJson = false })
            t.isTrue(ok)
            t.eq(result.value, "raw")
        end)
        t.it("retries 5xx then gives up", function()
            local calls = 0
            local client = makeClient({
                retries = 2,
                transport = function()
                    calls += 1
                    return { StatusCode = 503, Body = "" }
                end,
            })
            local ok, err = client:get("https://raw.githubusercontent.com/x", { expectJson = false })
            t.isFalse(ok)
            t.contains(err, "503")
            t.eq(calls, 3)
            t.eq(client:getStats().retries, 2)
        end)
        t.it("does not retry a 404", function()
            local calls = 0
            local client = makeClient({
                transport = function()
                    calls += 1
                    return { StatusCode = 404, Body = "" }
                end,
            })
            t.isFalse(client:get("https://raw.githubusercontent.com/x"))
            t.eq(calls, 1)
        end)
        t.it("rejects oversized bodies", function()
            local client = makeClient({
                maxBytes = 4,
                transport = function()
                    return { StatusCode = 200, Body = "0123456789" }
                end,
            })
            local ok, err = client:get("https://raw.githubusercontent.com/x", { expectJson = false })
            t.isFalse(ok)
            t.contains(err, "too large")
        end)
        t.it("survives a throwing transport", function()
            local client = makeClient({
                transport = function()
                    error("kaboom")
                end,
            })
            local ok, err = client:get("https://raw.githubusercontent.com/x")
            t.isFalse(ok)
            t.contains(err, "transport error")
        end)
        t.it("does not block on a completed request (no lingering lock)", function()
            local client = makeClient({
                transport = function()
                    return { StatusCode = 200, Body = "x" }
                end,
            })
            -- the production client keeps `networkBusy` set on some timeout paths;
            -- here a finished request must never leave the URL locked
            t.isTrue(client:get("https://raw.githubusercontent.com/x"))
            t.isTrue(client:get("https://raw.githubusercontent.com/x"))
        end)
        t.it("requires an encoder for POST", function()
            local client = makeClient({
                transport = function()
                    return { StatusCode = 200, Body = "{}" }
                end,
            })
            local ok = client:postJson("https://raw.githubusercontent.com/x", { a = 1 })
            t.isTrue(ok)
        end)
    end)
end
