--!nonstrict
local t = require("./framework")
local log = require("../src/marvin/core/log")

return function()
    t.describe("log", function()
        local function capture(options)
            local lines = {}
            local logger = log.new({
                sink = function(line)
                    table.insert(lines, line)
                end,
                now = options and options.now or function()
                    return 0
                end,
                level = options and options.level,
                ratePerSecond = 1000,
                burst = 1000,
            })
            return logger, lines
        end

        t.it("formats level and fields", function()
            local logger, lines = capture()
            logger:info("hello", { a = 1, b = "x" })
            t.eq(#lines, 1)
            t.contains(lines[1], "[INFO] hello")
            t.contains(lines[1], "a=1")
            t.contains(lines[1], "b=x")
        end)
        t.it("filters below the minimum level", function()
            local logger, lines = capture({ level = "warn" })
            logger:debug("ignored")
            logger:info("ignored")
            logger:warn("kept")
            t.eq(#lines, 1)
            t.contains(lines[1], "kept")
        end)
        t.it("throttles floods and counts suppressions", function()
            local logger = log.new({
                sink = function() end,
                now = function()
                    return 0
                end,
                ratePerSecond = 1,
                burst = 2,
            })
            t.isTrue(logger:info("a"))
            t.isTrue(logger:info("b"))
            t.isFalse(logger:info("c"))
            t.eq(logger:drainSuppressed(), 1)
            t.eq(logger:drainSuppressed(), 0)
        end)
        t.it("describes errors as a single short line", function()
            local text = log.describeError("line one\nline two\nline three", 12)
            t.isFalse(string.find(text, "\n") ~= nil)
            t.isTrue(#text <= 12, "respects the character budget")
            local tableErr = log.describeError({ message = "boom" })
            t.eq(tableErr, "boom")
        end)
        t.it("does not throw when no sink is configured", function()
            local logger = log.new({})
            t.isTrue(logger:error("still fine"))
        end)
    end)
end
