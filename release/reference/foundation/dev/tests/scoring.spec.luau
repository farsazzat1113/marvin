--!nonstrict
local t = require("./framework")
local scoring = require("../src/marvin/core/scoring")

return function()
    t.describe("scoring.score", function()
        t.it("returns a 0..100 score with a full breakdown", function()
            local result = scoring.score({ rate = 500 }, { maxRate = 1000 })
            t.notNil(result.score)
            t.isTrue(result.score > 0 and result.score <= 100)
            for _, key in ipairs({ "rate", "mutation", "freshness", "rarity", "latency" }) do
                t.notNil(result.breakdown[key], "missing sub-score " .. key)
            end
        end)
        t.it("prefers the higher rate at equal everything else", function()
            local slow = scoring.score({ rate = 100 }, { maxRate = 1000 })
            local fast = scoring.score({ rate = 900 }, { maxRate = 1000 })
            t.isTrue(fast.score > slow.score)
        end)
        t.it("rewards mutations and rarity", function()
            local plain = scoring.score({ rate = 100, mutationMultiplier = 1, rarityTier = 1 }, { maxRate = 100 })
            local fancy = scoring.score({ rate = 100, mutationMultiplier = 3, rarityTier = 5 }, { maxRate = 100 })
            t.isTrue(fancy.score > plain.score)
            t.isTrue(fancy.breakdown.mutation > plain.breakdown.mutation)
        end)
        t.it("penalises unresolved entries but keeps them scoreable", function()
            local resolved = scoring.score({ rate = 100 }, { maxRate = 100 })
            local unresolved = scoring.score({ rate = 100, unresolved = true }, { maxRate = 100 })
            t.isTrue(unresolved.score < resolved.score)
            t.isTrue(unresolved.score > 0)
        end)
        t.it("survives junk input", function()
            local result = scoring.score({ rate = "abc" })
            t.eq(result.score, 0)
            t.eq(scoring.score(nil).score, 0)
        end)
        t.it("normalises custom weights", function()
            local onlyRate = scoring.score({ rate = 1000, mutationMultiplier = 5 }, {
                maxRate = 1000,
                weights = { rate = 1, mutation = 0, freshness = 0, rarity = 0, latency = 0 },
            })
            t.eq(onlyRate.score, 100)
        end)
    end)

    t.describe("scoring.rank / advise", function()
        t.it("ranks best first and is deterministic on ties", function()
            local ranked = scoring.rank({
                { key = "a", rate = 10 },
                { key = "b", rate = 30 },
                { key = "c", rate = 10 },
            })
            t.eq(ranked[1].entry.key, "b")
            t.eq(ranked[2].entry.key, "a")
            t.eq(ranked[3].entry.key, "c")
        end)
        t.it("handles an empty list", function()
            t.len(scoring.rank({}), 0)
            t.eq(scoring.advise(nil).code, "none")
        end)
        t.it("advises per score band", function()
            t.eq(scoring.advise({ entry = { name = "X", rate = 1000 }, score = 90 }).code, "join-now")
            t.eq(scoring.advise({ entry = { name = "X", rate = 1000 }, score = 50 }).code, "consider")
            t.eq(scoring.advise({ entry = { name = "X", rate = 1000 }, score = 10 }).code, "wait")
            t.eq(scoring.advise({ entry = { name = "X", rate = 100 } }, { currentRate = 500 }).code, "hold")
        end)
    end)
end
