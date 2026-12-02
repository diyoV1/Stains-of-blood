--!strict
-- D-042 shoulder peek rules (PeekLogic, PeekConfig).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local PeekConfig = require("../../implementation/shared/PeekConfig")
local PeekLogic = require("../../implementation/shared/PeekLogic")
local WeaponConfig = require("../../implementation/shared/WeaponConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("PeekLogic", function()
		it("hold mode: one key leans, both or none = upright", function()
			expect(PeekLogic.target("hold", true, false, nil, 0)).toBe(-1)
			expect(PeekLogic.target("hold", false, true, nil, 0)).toBe(1)
			expect(PeekLogic.target("hold", true, true, nil, 0)).toBe(0)
			expect(PeekLogic.target("hold", false, false, nil, 1)).toBe(0)
		end)

		it("toggle mode: press leans, same key again stands up, other key switches", function()
			expect(PeekLogic.target("toggle", false, false, "left", 0)).toBe(-1)
			expect(PeekLogic.target("toggle", false, false, "left", -1)).toBe(0)
			expect(PeekLogic.target("toggle", false, false, "right", -1)).toBe(1)
			expect(PeekLogic.target("toggle", false, false, nil, 1)).toBe(1)
		end)

		it("eases toward the target and snaps when close", function()
			local a = PeekLogic.step(0, 1, 9, 1 / 60)
			expect(a > 0 and a < 1).toBe(true)
			expect(PeekLogic.step(0.9999, 1, 9, 1 / 60)).toBe(1)
			expect(PeekLogic.step(0.5, 0.5, 9, 0)).toBe(0.5)
		end)

		it("keeps the camera off walls", function()
			expect(PeekLogic.offset(1, 1.4, nil, 0.6)).toBe(1.4)
			expect(PeekLogic.offset(-1, 1.4, nil, 0.6)).toBe(-1.4)
			expect(PeekLogic.offset(1, 1.4, 1.0, 0.6)).toBe(0.4)
			expect(PeekLogic.offset(-1, 1.4, 0.3, 0.6)).toBe(0)
		end)

		it("peek offset stays inside the server shot-origin allowance", function()
			expect(PeekConfig.OFFSET + 1 < (WeaponConfig.get("test_rifle") :: any).ORIGIN_MAX_OFFSET).toBe(true)
			expect(PeekConfig.KEY_LEFT ~= "A" and PeekConfig.KEY_RIGHT ~= "D").toBe(true)
		end)
	end)
end
