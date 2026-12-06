--!strict
-- Unit tests for implementation/shared/CreditsConfig.luau (next-steps #17) and the new gun animations
-- (WeaponConfig TIMELINE_FIRE / RELOAD_SOUNDS, gun animations pass 2026-12-04).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local CreditsConfig = require("../../implementation/shared/CreditsConfig")
local WeaponConfig = require("../../implementation/shared/WeaponConfig")
local WeaponAnim = require("../../implementation/shared/WeaponAnim")
local WeaponMath = require("../../implementation/shared/WeaponMath")
local RoundFormulas = require("../../implementation/shared/RoundFormulas")
local Config = require("../../implementation/shared/Config")

local IDS = {
	"test_rifle",
	"test_pistol",
	"cinder_p9",
	"ember_38",
	"harrow_smg",
	"bastion_ar",
	"gravel_12",
	"wasp_mp",
	"ridgeback_ar",
	"hushline_pdw",
	"quartet_sg",
	"sunder_rl",
	"nightcleaver",
	"lumen_lance",
	"arc_caster",
	"bone_lance",
	"isotope_launcher",
}
local function allDefs(): { WeaponConfig.WeaponDef }
	local out = {}
	for _, id in IDS do
		local d = WeaponConfig.get(id)
		assert(d, "unknown weapon id " .. id)
		table.insert(out, d)
	end
	return out
end

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("CreditsConfig", function()
		it("has a title, author, known licence and source on every line", function()
			local count = 0
			for _, section in CreditsConfig.SECTIONS do
				expect(#section.heading > 0).toBeTruthy()
				for _, line in section.lines do
					count += 1
					expect(#line.title > 0 and #line.author > 0 and #line.source > 0).toBeTruthy()
					expect(CreditsConfig.LICENCE_URLS[line.licence] ~= nil).toBeTruthy()
				end
			end
			expect(count >= 10).toBeTruthy()
		end)
		it("formats a line with the licence URL", function()
			local s = CreditsConfig.format(CreditsConfig.SECTIONS[1].lines[1])
			expect(string.find(s, "creativecommons.org", 1, true) ~= nil).toBeTruthy()
			expect(table.isfrozen(CreditsConfig.SECTIONS)).toBeTruthy()
		end)
	end)

	describe("Gun animations", function()
		it("gives the pump shotgun, katana and break-action their own per-shot animation", function()
			for _, id in { "gravel_12", "nightcleaver", "quartet_sg" } do
				local d = WeaponConfig.get(id)
				assert(d, id)
				expect(d.TIMELINE_FIRE ~= nil and (d.FIRE_ANIM_TIME or 0) > 0).toBeTruthy()
			end
		end)
		it("plays reload sound cues in time order, inside the reload", function()
			for _, d in allDefs() do
				for _, cues in { d.RELOAD_SOUNDS, d.RELOAD_EMPTY_SOUNDS } do
					if cues then
						local last = 0
						for _, c in cues do
							expect(c.t >= last and c.t <= 1).toBeTruthy()
							expect(c.slot == "MAG_OUT" or c.slot == "MAG_IN" or c.slot == "BOLT").toBeTruthy()
							last = c.t
						end
					end
				end
			end
		end)
		it("ends every reload and fire animation back at rest", function()
			for _, d in allDefs() do
				for _, tl in { d.TIMELINE_RELOAD, d.TIMELINE_RELOAD_EMPTY, d.TIMELINE_FIRE } do
					if tl then
						local p = WeaponAnim.sample(tl, 1)
						expect(math.abs(p.px) + math.abs(p.py) + math.abs(p.rx) + math.abs(p.rz) < 1e-6).toBeTruthy()
						expect(math.abs(p.magY) < 1e-6 and p.magVis == 1 and math.abs(p.boltZ) < 1e-6).toBeTruthy()
					end
				end
			end
		end)
	end)

	describe("Starter revolver (owner rule 2026-12-04)", function()
		local F = RoundFormulas.new(Config)
		local function shotsToKill(round: number, dist: number, loc: string): number
			local d = WeaponConfig.get("ember_38")
			assert(d)
			return math.ceil(F.zombieHealth(round) / WeaponMath.damageAt(d, dist, loc))
		end
		it("is the starting gun", function()
			expect(WeaponConfig.START_LOADOUT[1]).toBe("ember_38")
		end)
		it("kills in 1 shot on round 1 and 2 shots on round 2, body or legs, close or far", function()
			for _, dist in { 1, 40, 200 } do
				for _, loc in { "torso", "other", "legs" } do
					expect(shotsToKill(1, dist, loc)).toBe(1)
					expect(shotsToKill(2, dist, loc)).toBe(2)
				end
			end
		end)
	end)
end
