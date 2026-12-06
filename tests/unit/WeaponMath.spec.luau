--!strict
-- Unit tests for implementation/shared/WeaponMath.luau (architecture/weapons.md section 14 test plan).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local Config = require("../../implementation/shared/Config")
local RoundFormulas = require("../../implementation/shared/RoundFormulas")
local WeaponConfig = require("../../implementation/shared/WeaponConfig")
local WeaponMath = require("../../implementation/shared/WeaponMath")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local def = WeaponConfig.get("test_rifle") :: any
	local formulas = RoundFormulas.new(Config)

	-- deterministic generator for the cone tests
	local function lcg(seed: number): () -> number
		local s = seed
		return function()
			s = (s * 1664525 + 1013904223) % 4294967296
			return s / 4294967296
		end
	end

	local function recoilOf(shots: number): (WeaponMath.RecoilState, number)
		local st = WeaponMath.newRecoil()
		local total = 0
		for _ = 1, shots do
			local p
			st, p = WeaponMath.recoilStep(st, def, false, nil)
			total += p
		end
		return st, total
	end

	describe("WeaponMath.fireBucket", function()
		it("never accepts more than RPM/60 * t + burst over 10 s of 100x spam", function()
			local b = WeaponMath.newBucket(def, 0)
			local accepted = 0
			for i = 0, 10000 do
				local ok
				b, ok = WeaponMath.fireBucket(b, i * 0.001, def) -- 1000 attempts per second
				if ok then
					accepted += 1
				end
			end
			expect(accepted <= def.RPM / 60 * 10 + def.FIRE_BURST_TOLERANCE).toBeTruthy()
			expect(accepted >= def.RPM / 60 * 10 - 1).toBeTruthy() -- a full-rate stream is not starved
		end)

		it("accepts exactly the burst tolerance at one instant, then refuses", function()
			local b = WeaponMath.newBucket(def, 5)
			local results = {}
			for i = 1, 5 do
				local ok
				b, ok = WeaponMath.fireBucket(b, 5, def)
				results[i] = ok
			end
			expect(results).toEqual({ true, true, true, false, false })
		end)

		it("accepts a steady 600 RPM stream jittered by 20 ms with no rejection for 5 minutes", function()
			local rand = lcg(7)
			local b = WeaponMath.newBucket(def, 0)
			local rejected = 0
			for i = 1, 3000 do
				local ok
				b, ok = WeaponMath.fireBucket(b, i * 0.1 + (rand() - 0.5) * 0.04, def)
				if not ok then
					rejected += 1
				end
			end
			expect(rejected).toBe(0)
		end)

		it("recovers one shot per 60/RPM seconds after the bucket is empty", function()
			local b = WeaponMath.newBucket(def, 0)
			for _ = 1, 3 do
				b = WeaponMath.fireBucket(b, 0, def)
			end
			local ok1
			b, ok1 = WeaponMath.fireBucket(b, 0.05, def)
			expect(ok1).toBe(false)
			local ok2
			b, ok2 = WeaponMath.fireBucket(b, 0.1, def)
			expect(ok2).toBe(true)
		end)

		it("does not store more than the capacity after a long pause", function()
			local b = WeaponMath.newBucket(def, 0)
			b = WeaponMath.fireBucket(b, 100, def)
			expect(b.tokens <= def.FIRE_BURST_TOLERANCE - 1 + 1e-9).toBeTruthy()
		end)
	end)

	describe("WeaponMath damage", function()
		it("falloff endpoints: full to 40, 0.6 from 120, linear between", function()
			expect(WeaponMath.falloff(def, 0)).toBe(1)
			expect(WeaponMath.falloff(def, 40)).toBe(1)
			expect(WeaponMath.falloff(def, 80)).toBeCloseTo(0.8, 1e-9)
			expect(WeaponMath.falloff(def, 120)).toBe(0.6)
			expect(WeaponMath.falloff(def, 500)).toBe(0.6)
		end)

		it("damageAt per hit location (no falloff)", function()
			expect(WeaponMath.damageAt(def, 10, "torso_upper")).toBe(30)
			expect(WeaponMath.damageAt(def, 10, "head")).toBe(60)
			expect(WeaponMath.damageAt(def, 10, "other")).toBe(30)
		end)

		it("damageAt applies falloff, rounds to whole points and never goes below 1", function()
			expect(WeaponMath.damageAt(def, 80, "torso_upper")).toBe(24)
			expect(WeaponMath.damageAt(def, 200, "head")).toBe(36)
			local weak = {
				DAMAGE = 0.1,
				HEADSHOT_MULT = 2,
				LIMB_MULT = 1,
				FALLOFF_START = 1,
				FALLOFF_END = 2,
				FALLOFF_MIN_MULT = 0.5,
			}
			expect(WeaponMath.damageAt(weak, 0, "torso_upper")).toBe(1)
		end)

		it("locationOf maps every R6 part", function()
			expect(WeaponMath.locationOf("Head")).toBe("head")
			expect(WeaponMath.locationOf("Torso")).toBe("torso_upper")
			expect(WeaponMath.locationOf("HumanoidRootPart")).toBe("torso_upper")
			for _, name in { "Left Arm", "Right Arm", "Left Leg", "Right Leg", "Handle", "" } do
				expect(WeaponMath.locationOf(name)).toBe("other")
			end
		end)

		it("pelletDirs: deterministic per shot id, unit length, inside the spread cone (run item 4)", function()
			local def = { PELLETS = 8, PELLET_SPREAD = 4.5 }
			local dir = { x = 0, y = 0, z = -1 }
			local a = WeaponMath.pelletDirs(dir, def, 7)
			local b = WeaponMath.pelletDirs(dir, def, 7)
			local c = WeaponMath.pelletDirs(dir, def, 8)
			expect(#a).toBe(8)
			expect(a[1]).toBe(dir)
			for i, p in a do
				expect(math.sqrt(p.x * p.x + p.y * p.y + p.z * p.z)).toBeCloseTo(1, 1e-9)
				local angle = math.deg(math.acos(math.clamp(-p.z, -1, 1)))
				expect(angle <= 4.5 + 1e-6).toBeTruthy()
				expect(p.x).toBe(b[i].x)
			end
			expect(a[2].x ~= c[2].x).toBeTruthy()
			expect(#WeaponMath.pelletDirs(dir, { PELLETS = 1, PELLET_SPREAD = 0 }, 1)).toBe(1)
			local up = WeaponMath.pelletDirs({ x = 0, y = 1, z = 0 }, def, 3)
			expect(#up).toBe(8)
		end)

		it("bestHitKind ranks pellet results", function()
			expect(WeaponMath.bestHitKind({ "hit", "head", "hit" })).toBe("head")
			expect(WeaponMath.bestHitKind({ "hit", "kill" })).toBe("kill")
			expect(WeaponMath.bestHitKind({ "kill", "headkill" })).toBe("headkill")
			expect(WeaponMath.bestHitKind({})).toBeNil()
		end)

		it("locationOf maps the zombie hitboxes (run item 2)", function()
			expect(WeaponMath.locationOf("Hitbox_Head")).toBe("head")
			expect(WeaponMath.locationOf("Hitbox_Torso")).toBe("torso_upper")
			expect(WeaponMath.locationOf("Hitbox_LegL")).toBe("legs")
			expect(WeaponMath.locationOf("Hitbox_LegR")).toBe("legs")
			expect(WeaponMath.locationOf("Hitbox_ArmL")).toBe("other")
			local def = {
				DAMAGE = 100,
				HEADSHOT_MULT = 2,
				LIMB_MULT = 0.75,
				FALLOFF_START = 10,
				FALLOFF_END = 20,
				FALLOFF_MIN_MULT = 0.5,
			}
			expect(WeaponMath.damageAt(def, 0, "legs")).toBe(75)
		end)

		it("hitKind combines location and kill", function()
			expect(WeaponMath.hitKind("torso_upper", false)).toBe("hit")
			expect(WeaponMath.hitKind("other", false)).toBe("hit")
			expect(WeaponMath.hitKind("head", false)).toBe("head")
			expect(WeaponMath.hitKind("torso_upper", true)).toBe("kill")
			expect(WeaponMath.hitKind("head", true)).toBe("headkill")
		end)

		it("section 9 TTK table regression: shots to kill against the research health curve", function()
			local expected = {
				[1] = { 150, 5, 3 },
				[5] = { 550, 19, 10 },
				[10] = { 1045, 35, 18 },
				[20] = { 2701, 91, 46 },
			}
			for round, row in expected do
				local health = formulas.zombieHealth(round)
				expect(health).toBe(row[1])
				expect(math.ceil(health / WeaponMath.damageAt(def, 0, "torso_upper"))).toBe(row[2])
				expect(math.ceil(health / WeaponMath.damageAt(def, 0, "head"))).toBe(row[3])
			end
			expect((5 - 1) * 60 / def.RPM).toBeCloseTo(0.4, 1e-9) -- R1 body TTK
		end)
	end)

	describe("WeaponMath spread and cone", function()
		local function ctx(
			ads: number,
			bloom: number,
			speed: number,
			air: boolean,
			crouch: boolean
		): WeaponMath.SpreadCtx
			return { adsAlpha = ads, bloom = bloom, speed01 = speed, airborne = air, crouched = crouch }
		end

		it("hip, ADS and the bloom clamp", function()
			expect(WeaponMath.spreadDeg(def, ctx(0, 0, 0, false, false))).toBe(2.5)
			expect(WeaponMath.spreadDeg(def, ctx(1, 0, 0, false, false))).toBeCloseTo(0.3, 1e-9)
			expect(WeaponMath.spreadDeg(def, ctx(0, 99, 0, false, false))).toBe(5.5)
		end)

		it("composes bloom + movement + air, then the crouch multiplier", function()
			expect(WeaponMath.spreadDeg(def, ctx(0, 1, 1, true, false))).toBeCloseTo(2.5 + 1 + 1.5 + 4, 1e-9)
			expect(WeaponMath.spreadDeg(def, ctx(0, 1, 1, true, true))).toBeCloseTo((2.5 + 1 + 1.5 + 4) * 0.7, 1e-9)
		end)

		it("bloom grows per shot up to the max and decays to zero", function()
			local b = 0
			for _ = 1, 20 do
				b = WeaponMath.bloomStep(b, def)
			end
			expect(b).toBe(3)
			expect(WeaponMath.bloomDecay(3, def, 0.25)).toBeCloseTo(1, 1e-9)
			expect(WeaponMath.bloomDecay(1, def, 5)).toBe(0)
		end)

		it("sampleCone returns unit vectors inside the cone, using the whole cone; 0 degrees gives dir", function()
			local rand = lcg(42)
			local dir = { x = 0.3, y = -0.5, z = -0.8 }
			local len = math.sqrt(0.09 + 0.25 + 0.64)
			local u = { x = dir.x / len, y = dir.y / len, z = dir.z / len }
			local maxAngle = 0
			for _ = 1, 2000 do
				local s = WeaponMath.sampleCone(dir, 3, rand)
				expect(math.abs(math.sqrt(s.x * s.x + s.y * s.y + s.z * s.z) - 1) < 1e-9).toBeTruthy()
				local angle = math.deg(math.acos(math.clamp(s.x * u.x + s.y * u.y + s.z * u.z, -1, 1)))
				maxAngle = math.max(maxAngle, angle)
			end
			expect(maxAngle <= 3 + 1e-6).toBeTruthy()
			expect(maxAngle > 2.7).toBeTruthy()
			local exact = WeaponMath.sampleCone(dir, 0, rand)
			expect(exact.x).toBeCloseTo(u.x, 1e-9)
			expect(exact.y).toBeCloseTo(u.y, 1e-9)
			expect(exact.z).toBeCloseTo(u.z, 1e-9)
		end)

		it("sampleCone works for a straight up direction", function()
			local s = WeaponMath.sampleCone({ x = 0, y = 1, z = 0 }, 2, lcg(1))
			expect(s.y > 0.99).toBeTruthy()
		end)
	end)

	describe("WeaponMath recoil", function()
		it("walks the pattern then cycles the last 4 entries", function()
			expect(WeaponMath.patternIndex(def, 1)).toBe(1)
			expect(WeaponMath.patternIndex(def, 10)).toBe(10)
			expect(WeaponMath.patternIndex(def, 11)).toBe(7)
			expect(WeaponMath.patternIndex(def, 14)).toBe(10)
			expect(WeaponMath.patternIndex(def, 15)).toBe(7)
		end)

		it("kicks follow the pattern; ADS scales them; jitter stays bounded", function()
			local st = WeaponMath.newRecoil()
			local pitch, yaw
			st, pitch, yaw = WeaponMath.recoilStep(st, def, false, nil)
			expect(pitch).toBe(0.6)
			expect(yaw).toBe(0)
			st, pitch, yaw = WeaponMath.recoilStep(st, def, true, nil)
			expect(pitch).toBeCloseTo(0.7 * 0.7, 1e-9)
			expect(yaw).toBeCloseTo(0.15 * 0.7, 1e-9)
			local rand = lcg(3)
			for _ = 1, 50 do
				local _, p = WeaponMath.recoilStep(WeaponMath.newRecoil(), def, false, rand)
				expect(math.abs(p - 0.6) <= def.RECOIL_JITTER + 1e-9).toBeTruthy()
			end
		end)

		it("hands back RECOVERY_FRACTION of the accumulated pitch, only after the delay", function()
			local st, total = recoilOf(10)
			local early
			st, early = WeaponMath.recoilRecover(st, def, 0.05)
			expect(early).toBe(0)
			local returned = 0
			for _ = 1, 600 do
				local r
				st, r = WeaponMath.recoilRecover(st, def, 1 / 60)
				returned += r
			end
			expect(returned).toBeCloseTo(0.7 * total, 1e-3)
		end)

		it("restarts the pattern after RECOIL_RESET_TIME without firing", function()
			local st = recoilOf(5)
			expect(st.shots).toBe(5)
			st = WeaponMath.recoilRecover(st, def, 0.6)
			expect(st.shots).toBe(0)
		end)

		it("pulling the view down counts toward the recovery (no double correction)", function()
			local st, total = recoilOf(10)
			st = WeaponMath.recoilCompensate(st, 2)
			local returned = 0
			for _ = 1, 600 do
				local r
				st, r = WeaponMath.recoilRecover(st, def, 1 / 60)
				returned += r
			end
			expect(returned).toBeCloseTo(0.7 * total - 2, 1e-3)
			-- a huge pull-down never makes the recovery negative
			local st2 = WeaponMath.recoilCompensate(recoilOf(1), 50)
			local _, r2 = WeaponMath.recoilRecover(st2, def, 1)
			expect(r2).toBe(0)
		end)
	end)

	describe("WeaponMath.reloadResult", function()
		it("fills the magazine from the reserve", function()
			local mag, reserve = WeaponMath.reloadResult(10, 120, 30)
			expect(mag).toBe(30)
			expect(reserve).toBe(100)
		end)

		it("partial reserve", function()
			local mag, reserve = WeaponMath.reloadResult(0, 12, 30)
			expect(mag).toBe(12)
			expect(reserve).toBe(0)
		end)

		it("empty reserve and full magazine change nothing", function()
			local m1, r1 = WeaponMath.reloadResult(7, 0, 30)
			expect(m1).toBe(7)
			expect(r1).toBe(0)
			local m2, r2 = WeaponMath.reloadResult(30, 50, 30)
			expect(m2).toBe(30)
			expect(r2).toBe(50)
		end)

		it("never creates or destroys rounds", function()
			for mag = 0, 30 do
				for _, reserve in { 0, 1, 5, 29, 30, 120 } do
					local m, r = WeaponMath.reloadResult(mag, reserve, 30)
					expect(m + r).toBe(mag + reserve)
					expect(m <= 30).toBeTruthy()
				end
			end
		end)
	end)

	describe("WeaponMath.validateFireArgs", function()
		local o = { x = 1, y = 2, z = 3 }
		local d = { x = 0, y = 0, z = -1 }
		local function reason(origin: any, dir: any, id: number, last: number, claim: number?): string
			local ok, why = WeaponMath.validateFireArgs(origin, dir, id, last, def, claim)
			return if ok then "ok" else why
		end

		it("accepts a good shot with and without a claim", function()
			expect(reason(o, d, 1, 0, nil)).toBe("ok")
			expect(reason(o, d, 8, 0, 12)).toBe("ok")
		end)

		it("rejects NaN, inf and huge components", function()
			local nan = 0 / 0
			expect(reason({ x = nan, y = 0, z = 0 }, d, 1, 0, nil)).toBe("origin_invalid")
			expect(reason({ x = math.huge, y = 0, z = 0 }, d, 1, 0, nil)).toBe("origin_invalid")
			expect(reason({ x = 1e9, y = 0, z = 0 }, d, 1, 0, nil)).toBe("origin_invalid")
			expect(reason(o, { x = nan, y = 0, z = -1 }, 1, 0, nil)).toBe("direction_invalid")
			expect(reason(o, { x = -math.huge, y = 0, z = -1 }, 1, 0, nil)).toBe("direction_invalid")
		end)

		it("rejects non-unit directions (length 1000, zero, 1.02) but allows 1.005", function()
			expect(reason(o, { x = 0, y = 0, z = -1000 }, 1, 0, nil)).toBe("direction_not_unit")
			expect(reason(o, { x = 0, y = 0, z = 0 }, 1, 0, nil)).toBe("direction_not_unit")
			expect(reason(o, { x = 0, y = 0, z = -1.02 }, 1, 0, nil)).toBe("direction_not_unit")
			expect(reason(o, { x = 0, y = 0, z = -1.005 }, 1, 0, nil)).toBe("ok")
		end)

		it("rejects replayed, decreasing, gapped and fractional shot ids", function()
			expect(reason(o, d, 5, 5, nil)).toBe("shot_id_replay")
			expect(reason(o, d, 3, 5, nil)).toBe("shot_id_replay")
			expect(reason(o, d, 1006, 6, nil)).toBe("shot_id_gap")
			expect(reason(o, d, 9, 0, nil)).toBe("shot_id_gap")
			expect(reason(o, d, 1.5, 0, nil)).toBe("shot_id_invalid")
			expect(reason(o, d, 0 / 0, 0, nil)).toBe("shot_id_invalid")
			expect(reason(o, d, math.huge, 0, nil)).toBe("shot_id_invalid")
		end)

		it("rejects a malformed claim", function()
			expect(reason(o, d, 1, 0, 0)).toBe("claim_invalid")
			expect(reason(o, d, 1, 0, -4)).toBe("claim_invalid")
			expect(reason(o, d, 1, 0, 2.5)).toBe("claim_invalid")
		end)

		it("origin allowance grows with ping up to the cap", function()
			expect(WeaponMath.originAllowance(def, 0)).toBe(4)
			expect(WeaponMath.originAllowance(def, 0.1)).toBeCloseTo(8, 1e-9)
			expect(WeaponMath.originAllowance(def, 9)).toBeCloseTo(24, 1e-9)
			expect(WeaponMath.originAllowance(def, -1)).toBe(4)
		end)
	end)

	describe("WeaponMath feel helpers", function()
		it("approachAlpha takes ADS_TIME for a full swing and clamps", function()
			local a = 0
			for _ = 1, 10 do
				a = WeaponMath.approachAlpha(a, true, 0.02, def.ADS_TIME)
			end
			expect(a).toBeCloseTo(1, 1e-9)
			expect(WeaponMath.approachAlpha(0.5, true, 1, 0.2)).toBe(1)
			expect(WeaponMath.approachAlpha(0.5, false, 1, 0.2)).toBe(0)
		end)

		it("ADS sensitivity scale is tan(ads/2)/tan(base/2)", function()
			expect(WeaponMath.adsSensitivityScale(70, 70)).toBeCloseTo(1, 1e-9)
			expect(WeaponMath.adsSensitivityScale(70, 55)).toBeCloseTo(
				math.tan(math.rad(27.5)) / math.tan(math.rad(35)),
				1e-9
			)
			expect(WeaponMath.adsSensitivityScale(70, 55) < 1).toBeTruthy()
		end)

		it("adsMoveMult blends from full speed at hip to the gun's ADS walk speed, capped", function()
			expect(WeaponMath.adsMoveMult(0.6, 0)).toBe(1)
			expect(WeaponMath.adsMoveMult(0.6, 1)).toBeCloseTo(0.6, 1e-9)
			expect(WeaponMath.adsMoveMult(0.6, 0.5)).toBeCloseTo(0.8, 1e-9)
			expect(WeaponMath.adsMoveMult(1.4, 1)).toBe(1) -- never faster than walking
			expect(WeaponMath.adsMoveMult(0 / 0, 1)).toBe(1)
		end)

		it("springStep converges to the target and stays stable on a long frame", function()
			local pos, vel = 0, 0
			for _ = 1, 120 do
				pos, vel = WeaponMath.springStep(pos, vel, 1, def.VM_SWAY_FREQ, def.VM_SWAY_DAMP, 1 / 60)
			end
			expect(pos).toBeCloseTo(1, 1e-3)
			local p2 = WeaponMath.springStep(0, 0, 1, def.VM_SWAY_FREQ, def.VM_SWAY_DAMP, 0.1)
			expect(p2 > 0 and p2 < 2).toBeTruthy()
		end)

		it("D-039: explosion damage falls off linearly to the edge and is 0 outside", function()
			local def = { EXPLOSION_RADIUS = 16, EXPLOSION_DAMAGE = 1400, EXPLOSION_MIN_MULT = 0.25 }
			expect(WeaponMath.explosionDamage(def, 0)).toBe(1400)
			expect(WeaponMath.explosionDamage(def, 8)).toBe(875) -- 1400 * (1 + (0.25 - 1) * 0.5)
			expect(WeaponMath.explosionDamage(def, 16)).toBe(350)
			expect(WeaponMath.explosionDamage(def, 16.01)).toBe(0)
			expect(WeaponMath.explosionDamage({ EXPLOSION_RADIUS = 0, EXPLOSION_DAMAGE = 5 }, 0)).toBe(0)
			expect(WeaponMath.explosionDamage(def, 0 / 0)).toBe(0)
			expect(WeaponMath.rocketFlightTime({ PROJECTILE_SPEED = 160 }, 80)).toBeCloseTo(0.5, 1e-9)
			expect(WeaponMath.rocketFlightTime({ PROJECTILE_SPEED = 0 }, 80)).toBe(0)
		end)

		it("D-039: melee arc - range, cone width, point blank always hits", function()
			local def = { MELEE_RANGE = 9, MELEE_ARC_DEG = 100 }
			local eye = { x = 0, y = 5, z = 0 }
			local look = { x = 0, y = 0, z = -1 }
			expect(WeaponMath.inMeleeArc(def, eye, look, { x = 0, y = 3, z = -6 })).toBe(true)
			expect(WeaponMath.inMeleeArc(def, eye, look, { x = 4, y = 3, z = -4 })).toBe(true) -- 45 deg
			expect(WeaponMath.inMeleeArc(def, eye, look, { x = 6, y = 3, z = -3 })).toBe(false) -- 63 deg
			expect(WeaponMath.inMeleeArc(def, eye, look, { x = 0, y = 3, z = 6 })).toBe(false) -- behind
			expect(WeaponMath.inMeleeArc(def, eye, look, { x = 0, y = 3, z = -10 })).toBe(false) -- too far
			expect(WeaponMath.inMeleeArc(def, eye, look, { x = 0.5, y = 3, z = 0.5 })).toBe(true) -- on top
		end)
	end)
end
