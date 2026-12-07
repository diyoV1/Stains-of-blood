--!strict
-- Unit tests for implementation/shared/GunStats.luau (D-121 gunsmith stat bars).

local TestHarness = require("../TestHarness")
local GunStats = require("../../implementation/shared/GunStats")
local Att = require("../../implementation/shared/AttachmentConfig")
local WeaponConfig = require("../../implementation/shared/WeaponConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = Att.logic
	local rifle = WeaponConfig.get("bastion_ar") :: any

	describe("GunStats", function()
		it("gives all 8 scores, every one positive", function()
			local s = GunStats.of(rifle)
			for _, k in GunStats.ORDER do
				expect(s[k] ~= nil and s[k] > 0).toBe(true)
				expect(GunStats.NAMES[k] ~= nil).toBe(true)
			end
		end)
		it("attachments move the right bars the right way", function()
			local base = GunStats.of(rifle)
			local function d(id: string, k: string): number
				return GunStats.delta(base[k], GunStats.of(L.apply(rifle, { id }))[k])
			end
			expect(d("long_mag", "ammo") > 0).toBe(true)
			expect(d("long_mag", "handling") < 0).toBe(true)
			expect(d("heavy_stock", "control") > 0).toBe(true)
			expect(d("long_barrel", "range") > 0).toBe(true)
			expect(d("rapid_barrel", "rate") > 0).toBe(true)
			expect(d("long_glass", "accuracy") > 0).toBe(true)
			expect(d("snap_grip", "handling") > 0).toBe(true)
			expect(d("glide_stock", "mobility") > 0).toBe(true)
			expect(d("hollow_rounds", "damage") > 0).toBe(true)
		end)
		it("bars stay in 0..1, deltas are signed percents", function()
			expect(GunStats.bar(10, 10) <= 1).toBe(true)
			expect(GunStats.bar(0, 10) > 0).toBe(true)
			expect(GunStats.bar(5, 0)).toBe(0)
			expect(GunStats.delta(100, 112)).toBe(12)
			expect(GunStats.delta(100, 75)).toBe(-25)
			expect(GunStats.delta(0, 5)).toBe(0)
		end)
	end)
end
