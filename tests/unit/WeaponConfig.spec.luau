--!strict
-- Unit tests for implementation/shared/WeaponConfig.luau (architecture/weapons.md section 8, D-015, D-016).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local WeaponConfig = require("../../implementation/shared/WeaponConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("WeaponConfig", function()
		it("has the section 8 placeholder stats for the test rifle", function()
			local def = WeaponConfig.get("test_rifle")
			expect(def ~= nil).toBeTruthy()
			local d = def :: any
			expect(d.RPM).toBe(600)
			expect(d.MAG_SIZE).toBe(30)
			expect(d.RESERVE_MAX).toBe(120)
			expect(d.RELOAD_TIME).toBe(2.0)
			expect(d.RELOAD_EMPTY_TIME).toBe(2.5)
			expect(d.DAMAGE).toBe(30)
			expect(d.HEADSHOT_MULT).toBe(2.0)
			expect(d.FALLOFF_START).toBe(40)
			expect(d.FALLOFF_END).toBe(120)
			expect(d.FALLOFF_MIN_MULT).toBe(0.6)
			expect(d.MAX_RANGE).toBe(500)
			expect(d.ADS_FOV).toBe(55)
			expect(d.ADS_TIME).toBe(0.2)
			expect(d.FIRE_BURST_TOLERANCE).toBe(3)
			expect(d.SHOT_ID_MAX_GAP).toBe(8)
			expect(#d.RECOIL_PATTERN).toBe(10)
		end)

		it("recoil pattern stays inside the documented ranges", function()
			local d = WeaponConfig.get("test_rifle") :: any
			for _, entry in d.RECOIL_PATTERN do
				expect(entry[1] >= 0.6 and entry[1] <= 1.0).toBeTruthy()
				expect(entry[2] >= -0.3 and entry[2] <= 0.3).toBeTruthy()
			end
		end)

		it("returns nil for an unknown id and lists the known ids", function()
			expect(WeaponConfig.get("nope")).toBeNil()
			expect(table.find(WeaponConfig.ids(), "test_rifle") ~= nil).toBeTruthy()
			expect(WeaponConfig.get(WeaponConfig.DEFAULT_WEAPON_ID) ~= nil).toBeTruthy()
		end)

		it("default loadout: rifle primary (auto) in slot 1, pistol secondary (semi) in slot 2", function()
			local ids = WeaponConfig.DEFAULT_LOADOUT
			expect(#ids).toBe(2)
			local a = WeaponConfig.get(ids[1]) :: any
			local b = WeaponConfig.get(ids[2]) :: any
			expect(a.SLOT).toBe("primary")
			expect(a.FIRE_MODE).toBe("auto")
			expect(b.SLOT).toBe("secondary")
			expect(b.FIRE_MODE).toBe("semi")
			expect(table.isfrozen(ids)).toBeTruthy()
		end)

		it("D-025: start loadout is the starter sidearm, wall guns exist, ammo costs half", function()
			expect(#WeaponConfig.START_LOADOUT).toBe(1)
			expect(WeaponConfig.get(WeaponConfig.START_LOADOUT[1]) ~= nil).toBeTruthy()
			for _, id in { "cinder_p9", "harrow_smg", "bastion_ar", "warden_dmr" } do
				local d = WeaponConfig.get(id) :: any
				expect(d ~= nil).toBeTruthy()
				expect(d.id).toBe(id)
				expect(d.DAMAGE > 0 and d.MAG_SIZE > 0 and d.RPM > 0).toBeTruthy()
			end
			expect((WeaponConfig.get("warden_dmr") :: any).FIRE_MODE).toBe("semi")
			expect(WeaponConfig.AMMO_COST_SHARE).toBe(0.5)
		end)

		it("every gun has its own empty sound slots", function()
			local a = WeaponConfig.get("harrow_smg") :: any
			local b = WeaponConfig.get("bastion_ar") :: any
			expect(a.SOUNDS ~= b.SOUNDS).toBeTruthy()
			for _, v in a.SOUNDS do
				expect(v).toBe("")
			end
		end)

		it("every weapon has every field the rifle has", function()
			local rifle = WeaponConfig.get("test_rifle") :: any
			for _, id in WeaponConfig.ids() do
				local d = WeaponConfig.get(id) :: any
				for key in rifle do
					expect(d[key] ~= nil).toBeTruthy()
				end
			end
		end)

		it("is deeply frozen", function()
			local d = WeaponConfig.get("test_rifle") :: any
			expect(table.isfrozen(d)).toBeTruthy()
			expect(table.isfrozen(d.RECOIL_PATTERN)).toBeTruthy()
			expect(table.isfrozen(d.RECOIL_PATTERN[1])).toBeTruthy()
			expect(table.isfrozen(d.TIMELINE_RELOAD.keys)).toBeTruthy()
			expect(table.isfrozen(d.VM_HIP_OFFSET)).toBeTruthy()
		end)

		it("sound slots exist and are all empty (D-016: no audio assets)", function()
			local d = WeaponConfig.get("test_rifle") :: any
			local slots = {
				"FIRE",
				"FIRE_TAIL",
				"DRY",
				"MAG_OUT",
				"MAG_IN",
				"BOLT",
				"ADS_IN",
				"ADS_OUT",
				"HIT",
				"HEADSHOT",
				"KILL",
				"SHELL",
			}
			for _, slot in slots do
				expect(d.SOUNDS[slot]).toBe("")
			end
		end)
	end)
end
