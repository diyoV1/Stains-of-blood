--!strict
-- Unit tests for implementation/shared/KeybindConfig.luau (rebindable keys, 2026-12-05).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local KeybindConfig = require("../../implementation/shared/KeybindConfig")
local MenuSettings = require("../../implementation/shared/MenuSettings")
MenuSettings.useKeybinds(KeybindConfig)

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("KeybindConfig", function()
		it("has one distinct default key per action, all allowed", function()
			local seen: { [string]: boolean } = {}
			for _, a in KeybindConfig.ACTIONS do
				expect(KeybindConfig.isAllowed(a.default)).toBeTruthy()
				expect(seen[a.default] == nil).toBeTruthy()
				seen[a.default] = true
			end
		end)
		it("refuses reserved keys", function()
			for _, k in { "W", "A", "S", "D", "Space", "Escape", "F", "One", "Two", "F7", "MouseLeftButton", 5 } do
				expect(KeybindConfig.isAllowed(k)).toBe(false)
			end
		end)
		it("normalizes junk back to the defaults", function()
			local n = KeybindConfig.normalize({ melee = "W", grenade = "J", nonsense = "K" })
			expect(n.melee).toBe("H")
			expect(n.grenade).toBe("J")
			expect(n.nonsense == nil).toBeTruthy()
			expect(KeybindConfig.normalize("x").reload).toBe("R")
		end)
		it("swaps when a key is already used", function()
			local b = KeybindConfig.defaults()
			local out = KeybindConfig.assign(b, "melee", "R") :: { [string]: string }
			expect(out.melee).toBe("R")
			expect(out.reload).toBe("H")
			expect(b.melee).toBe("H") -- input untouched
			expect(KeybindConfig.assign(b, "melee", "W") == nil).toBeTruthy()
			expect(KeybindConfig.assign(b, "fly", "J") == nil).toBeTruthy()
		end)
		it("is saved with the settings and compared by value", function()
			local a = MenuSettings.sanitize({ keys = { melee = "J" } })
			local b = MenuSettings.sanitize({ keys = { melee = "J" } })
			expect(a.keys.melee).toBe("J")
			expect(MenuSettings.equal(a, b)).toBeTruthy()
			local c = MenuSettings.sanitize({ keys = { melee = "K" } })
			expect(MenuSettings.equal(a, c)).toBe(false)
		end)
	end)
end
