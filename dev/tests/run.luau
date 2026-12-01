--!nonstrict
--[[
    dev/tests/run.luau -- the whole suite.

        luau dev/tests/run.luau            (from the repository root)

    Exits non-zero when any assertion fails, so it is usable as a CI gate.
]]

local framework = require("./framework")

local suites = {
    { name = "util", file = "./util.spec" },
    { name = "parse", file = "./parse.spec" },
    { name = "stats", file = "./stats.spec" },
    { name = "scoring", file = "./scoring.spec" },
    { name = "validate", file = "./validate.spec" },
    { name = "ringbuffer", file = "./ringbuffer.spec" },
    { name = "ratelimit", file = "./ratelimit.spec" },
    { name = "config", file = "./config.spec" },
    { name = "log", file = "./log.spec" },
    { name = "http", file = "./http.spec" },
    { name = "keys", file = "./keys.spec" },
    { name = "keygate", file = "./keygate.spec" },
}

print("MARVIN dev test suite")
print(string.rep("-", 60))

local started = os.clock()
for _, suite in ipairs(suites) do
    local ok, spec = pcall(require, suite.file)
    if not ok then
        print(string.format("FAIL  could not load %s: %s", suite.name, tostring(spec)))
        error("suite load failure: " .. suite.name, 0)
    end
    local ranOk, err = pcall(spec)
    if not ranOk then
        print(string.format("FAIL  %s crashed: %s", suite.name, tostring(err)))
        error("suite crash: " .. suite.name, 0)
    end
end

local passed, failed, failures = framework.summary()
local elapsed = os.clock() - started
print(string.rep("-", 60))
print(string.format("%d passed, %d failed in %.3fs", passed, failed, elapsed))

if failed > 0 then
    for _, failure in ipairs(failures) do
        print(string.format("  - %s :: %s\n    %s", failure.suite, failure.name, failure.message))
    end
    error(string.format("%d test(s) failed", failed), 0)
end

print("OK")
