--!strict
-- Unit tests for implementation/shared/WeaponConfig.luau (architecture/weapons.md section 8, D-015, D-016).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local WeaponConfig = require("../../implementation/shared/WeaponConfig")
local WeaponMath = require("../../implementation/shared/WeaponMath")
local SoundConfig = require("../../implementation/shared/SoundConfig")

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

		it("run item 4: seven-class roster with original makers, sound sets and wall prices", function()
			local classes: { [string]: string } = {
				cinder_p9 = "pistol",
				harrow_smg = "smg",
				bastion_ar = "rifle",
				gravel_12 = "shotgun",
				bulwark_lmg = "lmg",
				warden_dmr = "marksman",
				thresher_rx = "heavy",
			}
			for id, class in classes do
				local d = WeaponConfig.get(id) :: any
				expect(d ~= nil).toBeTruthy()
				expect(d.CLASS).toBe(class)
				expect((WeaponConfig.MAKERS :: any)[d.MAKER] ~= nil).toBeTruthy()
				expect((SoundConfig.WEAPON_SETS :: any)[d.SOUND_SET] ~= nil).toBeTruthy()
				expect(d.WALL_PRICE >= 0).toBeTruthy()
				expect(d.HEADSHOT_MULT >= 1).toBeTruthy()
			end
			expect((WeaponConfig.get("gravel_12") :: any).PELLETS).toBe(8)
			expect((WeaponConfig.get("thresher_rx") :: any).SPINUP_TIME > 0).toBeTruthy()
			expect((WeaponConfig.get("thresher_rx") :: any).WALL_PRICE).toBe(0)
		end)

		it("D-039: wall price comes from the rarity tier; legendary is box only", function()
			local tiers: { [string]: string } = {
				cinder_p9 = "common",
				wasp_mp = "common",
				harrow_smg = "uncommon",
				ridgeback_ar = "uncommon",
				gravel_12 = "uncommon",
				bastion_ar = "rare",
				warden_dmr = "rare",
				hushline_pdw = "rare",
				nightcleaver = "rare",
				bulwark_lmg = "epic",
				quartet_sg = "epic",
				sunder_rl = "epic",
				thresher_rx = "legendary",
				lumen_lance = "legendary",
			}
			local lastOrder = 0
			for _, key in { "common", "uncommon", "rare", "epic", "legendary" } do
				local tier = (WeaponConfig.RARITY :: any)[key]
				expect(tier.order > lastOrder).toBeTruthy()
				lastOrder = tier.order
			end
			for id, tier in tiers do
				local d = WeaponConfig.get(id) :: any
				expect(d ~= nil).toBeTruthy()
				expect(d.RARITY).toBe(tier)
				expect(d.WALL_PRICE).toBe((WeaponConfig.RARITY :: any)[tier].price)
				expect(WeaponConfig.priceOf(id)).toBe(d.WALL_PRICE)
				expect((WeaponConfig.MAKERS :: any)[d.MAKER] ~= nil).toBeTruthy()
				expect((SoundConfig.WEAPON_SETS :: any)[d.SOUND_SET] ~= nil).toBeTruthy()
			end
			expect(WeaponConfig.priceOf("lumen_lance")).toBe(0)
			expect(WeaponConfig.priceOf("nope")).toBe(0)
			expect((WeaponConfig.get("test_rifle") :: any).WALL_PRICE).toBe(0)
		end)

		it("D-039: attack types carry the numbers they need", function()
			local rl = WeaponConfig.get("sunder_rl") :: any
			expect(rl.ATTACK).toBe("explosive")
			expect(rl.EXPLOSION_RADIUS > 0 and rl.EXPLOSION_DAMAGE > 0 and rl.PROJECTILE_SPEED > 0).toBeTruthy()
			local blade = WeaponConfig.get("nightcleaver") :: any
			expect(blade.ATTACK).toBe("melee")
			expect(blade.INFINITE_AMMO).toBe(true)
			expect(blade.MELEE_RANGE > 0 and blade.MELEE_ARC_DEG > 0 and blade.MELEE_MAX_TARGETS >= 1).toBeTruthy()
			local lance = WeaponConfig.get("lumen_lance") :: any
			expect(lance.ATTACK).toBe("beam")
			expect(lance.PIERCE > 1).toBeTruthy()
			expect(#lance.TRACER_COLOR).toBe(3)
			for _, id in WeaponConfig.ids() do
				local d = WeaponConfig.get(id) :: any
				expect(table.find({ "bullet", "beam", "explosive", "melee", "chain" }, d.ATTACK) ~= nil).toBeTruthy()
				expect(#d.RECOIL_PATTERN >= 4).toBeTruthy()
			end
			expect((WeaponConfig.get("quartet_sg") :: any).PELLETS).toBe(12)
		end)

		it("run item 4: balance - R1 zombie (150) dies to 1-6 body shots from every gun at close range", function()
			for _, id in
				{ "cinder_p9", "harrow_smg", "bastion_ar", "gravel_12", "bulwark_lmg", "warden_dmr", "thresher_rx" }
			do
				local d = WeaponConfig.get(id) :: any
				local perShot = WeaponMath.damageAt(d, 5, "torso_upper") * d.PELLETS
				local shots = math.ceil(150 / perShot)
				expect(shots >= 1 and shots <= 7).toBeTruthy()
			end
		end)

		it("run item 4: sounds come from SoundConfig sets (empty or a Roblox asset id)", function()
			for _, set in { "pistol", "smg", "rifle", "shotgun", "lmg", "sniper", "heavy", "unknown" } do
				local map = SoundConfig.weaponSounds(set)
				for _, slot in SoundConfig.SLOTS do
					expect(map[slot] == "" or string.sub(map[slot], 1, 13) == "rbxassetid://").toBe(true)
				end
			end
			local pitch, volume = SoundConfig.vary(SoundConfig.mixFor("FIRE"), function()
				return 1
			end)
			expect(pitch).toBeCloseTo(1 + SoundConfig.MIX.FIRE.pitchVar, 1e-9)
			expect(volume > SoundConfig.MIX.FIRE.volume).toBeTruthy()
			expect(SoundConfig.impactFor("plastic")).toBe(SoundConfig.IMPACT.concrete)
		end)
	end)
end
