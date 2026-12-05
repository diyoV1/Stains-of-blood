--!strict
-- Gap step 25 (2026-12-05): no two always-on actions share a gamepad button (a clash means one of them never fires).
-- Config-driven buttons are read from the configs; buttons fixed in client code are listed here (keep in sync:
-- WeaponController fire R2 / aim L2 / reload X / swap Y, FlashlightController DPadDown, TeamHud + InventoryHud Select).
-- LootConfig.PAD_KEYS are left out on purpose: they only act while the inventory pack is open and pass otherwise.

local TestHarness = require("../TestHarness")
local Grenade = require("../../implementation/shared/GrenadeConfig")
local Lure = require("../../implementation/shared/LureConfig")
local Gum = require("../../implementation/shared/GumConfig")
local Specialist = require("../../implementation/shared/SpecialistConfig")
local Adrenaline = require("../../implementation/shared/AdrenalineConfig")
local Melee = require("../../implementation/shared/MeleeConfig")
local Movement = require("../../implementation/shared/MovementConfig")
local Peek = require("../../implementation/shared/PeekConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("Gamepad layout", function()
		it("has no button bound to two always-on actions", function()
			local m = Movement :: any
			local b = m.BINDINGS or m.config and m.config.BINDINGS or m
			local used: { [string]: string } = {}
			local clashes: { string } = {}
			local function take(button: string?, action: string)
				if button == nil or button == "" then
					return
				end
				if used[button] then
					table.insert(clashes, button .. ": " .. used[button] .. " + " .. action)
				else
					used[button] = action
				end
			end
			take(Grenade.config.GAMEPAD_KEY, "frag")
			take((Lure :: any).config.GAMEPAD_KEY, "wailing doll")
			take((Gum :: any).GAMEPAD_KEY, "hexball")
			take(Specialist.config.GAMEPAD_KEY, "wrath")
			take((Adrenaline :: any).GAMEPAD_KEY or (Adrenaline :: any).config.GAMEPAD_KEY, "adrenaline")
			take(Melee.GAMEPAD_KEY, "knife")
			take(b.SPRINT_GAMEPAD and b.SPRINT_GAMEPAD[1], "sprint")
			take(b.CROUCH_GAMEPAD and b.CROUCH_GAMEPAD[1], "crouch")
			take(b.JUMP_GAMEPAD and b.JUMP_GAMEPAD[1], "jump")
			take(Peek.GAMEPAD_LEFT, "peek left")
			take(Peek.GAMEPAD_RIGHT, "peek right")
			for button, action in
				{
					ButtonR2 = "fire",
					ButtonL2 = "aim",
					ButtonX = "reload",
					ButtonY = "swap",
					DPadDown = "flashlight (tap) / Grave Charge (hold, D-091)",
					ButtonSelect = "inventory / scoreboard",
				}
			do
				take(button, action)
			end
			expect(table.concat(clashes, "; ")).toBe("")
		end)
	end)
end
