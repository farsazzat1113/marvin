--!nonstrict
local t = require("./framework")
local suites = {
    "./security.spec",
    "./core.spec",
    "./feedpages.spec",
    "./smartjoin.spec",
    "./lifecycle.spec",
    "./present.spec",
    "./finder.spec",
    "./shared.spec",
    "./protocol.spec",
}
print("MARVIN release test suite")
local started = os.clock()
for _, path in ipairs(suites) do
    local ok, suite = pcall(require, path)
    if not ok then error("suite load failed: " .. path .. ": " .. tostring(suite), 0) end
    local ran, err = pcall(suite)
    if not ran then error("suite crashed: " .. path .. ": " .. tostring(err), 0) end
end
local passed, failed, failures = t.summary()
print(string.format("%d passed, %d failed in %.3fs", passed, failed, os.clock() - started))
for _, failure in ipairs(failures) do
    print(string.format("  - %s :: %s: %s", failure.suite, failure.name, failure.message))
end
if failed > 0 then error("release test failures", 0) end
print("OK")
