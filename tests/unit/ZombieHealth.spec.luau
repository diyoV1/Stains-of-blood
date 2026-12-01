--!strict
-- Unit tests for implementation/shared/ZombieHealth.luau (pure authoritative zombie health state).
-- Max-health values for the check rounds come from the oracle fixture via RoundFormulas.

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local Config = require("../../implementation/shared/Config")
local RoundFormulas = require("../../implementation/shared/RoundFormulas")
local ZombieHealth = require("../../implementation/shared/ZombieHealth")

local F = RoundFormulas.new(Config)
local CHECK_ROUNDS = { 1, 2, 5, 6, 9, 10, 11, 30, 60, 100 }

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("ZombieHealth", function()
		it("starts at max health and alive", function()
			local h = ZombieHealth.new(150)
			expect(h.getHealth()).toBe(150)
			expect(h.getMaxHealth()).toBe(150)
			expect(h.isDead()).toBeFalsy()
		end)

		it("subtracts damage and reports no death above zero", function()
			local h = ZombieHealth.new(150)
			local health, died = h.applyDamage(100)
			expect(health).toBe(50)
			expect(died).toBeFalsy()
			expect(h.getHealth()).toBe(50)
		end)

		it("dies exactly at zero", function()
			local h = ZombieHealth.new(150)
			local health, died = h.applyDamage(150)
			expect(health).toBe(0)
			expect(died).toBeTruthy()
			expect(h.isDead()).toBeTruthy()
		end)

		it("clamps overkill to zero", function()
			local h = ZombieHealth.new(150)
			local health, died = h.applyDamage(1e12)
			expect(health).toBe(0)
			expect(died).toBeTruthy()
		end)

		it("death is idempotent: later damage does nothing and never reports died again", function()
			local h = ZombieHealth.new(150)
			h.applyDamage(200)
			for _ = 1, 3 do
				local health, died = h.applyDamage(50)
				expect(health).toBe(0)
				expect(died).toBeFalsy()
			end
			expect(h.isDead()).toBeTruthy()
		end)

		it("zero damage is a no-op", function()
			local h = ZombieHealth.new(150)
			local health, died = h.applyDamage(0)
			expect(health).toBe(150)
			expect(died).toBeFalsy()
		end)

		it("rejects NaN, infinities, negatives and non-numbers without changing health", function()
			local h = ZombieHealth.new(150)
			local bad: { any } = { 0 / 0, math.huge, -math.huge, -1, -0.5, "10", true, {} }
			for _, amount in bad do
				local health, died = h.applyDamage(amount)
				expect(health).toBe(150)
				expect(died).toBeFalsy()
			end
			local health, died = h.applyDamage(nil :: any)
			expect(health).toBe(150)
			expect(died).toBeFalsy()
			expect(h.isDead()).toBeFalsy()
		end)

		it("isValidDamage matches applyDamage's acceptance rule", function()
			expect(ZombieHealth.isValidDamage(0)).toBeTruthy()
			expect(ZombieHealth.isValidDamage(12.5)).toBeTruthy()
			expect(ZombieHealth.isValidDamage(-1)).toBeFalsy()
			expect(ZombieHealth.isValidDamage(0 / 0)).toBeFalsy()
			expect(ZombieHealth.isValidDamage(math.huge)).toBeFalsy()
			expect(ZombieHealth.isValidDamage("5")).toBeFalsy()
		end)

		it("rejects invalid max health", function()
			local bad: { any } = { 0, -10, 0 / 0, math.huge, -math.huge, "150", false }
			for _, maxHealth in bad do
				local ok = pcall(function()
					ZombieHealth.new(maxHealth)
				end)
				expect(ok).toBeFalsy()
			end
		end)

		it("accumulates fractional hits", function()
			local h = ZombieHealth.new(10)
			h.applyDamage(2.5)
			h.applyDamage(2.5)
			expect(h.getHealth()).toBe(5)
		end)

		it("dies on exactly the round's health from RoundFormulas for the check rounds", function()
			for _, round in CHECK_ROUNDS do
				local max = F.zombieHealth(round)
				local h = ZombieHealth.new(max)
				local health, died = h.applyDamage(max - 1)
				expect(health).toBe(1)
				expect(died).toBeFalsy()
				health, died = h.applyDamage(1)
				expect(health).toBe(0)
				expect(died).toBeTruthy()
			end
		end)

		it("state object is frozen", function()
			local h = ZombieHealth.new(150)
			local ok = pcall(function()
				(h :: any).applyDamage = function()
					return 0, true
				end
			end)
			expect(ok).toBeFalsy()
		end)
	end)
end
