--!nonstrict
-- Specs for core/feedpages.luau: the legacy refresh() pagination loop
-- (UNKNOWN.lua:2400-2482) as a pure unit. Pagination, duplicate handling,
-- loop guards and malformed pages are all driven through an injected fetch.
local t = require("./framework")
local feedpages = require("../src/Marvin/core/feedpages")

local function pagerWithPages(pages, opts)
    -- pages: map offset -> page table, or { fail = "reason" }
    return feedpages.run(function(offset)
        local page = pages[offset]
        if page == nil then return nil, "missing_page_" .. tostring(offset) end
        if page.fail then return nil, page.fail end
        return page
    end, opts)
end

return function()
    t.describe("feedpages pagination (legacy refresh loop parity)", function()
        t.it("derives identity from key, else placeId:jobId:uid, else nothing", function()
            t.eq(feedpages.identity({ key = "k1", placeId = 1 }), "k1")
            t.eq(feedpages.identity({ placeId = 5, jobId = "j", uid = 7 }), "5:j:7")
            t.isNil(feedpages.identity({}))
            t.isNil(feedpages.identity("not a table"))
            t.isNil(feedpages.identity({ key = "" }))
        end)
        t.it("computes the server clock offset from milliseconds", function()
            t.near(feedpages.clockOffset(105000, 100), 5) -- server is 5s ahead
            t.near(feedpages.clockOffset(95000, 100), -5)
            t.eq(feedpages.clockOffset("garbage", 100), 0)
            t.eq(feedpages.clockOffset(1000, nil), 0)
        end)
        t.it("walks pages, dedupes items across pages and merges localStates", function()
            local pager, err = pagerWithPages({
                [0] = { items = { { key = "a" }, { key = "b" } }, nextOffset = 2,
                    serverTime = 123000, localStates = { { key = "a", v = 1 } } },
                [2] = { items = { { key = "b" }, { key = "c" } }, nextOffset = 4,
                    localStates = { { key = "a", v = 2 }, { key = "d", v = 3 } } },
                [4] = { items = { { key = "d" } } }, -- no cursor: completed
            })
            t.isNil(err)
            t.len(pager.items, 4) -- a, b, c, d (b deduped)
            t.eq(pager.items[1].key, "a"); t.eq(pager.items[4].key, "d")
            t.eq(pager.localStates.a.v, 2) -- later page wins
            t.eq(pager.localStates.d.v, 3)
            t.eq(pager.serverTime, 123000)
            t.eq(pager.pageCount, 3)
            t.isFalse(pager.limitReached)
            t.eq(pager.stopReason, "completed")
        end)
        t.it("stops on an empty page", function()
            local pager = pagerWithPages({
                [0] = { items = { { key = "a" } }, nextOffset = 1 },
                [1] = { items = {}, nextOffset = 2 },
            })
            t.len(pager.items, 1)
            t.eq(pager.stopReason, "completed")
        end)
        t.it("stops when the same page repeats (cursor loop guard)", function()
            -- A broken backend that keeps returning page 0's items under
            -- advancing cursors. The repeated page signature stops the walk.
            local pager = pagerWithPages({
                [0] = { items = { { key = "a" }, { key = "b" } }, nextOffset = 1 },
                [1] = { items = { { key = "a" }, { key = "b" } }, nextOffset = 2 },
            })
            t.len(pager.items, 2)
            t.eq(pager.pageCount, 2)
            t.eq(pager.stopReason, "completed")
            t.isFalse(pager.limitReached)
        end)
        t.it("stops when the cursor does not advance", function()
            local pager = pagerWithPages({
                [0] = { items = { { key = "a" } }, nextOffset = 0 }, -- 0 <= 0
            })
            t.len(pager.items, 1)
            t.eq(pager.stopReason, "completed")
        end)
        t.it("enforces the page cap and reports limitReached", function()
            local pages = {}
            for i = 0, 10 do
                pages[i] = { items = { { key = "k" .. i } }, nextOffset = i + 1 }
            end
            local pager = pagerWithPages(pages, { maxPages = 3 })
            t.eq(pager.pageCount, 3)
            t.len(pager.items, 3)
            t.isTrue(pager.limitReached)
            t.eq(pager.stopReason, "page_limit")
        end)
        t.it("fails the run when the FIRST page cannot be read", function()
            local pager, err = pagerWithPages({ [0] = { fail = "http_503" } })
            t.isNil(pager)
            t.eq(err, "http_503")
        end)
        t.it("keeps partial results when a mid-stream page fails", function()
            local pager, err = pagerWithPages({
                [0] = { items = { { key = "a" } }, nextOffset = 1 },
                [1] = { fail = "timeout" },
            })
            t.notNil(pager)
            t.len(pager.items, 1)
            t.eq(err, "timeout")
            t.eq(pager.stopReason, "fetch_failed")
        end)
        t.it("rejects malformed pages", function()
            local pager = feedpages.newPager()
            local ok, reason = pager:accept("not a page", 0)
            t.isFalse(ok); t.eq(reason, "invalid_page")
            ok, reason = pager:accept({ no_items = true }, 0)
            t.isFalse(ok); t.eq(reason, "invalid_page")
            -- A malformed FIRST page fails the whole run.
            local result, runErr = feedpages.run(function() return { bogus = 1 } end)
            t.isNil(result); t.eq(runErr, "invalid_page")
        end)
        t.it("skips items without any identity but keeps the page", function()
            local pager = pagerWithPages({
                [0] = { items = { { key = "a" }, { name = "no id" }, 42 }, nextOffset = 1 },
                [1] = { items = { { key = "b" } } },
            })
            t.len(pager.items, 2)
            t.eq(pager.items[2].key, "b")
        end)
        t.it("clamps maxPages into a sane range", function()
            t.eq(feedpages.newPager({ maxPages = 0 }).maxPages, 1)
            t.eq(feedpages.newPager({ maxPages = 1e9 }).maxPages, 1000)
            t.eq(feedpages.newPager().maxPages, feedpages.DEFAULT_MAX_PAGES)
            t.eq(feedpages.DEFAULT_MAX_PAGES, 30) -- legacy maxPages
        end)
    end)
end
