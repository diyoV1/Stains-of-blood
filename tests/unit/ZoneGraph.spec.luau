--!strict
-- Unit tests for implementation/shared/ZoneGraph.luau (spawning-and-zones.md: enabled zones, adjacency, fallback).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local ZoneGraph = require("../../implementation/shared/ZoneGraph")

-- start -(door_ab)- yard -(door_bc, one way)-> cellar ; hall is enabled by flag hall_open and has no link.
local function build(): ZoneGraph.ZoneGraph
	return ZoneGraph.new({
		startZoneId = "start",
		zones = {
			{ zoneId = "start", enableFlag = "" },
			{ zoneId = "yard", enableFlag = "door_ab" },
			{ zoneId = "cellar", enableFlag = "door_bc" },
			{ zoneId = "hall", enableFlag = "hall_open" },
			{ zoneId = "annex", enableFlag = "" },
		},
		links = {
			{ zoneA = "start", zoneB = "yard", flag = "door_ab", oneWay = false },
			{ zoneA = "yard", zoneB = "cellar", flag = "door_bc", oneWay = true },
			{ zoneA = "start", zoneB = "annex", flag = "", oneWay = false },
		},
	})
end

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("ZoneGraph", function()
		it("a zone is enabled when it has no flag or its flag is set", function()
			local g = build()
			expect(g.isEnabled("start")).toBeTruthy()
			expect(g.isEnabled("yard")).toBeFalsy()
			g.setFlag("door_ab", true)
			expect(g.isEnabled("yard")).toBeTruthy()
			expect(g.isEnabled("nope")).toBeFalsy()
		end)

		it("D-027: an EnableFlag list enables the zone when ANY listed flag is set", function()
			local g = ZoneGraph.new({
				startZoneId = "start",
				zones = {
					{ zoneId = "start", enableFlag = "" },
					{ zoneId = "street", enableFlag = "d1_open,d3_open" },
				},
				links = {},
			})
			expect(g.isEnabled("street")).toBeFalsy()
			g.setFlag("d3_open", true)
			expect(g.isEnabled("street")).toBeTruthy()
			g.setFlag("d3_open", false)
			g.setFlag("d1_open", true)
			expect(g.isEnabled("street")).toBeTruthy()
		end)

		it("setFlag reports whether the value changed", function()
			local g = build()
			expect(g.setFlag("door_ab", true)).toBeTruthy()
			expect(g.setFlag("door_ab", true)).toBeFalsy()
			expect(g.setFlag("door_ab", false)).toBeTruthy()
			expect(g.hasFlag("door_ab")).toBeFalsy()
		end)

		it("active = occupied enabled zone + its enabled neighbours over open links", function()
			local g = build()
			expect(g.computeActiveList({ "start" })).toEqual({ "annex", "start" })
			g.setFlag("door_ab", true)
			expect(g.computeActiveList({ "start" })).toEqual({ "annex", "start", "yard" })
			expect(g.computeActiveList({ "yard" })).toEqual({ "start", "yard" })
		end)

		it("neighbours are not transitive", function()
			local g = build()
			g.setFlag("door_ab", true)
			g.setFlag("door_bc", true)
			expect(g.computeActiveList({ "start" })).toEqual({ "annex", "start", "yard" })
		end)

		it("one-way links go from A to B only", function()
			local g = build()
			g.setFlag("door_ab", true)
			g.setFlag("door_bc", true)
			expect(g.computeActiveList({ "yard" })).toEqual({ "cellar", "start", "yard" })
			expect(g.computeActiveList({ "cellar" })).toEqual({ "cellar" })
		end)

		it("a link whose flag is unset does not connect, and a flag-enabled zone without links is alone", function()
			local g = build()
			g.setFlag("door_ab", true)
			expect(g.isEnabled("cellar")).toBeFalsy()
			g.setFlag("hall_open", true)
			expect(g.computeActiveList({ "hall" })).toEqual({ "hall" })
		end)

		it("occupied disabled zones are ignored; no valid occupied zone falls back to the start zone", function()
			local g = build()
			expect(g.computeActiveList({ "yard" })).toEqual({ "annex", "start" })
			expect(g.computeActiveList({})).toEqual({ "annex", "start" })
			expect(g.computeActiveList({ "unknown_zone" })).toEqual({ "annex", "start" })
		end)

		it("several occupied zones union their neighbourhoods", function()
			local g = build()
			g.setFlag("door_ab", true)
			g.setFlag("door_bc", true)
			g.setFlag("hall_open", true)
			expect(g.computeActiveList({ "cellar", "hall" })).toEqual({ "cellar", "hall" })
			expect(g.computeActiveList({ "yard", "hall" })).toEqual({ "cellar", "hall", "start", "yard" })
		end)

		it("rejects an unknown start zone or link endpoint", function()
			local ok1 = pcall(ZoneGraph.new, { startZoneId = "x", zones = {}, links = {} })
			expect(ok1).toBeFalsy()
			local ok2 = pcall(ZoneGraph.new, {
				startZoneId = "a",
				zones = { { zoneId = "a", enableFlag = "" } },
				links = { { zoneA = "a", zoneB = "b", flag = "", oneWay = false } },
			})
			expect(ok2).toBeFalsy()
		end)

		it("insideBox tests a local-space point against half the size, boundary inclusive", function()
			expect(ZoneGraph.insideBox(0, 0, 0, 4, 4, 4)).toBeTruthy()
			expect(ZoneGraph.insideBox(2, -2, 2, 4, 4, 4)).toBeTruthy()
			expect(ZoneGraph.insideBox(2.01, 0, 0, 4, 4, 4)).toBeFalsy()
			expect(ZoneGraph.insideBox(0, 0, -2.5, 4, 4, 4)).toBeFalsy()
		end)

		it("filterByZone keeps order and drops inactive zones", function()
			local items = { { zoneId = "a", n = 1 }, { zoneId = "b", n = 2 }, { zoneId = "a", n = 3 } }
			local out = ZoneGraph.filterByZone(items, { a = true }, function(i)
				return i.zoneId
			end)
			expect(#out).toBe(2)
			expect(out[2].n).toBe(3)
		end)
	end)
end
