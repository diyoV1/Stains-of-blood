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
		it("clean keeps one per slot, unlocked only, at most 5", function()
			local k = L.clean(
				rifle,
				{ "pinpoint", "long_glass", "long_mag", "hush_can", "fore_grip", "laser_dot", "heavy_stock", "nope" },
				1000
			)
			expect(#k).toBe(5)
			expect(k[1]).toBe("pinpoint")
			expect(k[2]).toBe("long_mag")
			expect(k[3]).toBe("hush_can")
			expect(k[5]).toBe("laser_dot")
			expect(#L.clean(rifle, { "long_glass" }, 10)).toBe(0) -- locked
		end)
		it("toggle swaps within a slot, refuses a 6th and locked ones", function()
			local k = L.toggle(rifle, { "pinpoint" }, "long_glass", true, 1000) :: { string }
			expect(#k).toBe(1)
			expect(k[1]).toBe("long_glass")
			local full = { "pinpoint", "long_mag", "hush_can", "laser_dot", "heavy_stock" }
			expect(L.toggle(rifle, full, "fore_grip", true, 1000)).toBe(nil)
			local off = L.toggle(rifle, full, "long_mag", false, 0) :: { string }
			expect(#off).toBe(4)
			expect(L.toggle(rifle, {}, "heavy_stock", true, 10)).toBe(nil)
		end)
		it("apply multiplies numbers, rounds mags, scales recoil, leaves the original alone", function()
			local d = L.apply(rifle, { "long_mag", "fore_grip" })
			expect(d.MAG_SIZE).toBe(math.floor(rifle.MAG_SIZE * 1.5 + 0.5))
			expect(math.abs(d.RELOAD_TIME - rifle.RELOAD_TIME * 1.15) < 1e-9).toBe(true)
			expect(math.abs(d.RECOIL_PATTERN[1][1] - rifle.RECOIL_PATTERN[1][1] * 0.8) < 1e-9).toBe(true)
			expect(math.abs(d.ADS_TIME - rifle.ADS_TIME * 1.05) < 1e-9).toBe(true)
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
			local d = L.apply(rifle, { "punch_rounds", "long_mag" }) -- D-121: different slots now (ROUNDS / MAGAZINE)
			expect(d.PIERCE).toBe(2)
			expect(L.apply(pistol, { "punch_rounds" }).PIERCE).toBe(2)
			expect(L.fits(L.get("punch_rounds") :: any, shotgun)).toBe(false)
		end)
		it("D-121: 9 slots, 40+ attachments, every one a trade-off, the 18 old ids kept", function()
			expect(#C.SLOTS).toBe(9)
			expect(#C.LIST >= 40).toBe(true)
			for _, id in
				{
					"pinpoint",
					"long_glass",
					"hush_can",
					"flash_cage",
					"choke",
					"long_barrel",
					"rapid_barrel",
					"fore_grip",
					"snap_grip",
					"laser_dot",
					"long_mag",
					"quick_mag",
					"deep_pockets",
					"heavy_rounds",
					"punch_rounds",
					"light_stock",
					"heavy_stock",
					"glide_stock",
				}
			do
				expect(L.get(id) ~= nil).toBe(true)
			end
			for _, a in C.LIST do
				local pros, cons = L.prosCons(a)
				if #pros == 0 or #cons == 0 then
					error(a.id .. " needs a pro and a con")
				end
				for field in a.mods do
					if C.MOD_NAMES[field] == nil and field ~= "RELOAD_EMPTY_TIME" then
						error(a.id .. " has an unnamed field " .. field)
					end
				end
			end
		end)
		it("D-121: every slot has something for a rifle; scopes zoom; caps hold", function()
			for _, slot in C.SLOTS do
				local any = false
				for _, a in C.LIST do
					if a.slot == slot and L.fits(a, rifle) then
						any = true
					end
				end
				expect(any).toBe(true)
			end
			local sniper = WeaponConfig.get("warden_dmr") or rifle
			local g = L.apply(sniper :: any, { "gallows_glass" })
			expect(g.ADS_FOV < sniper.ADS_FOV * 0.5).toBe(true)
			local r = L.apply(rifle, { "iron_brake", "stippled_grip" })
			expect(r.RECOIL_RECOVERY_FRACTION <= 0.98 or r.RECOIL_RECOVERY_FRACTION == rifle.RECOIL_RECOVERY_FRACTION).toBe(
				true
			)
			local pros, cons = L.prosCons(L.get("hunter_sight") :: any)
			expect(table.find(pros, "2.0x zoom") ~= nil).toBe(true)
			expect(#cons).toBe(2)
		end)
		it("D-122: phase-2 effects are found, the second sight changes only the aim", function()
			for _, id in { "cold_eye", "ironwork", "bipod", "bayonet", "blind_light", "cinder_rounds" } do
				local a = L.get(id)
				expect(a ~= nil).toBe(true)
				expect((a :: any).fx ~= nil).toBe(true)
				local pros = L.prosCons(a :: any)
				expect(pros[1]).toBe(C.FX_TEXT[(a :: any).fx])
			end
			expect((L.withFx({ "hush_can", "cinder_rounds" }, "burn") :: any).id).toBe("cinder_rounds")
			expect(L.withFx({ "hush_can" }, "burn")).toBe(nil)
			local main = L.apply(rifle, { "ironwork" })
			local alt = L.apply(rifle, { "ironwork" }, true)
			expect(alt.ADS_FOV > main.ADS_FOV).toBe(true) -- the second sight zooms less
			expect(alt.DAMAGE).toBe(main.DAMAGE)
			expect(alt.RECOIL).toBe(main.RECOIL)
			local same = L.apply(rifle, { "pinpoint" }, true) -- no swap item: alt changes nothing
			expect(same.ADS_FOV).toBe(L.apply(rifle, { "pinpoint" }).ADS_FOV)
		end)
	end)
end
