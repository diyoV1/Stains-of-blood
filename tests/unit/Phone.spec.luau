--!strict
-- Unit tests for implementation/shared/PhoneConfig.luau (D-104 tracker phone).

local TestHarness = require("../TestHarness")
local C = require("../../implementation/shared/PhoneConfig")

local function v(x: number, y: number, z: number)
	return { X = x, Y = y, Z = z }
end

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = C.logic

	describe("PhoneConfig", function()
		it("picks the lowest priority, then the nearest", function()
			local list = {
				{ position = v(5, 0, 0), label = "altar", priority = 2 },
				{ position = v(50, 0, 0), label = "far item", priority = 1 },
				{ position = v(20, 0, 0), label = "near item", priority = 1 },
			}
			local o = L.pick(list, v(0, 0, 0))
			expect(o and o.label).toBe("near item")
			expect(L.pick({}, v(0, 0, 0))).toBe(nil)
		end)
		it("lists missions once, most urgent first, and follows the chosen one", function()
			local list = {
				{ position = v(5, 0, 0), label = "Bench", priority = 3, mission = "Shield" },
				{ position = v(50, 0, 0), label = "Cell", priority = 1, mission = "Wonder" },
				{ position = v(9, 0, 0), label = "Part", priority = 3, mission = "Shield" },
				{ position = v(2, 0, 0), label = "Altar", priority = 2, mission = "Wonder" },
			}
			local m = L.missions(list)
			expect(#m).toBe(2)
			expect(m[1]).toBe("Wonder")
			expect(m[2]).toBe("Shield")
			local a = L.pick(list, v(0, 0, 0), "Shield")
			expect(a and a.label).toBe("Bench")
			local b = L.pick(list, v(0, 0, 0), "Gone")
			expect(b and b.label).toBe("Cell") -- unknown mission: everything counts
			expect(L.missionOf({ position = v(0, 0, 0), label = "Solo", priority = 1 })).toBe("Solo")
		end)
		it("bearing: ahead 0, right positive, left negative, behind pi", function()
			local look = v(0, 0, -1)
			expect(math.abs(L.bearing(v(0, 0, 0), look, v(0, 0, -10)))).toBeLessThanOrEqual(1e-6)
			expect(math.abs(L.bearing(v(0, 0, 0), look, v(10, 0, 0)) - math.pi / 2)).toBeLessThanOrEqual(1e-6)
			expect(math.abs(L.bearing(v(0, 0, 0), look, v(-10, 0, 0)) + math.pi / 2)).toBeLessThanOrEqual(1e-6)
			expect(math.abs(math.abs(L.bearing(v(0, 0, 0), look, v(0, 0, 10))) - math.pi)).toBeLessThanOrEqual(1e-6)
			-- straight up / down look falls back to -Z, standing on the target gives 0
			expect(math.abs(L.bearing(v(0, 0, 0), v(0, 1, 0), v(0, 0, -5)))).toBeLessThanOrEqual(1e-6)
			expect(L.bearing(v(1, 0, 1), look, v(1, 9, 1))).toBe(0)
		end)
		it("blip is clamped to the rim past the radar range", function()
			local x, y, clamped = L.blip(v(0, 0, 0), v(0, 0, -1), v(0, 0, -C.RADAR_RANGE / 2))
			expect(math.abs(x)).toBeLessThanOrEqual(1e-6)
			expect(math.abs(y - 0.5)).toBeLessThanOrEqual(1e-6)
			expect(clamped).toBe(false)
			local x2, y2, c2 = L.blip(v(0, 0, 0), v(0, 0, -1), v(C.RADAR_RANGE * 3, 0, 0))
			expect(math.abs(x2 - 1)).toBeLessThanOrEqual(1e-6)
			expect(math.abs(y2)).toBeLessThanOrEqual(1e-6)
			expect(c2).toBe(true)
		end)
		it("pings speed up when closer", function()
			expect(L.pingInterval(0)).toBe(C.PING_NEAR)
			expect(L.pingInterval(1e6)).toBe(C.PING_FAR)
			expect(L.pingInterval(60) < L.pingInterval(120)).toBe(true)
		end)
		it("height hint and distance text", function()
			expect(L.heightHint(C.HEIGHT_HINT + 1)).toBe("ABOVE")
			expect(L.heightHint(-C.HEIGHT_HINT - 1)).toBe("BELOW")
			expect(L.heightHint(2)).toBe("")
			expect(L.distanceText(3)).toBe("HERE")
			expect(L.distanceText(33.6)).toBe("34 studs")
		end)
		it("battery drains out, charges away, an empty phone waits for RESTART_AT", function()
			local charge, dead = L.battery(1, true, false, 10)
			expect(math.abs(charge - (1 - 10 * C.DRAIN_PER_SEC))).toBeLessThanOrEqual(1e-9)
			expect(dead).toBe(false)
			charge, dead = L.battery(0.01, true, false, 5)
			expect(charge).toBe(0)
			expect(dead).toBe(true)
			-- dead and still "out": charges, stays dead below RESTART_AT
			charge, dead = L.battery(0, true, true, 1)
			expect(dead).toBe(true)
			charge, dead = L.battery(0, false, true, C.RESTART_AT / C.CHARGE_PER_SEC + 0.01)
			expect(dead).toBe(false)
			charge = L.battery(0.99, false, false, 100)
			expect(charge).toBe(1)
		end)
	end)
end
