--!nonstrict
--[[
    dev/tests/framework.luau
    A ~100 line test harness, because the project has no package manager and no
    CI: `require` + `assert` semantics are all we need, and it keeps the suite
    runnable with a bare `luau dev/tests/run.luau`.
]]

local framework = {}

local results = {
    passed = 0,
    failed = 0,
    skipped = 0,
    failures = {},
    suites = 0,
}

local currentSuite = "?"

function framework.describe(name: string, body: () -> ())
    currentSuite = name
    results.suites += 1
    body()
    currentSuite = "?"
end

function framework.it(name: string, body: () -> ())
    local ok, err = pcall(body)
    if ok then
        results.passed += 1
    else
        results.failed += 1
        local message = tostring(err)
        table.insert(results.failures, { suite = currentSuite, name = name, message = message })
        print(string.format("  FAIL  %s :: %s\n        %s", currentSuite, name, message))
    end
end

local function fail(message: string)
    error(message, 3)
end

function framework.eq(actual: any, expected: any, message: string?)
    if actual ~= expected then
        fail(string.format("%sexpected %s, got %s", message and (message .. ": ") or "",
            tostring(expected), tostring(actual)))
    end
end

function framework.neq(actual: any, unexpected: any, message: string?)
    if actual == unexpected then
        fail(string.format("%sexpected value to differ from %s", message and (message .. ": ") or "",
            tostring(unexpected)))
    end
end

function framework.near(actual: number, expected: number, epsilon: number?, message: string?)
    local eps = epsilon or 1e-9
    if type(actual) ~= "number" or math.abs(actual - expected) > eps then
        fail(string.format("%sexpected %s +- %s, got %s", message and (message .. ": ") or "",
            tostring(expected), tostring(eps), tostring(actual)))
    end
end

function framework.isTrue(value: any, message: string?)
    if value ~= true then
        fail((message or "expected true") .. ", got " .. tostring(value))
    end
end

function framework.isFalse(value: any, message: string?)
    if value ~= false then
        fail((message or "expected false") .. ", got " .. tostring(value))
    end
end

function framework.isNil(value: any, message: string?)
    if value ~= nil then
        fail((message or "expected nil") .. ", got " .. tostring(value))
    end
end

function framework.notNil(value: any, message: string?)
    if value == nil then
        fail(message or "expected a value, got nil")
    end
end

function framework.len(list: any, expected: number, message: string?)
    framework.eq(#list, expected, message or "length")
end

function framework.contains(haystack: string, needle: string, message: string?)
    if type(haystack) ~= "string" or string.find(haystack, needle, 1, true) == nil then
        fail((message or "expected substring") .. ": " .. tostring(needle) .. " in " .. tostring(haystack))
    end
end

function framework.summary(): (number, number, { any })
    return results.passed, results.failed, results.failures
end

return framework
