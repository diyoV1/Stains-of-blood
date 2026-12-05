--!strict
-- Unit tests for implementation/shared/MenuSettings.luau.

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local MenuSettings = require("../../implementation/shared/MenuSettings")
MenuSettings.useKeybinds(require("../../implementation/shared/KeybindConfig"))
local MovementConfig = require("../../implementation/shared/MovementConfig")
local PeekConfig = require("../../implementation/shared/PeekConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("MenuSettings", function()
		it("clamps volume to 0..1 and rounds to 2 decimals", function()
			expect(MenuSettings.clampVolume(-3)).toBe(0)
			expect(MenuSettings.clampVolume(7)).toBe(1)
			expect(MenuSettings.clampVolume(0.456)).toBe(0.46)
		end)

		it("falls back to the default for non-numbers and NaN", function()
			expect(MenuSettings.clampVolume("loud")).toBe(MenuSettings.DEFAULT_VOLUME)
			expect(MenuSettings.clampVolume(nil)).toBe(MenuSettings.DEFAULT_VOLUME)
			expect(MenuSettings.clampVolume(0 / 0)).toBe(MenuSettings.DEFAULT_VOLUME)
		end)

		it("steps volume without float drift and stops at the ends", function()
			local v = 0
			for _ = 1, 10 do
				v = MenuSettings.stepVolume(v, 1)
			end
			expect(v).toBe(1)
			expect(MenuSettings.stepVolume(1, 1)).toBe(1)
			expect(MenuSettings.stepVolume(0, -1)).toBe(0)
			expect(MenuSettings.stepVolume(0.3, -1)).toBe(0.2)
		end)

		it("maps slider fractions to volume", function()
			expect(MenuSettings.volumeFromFraction(0.5)).toBe(0.5)
			expect(MenuSettings.volumeFromFraction(2)).toBe(1)
		end)

		it("normalizes option strings", function()
			expect(MenuSettings.normalizeEffects("Low")).toBe("Low")
			expect(MenuSettings.normalizeEffects("Ultra")).toBe("High")
			expect(MenuSettings.normalizeEffects("Medium")).toBe("Medium")
			expect(MenuSettings.normalizeUiSize("Large")).toBe("Large")
			expect(MenuSettings.normalizeUiSize(5)).toBe("Normal")
		end)

		it("returns UI scales", function()
			expect(MenuSettings.uiScale("Small")).toBe(0.85)
			expect(MenuSettings.uiScale("Normal")).toBe(1)
			expect(MenuSettings.uiScale("Large")).toBe(1.2)
			expect(MenuSettings.uiScale("bogus")).toBe(1)
		end)

		it("scales effect density by effects setting and graphics level", function()
			expect(MenuSettings.effectDensity("High", nil)).toBe(1)
			expect(MenuSettings.effectDensity("High", 0)).toBe(1)
			expect(MenuSettings.effectDensity("High", 8)).toBe(1)
			expect(MenuSettings.effectDensity("High", 2)).toBe(0.5)
			expect(MenuSettings.effectDensity("Low", 8)).toBe(0.35)
			expect(MenuSettings.effectDensity("Low", 1)).toBeCloseTo(0.175)
		end)

		it("provides defaults", function()
			local d = MenuSettings.defaults()
			expect(d.volume).toBe(0.8)
			expect(d.effects).toBe("High")
			expect(d.uiSize).toBe("Normal")
		end)

		it("sprint mode: Hold / Toggle / Auto, default matches MovementConfig.SPRINT_MODE", function()
			expect(MenuSettings.normalizeSprintMode("Hold")).toBe("Hold")
			expect(MenuSettings.normalizeSprintMode("Auto")).toBe("Auto")
			expect(MenuSettings.normalizeSprintMode("bogus")).toBe(MovementConfig.SPRINT_MODE)
			expect(MenuSettings.defaults().sprintMode).toBe(MovementConfig.SPRINT_MODE)
		end)

		it("run item 5: sensitivity / FOV / blood / hit-stop settings", function()
			local d = MenuSettings.defaults()
			expect(d.sensitivity).toBe(1)
			expect(d.fov).toBe(70)
			expect(d.blood).toBe("Reduced")
			expect(d.hitStop).toBe("On")
			expect(MenuSettings.normalizeSensitivity("1.25")).toBe(1.25)
			expect(MenuSettings.normalizeSensitivity(99)).toBe(3)
			expect(MenuSettings.normalizeSensitivity("x")).toBe(1)
			expect(MenuSettings.normalizeFov("100")).toBe(100)
			expect(MenuSettings.normalizeFov(10)).toBe(60)
			expect(MenuSettings.normalizeBlood("gore")).toBe("Reduced")
			expect(MenuSettings.numberLabel(0.75)).toBe("0.75")
			expect(MenuSettings.numberLabel(1)).toBe("1")
			for _, o in MenuSettings.SENSITIVITY_OPTIONS do
				expect(MenuSettings.numberLabel(MenuSettings.normalizeSensitivity(o))).toBe(o)
			end
			expect(MenuSettings.effectDensity("Medium", nil)).toBe(0.65)
		end)

		it("D-049: peek mode Hold / Toggle, default matches PeekConfig.MODE", function()
			expect(MenuSettings.normalizePeekMode("Toggle")).toBe("Toggle")
			expect(MenuSettings.normalizePeekMode("toggle")).toBe("Hold")
			expect(string.lower(MenuSettings.defaults().peekMode)).toBe(PeekConfig.MODE)
		end)

		it("D-049: sanitize turns any saved / client value into a complete valid table", function()
			local d = MenuSettings.defaults()
			expect(MenuSettings.equal(MenuSettings.sanitize(nil), d)).toBe(true)
			expect(MenuSettings.equal(MenuSettings.sanitize("x"), d)).toBe(true)
			local s = MenuSettings.sanitize({
				volume = 5,
				effects = "Ultra",
				fov = "100",
				peekMode = "Toggle",
				sensitivity = 0 / 0,
				hacked = true,
				v = 1,
			})
			expect(s.volume).toBe(1)
			expect(s.effects).toBe("High")
			expect(s.fov).toBe(100)
			expect(s.peekMode).toBe("Toggle")
			expect(s.sensitivity).toBe(1)
			expect((s :: any).hacked).toBe(nil)
			expect((s :: any).v).toBe(nil)
			local n = 0
			for _ in s :: any do
				n += 1
			end
			local m = 0
			for _ in d :: any do
				m += 1
			end
			expect(n).toBe(m)
		end)

		it("D-049: sanitize survives a table that errors on read", function()
			local evil = setmetatable({}, {
				__index = function()
					error("boom")
				end,
			})
			expect(MenuSettings.equal(MenuSettings.sanitize(evil), MenuSettings.defaults())).toBe(true)
		end)

		it("D-049: equal compares every field", function()
			local a = MenuSettings.defaults()
			local b = MenuSettings.defaults()
			expect(MenuSettings.equal(a, b)).toBe(true)
			b.fov = 90
			expect(MenuSettings.equal(a, b)).toBe(false)
		end)
	end)
end
