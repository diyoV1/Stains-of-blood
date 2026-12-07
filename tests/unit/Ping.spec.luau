--!strict
-- Unit tests for implementation/shared/PingConfig.luau (ping to mark, 2026-12-07).

local TestHarness = require("../TestHarness")
local Ping = require("../../implementation/shared/PingConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local C, L = Ping.config, Ping.logic

	describe("PingConfig", function()
		it("rate limit: a gap between pings and at most BURST in BURST_WINDOW", function()
			local l = L.newLimit()
			expect(L.allow(l, 0)).toBe(true)
			expect(L.allow(l, 0.1)).toBe(false) -- too soon
			expect(L.allow(l, 1)).toBe(true)
			expect(L.allow(l, 2)).toBe(true)
			expect(L.allow(l, 3)).toBe(false) -- 3 in the window already
			expect(L.allow(l, 0 + C.BURST_WINDOW + 0.01)).toBe(true) -- the first left the window
		end)
		it("kind: help stays help, zombie beats prompt, prompt = item, else spot", function()
			expect(L.kind("help", true, true)).toBe("help")
			expect(L.kind("auto", true, true)).toBe("zombie")
			expect(L.kind("auto", false, true)).toBe("item")
			expect(L.kind("auto", false, false)).toBe("spot")
		end)
		it("label is cut and cleaned; text uses the label or the kind's word", function()
			expect(L.label(nil)).toBe("")
			expect(#L.label(string.rep("a", 60)) <= C.LABEL_MAX + 2).toBe(true)
			expect(L.label("Wall\ngun")).toBe("Wallgun")
			expect(L.text("zombie", "")).toBe("☠ ZOMBIE")
			expect(L.text("item", "Door")).toBe("★ Door")
			expect(L.lifetime("help")).toBe(C.HELP_LIFETIME)
		end)
	end)
end
