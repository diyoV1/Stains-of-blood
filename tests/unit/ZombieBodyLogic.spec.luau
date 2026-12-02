--!strict
-- Unit tests for implementation/shared/ZombieBodyLogic.luau and ZombieBodyConfig (run items 1-2).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local ZombieBodyConfig = require("../../implementation/shared/ZombieBodyConfig")
local ZombieBodyLogic = require("../../implementation/shared/ZombieBodyLogic")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("ZombieBodyLogic", function()
		it("pushes away from the zombie centre at the configured speed", function()
			local vx, vy, vz = ZombieBodyLogic.pushVelocity(3, 0, 0, 0, 20, 5, 0, 1)
			expect(vx).toBe(20)
			expect(vy).toBe(5)
			expect(vz).toBe(0)
		end)

		it("uses the fallback direction when exactly on top", function()
			local vx, _, vz = ZombieBodyLogic.pushVelocity(1, 1, 1, 1, 10, 0, 0, -2)
			expect(vx).toBe(0)
			expect(vz).toBe(-10)
			local wx, _, wz = ZombieBodyLogic.pushVelocity(1, 1, 1, 1, 10, 0, 0, 0)
			expect(wx).toBe(10)
			expect(wz).toBe(0)
		end)

		it("flags a mismatch between server and visible counts", function()
			expect(string.find(ZombieBodyLogic.countLine(5, 5, 5, 5, 0, 0), "MISMATCH", 1, true)).toBeNil()
			expect(string.find(ZombieBodyLogic.countLine(5, 5, 5, 3, 2, 0), "MISMATCH", 1, true) ~= nil).toBe(true)
		end)

		it("config: scale in the asked 15-20 % band, one head hitbox, hitboxes bigger than R6 parts", function()
			expect(ZombieBodyConfig.SCALE >= 1.15 and ZombieBodyConfig.SCALE <= 1.2).toBe(true)
			local heads = 0
			for _, h in ZombieBodyConfig.HITBOXES do
				if h.attach == "Head" then
					heads += 1
				end
				expect(#h.size).toBe(3)
				expect(h.size[2] >= 1).toBe(true)
			end
			expect(heads).toBe(1)
		end)
	end)
end
