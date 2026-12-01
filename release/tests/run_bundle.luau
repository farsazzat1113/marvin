--!nonstrict
-- Standalone runner for bundle.spec.luau. Kept separate from run.luau because
-- it needs package/MarvinFinder.modules.luau, which check.sh builds in the
-- bundle stage (after the source-only test stages).
local t = require("./framework")
local started = os.clock()
local ok, suite = pcall(require, "./bundle.spec")
if not ok then error("suite load failed: " .. tostring(suite), 0) end
local ran, err = pcall(suite)
if not ran then error("suite crashed: " .. tostring(err), 0) end
local passed, failed, failures = t.summary()
print(string.format("%d passed, %d failed in %.3fs", passed, failed, os.clock() - started))
for _, failure in ipairs(failures) do
    print(string.format("  - %s :: %s: %s", failure.suite, failure.name, failure.message))
end
if failed > 0 then error("bundle test failures", 0) end
print("OK")
