--!strict
-- Unit tests for implementation/shared/AttachmentConfig.luau (D-110 weapon kits).

local TestHarness = require("../TestHarness")
local Att = require("../../implementation/shared/AttachmentConfig")
local WeaponConfig = require("../../implementation/shared/WeaponConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local C, L = Att.config, Att.logic
	local rifle = WeaponConfig.get("bastion_ar") :: any
	local pistol = WeaponConfig.get("cinder_p9") :: any
	local shotgun = WeaponConfig.get("gravel_12") :: any

	describe("AttachmentConfig", function()
		it("every attachment has a slot, a price in kills and at least one mod", function()
			for _, a in C.LIST do
				expect(table.find(C.SLOTS, a.slot) ~= nil).toBe(true)
				expect(a.kills > 0).toBe(true)
				expect(next(a.mods) ~= nil).toBe(true)
			end
		end)
		it("only plain bullet guns take kits", function()
			expect(L.takesKits(rifle)).toBe(true)
			expect(L.takesKits(WeaponConfig.get("nightcleaver"))).toBe(false)
			expect(L.takesKits(WeaponConfig.get("sunder_rl"))).toBe(false)
		end)
		it("class rules: no grip on pistols, choke only on shotguns", function()
			expect(L.fits(L.get("fore_grip") :: any, pistol)).toBe(false)
			expect(L.fits(L.get("fore_grip") :: any, rifle)).toBe(true)
			expect(L.fits(L.get("choke") :: any, shotgun)).toBe(true)
			expect(L.fits(L.get("choke") :: any, rifle)).toBe(false)
		end)
		it("clean keeps one per slot, unlocked only, at most 3", function()
			local k = L.clean(rifle, { "pinpoint", "long_glass", "long_mag", "hush_can", "fore_grip", "nope" }, 1000)
			expect(#k).toBe(3)
			expect(k[1]).toBe("pinpoint")
			expect(k[2]).toBe("long_mag")
			expect(k[3]).toBe("hush_can")
			expect(#L.clean(rifle, { "long_glass" }, 10)).toBe(0) -- locked
		end)
		it("toggle swaps within a slot, refuses a 4th and locked ones", function()
			local k = L.toggle(rifle, { "pinpoint" }, "long_glass", true, 1000) :: { string }
			expect(#k).toBe(1)
			expect(k[1]).toBe("long_glass")
			local full = { "pinpoint", "long_mag", "hush_can" }
			expect(L.toggle(rifle, full, "fore_grip", true, 1000)).toBe(nil)
			local off = L.toggle(rifle, full, "long_mag", false, 0) :: { string }
			expect(#off).toBe(2)
			expect(L.toggle(rifle, {}, "heavy_stock", true, 10)).toBe(nil)
		end)
		it("apply multiplies numbers, rounds mags, scales recoil, leaves the original alone", function()
			local d = L.apply(rifle, { "long_mag", "fore_grip" })
			expect(d.MAG_SIZE).toBe(math.floor(rifle.MAG_SIZE * 1.5 + 0.5))
			expect(math.abs(d.RELOAD_TIME - rifle.RELOAD_TIME * 1.15) < 1e-9).toBe(true)
			expect(math.abs(d.RECOIL_PATTERN[1][1] - rifle.RECOIL_PATTERN[1][1] * 0.8) < 1e-9).toBe(true)
			expect(d.id).toBe(rifle.id)
			expect(L.apply(rifle, {})).toBe(rifle)
			local both = L.apply(rifle, { "hush_can", "heavy_stock" })
			expect(math.abs(both.RECOIL_PATTERN[1][1] - rifle.RECOIL_PATTERN[1][1] * 0.9 * 0.85) < 1e-9).toBe(true)
		end)
		it("Glide Stock: every gun slows while aiming, the stock lifts it, never on pistols", function()
			for _, def in { rifle, pistol, shotgun } do
				expect(def.ADS_MOVE_MULT > 0 and def.ADS_MOVE_MULT < 1).toBe(true)
			end
			local g = L.apply(rifle, { "glide_stock" })
			expect(math.abs(g.ADS_MOVE_MULT - rifle.ADS_MOVE_MULT * 1.4) < 1e-9).toBe(true)
			expect(L.fits(L.get("glide_stock") :: any, pistol)).toBe(false)
		end)
		it("Punch Rounds: bullets pass one extra zombie, whole number, not on shotguns", function()
			local d = L.apply(rifle, { "punch_rounds" })
			expect(d.PIERCE).toBe(2)
			expect(L.apply(pistol, { "punch_rounds" }).PIERCE).toBe(2)
			expect(L.fits(L.get("punch_rounds") :: any, shotgun)).toBe(false)
		end)
	end)
end
