--!strict
-- Unit tests for implementation/shared/CrawlerConfig.luau (gap step 22, crawlers from blasts).

local TestHarness = require("../TestHarness")
local Crawler = require("../../implementation/shared/CrawlerConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = Crawler.logic

	describe("CrawlerConfig.shouldCrawl", function()
		it("a floor blast that hurts but does not kill makes a crawler", function()
			expect(L.shouldCrawl(0, 3, 100, 500)).toBe(true)
		end)
		it("a blast at chest height does not", function()
			expect(L.shouldCrawl(3, 3, 100, 500)).toBe(false)
		end)
		it("a killing blast does not", function()
			expect(L.shouldCrawl(0, 3, 500, 500)).toBe(false)
		end)
		it("a scratch does not", function()
			expect(L.shouldCrawl(0, 3, 10, 500)).toBe(false)
		end)
	end)
end
