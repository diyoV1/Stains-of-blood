--!strict
-- Unit tests for implementation/shared/SafeStore.luau (D-129: never overwrite a save after a failed load).

local TestHarness = require("../TestHarness")
local SafeStore = require("../../implementation/shared/SafeStore")

-- A stand-in DataStore: UpdateAsync with metadata, and switchable failures.
local function fakeStore()
	local s = { values = {} :: any, meta = {} :: any, failing = 0, writes = 0 }
	function s.UpdateAsync(self: any, key: string, fn: any): any
		if self.failing > 0 then
			self.failing -= 1
			error("503 service unavailable")
		end
		local meta = self.meta[key]
		local value, _, newMeta = fn(
			self.values[key],
			if meta
				then {
					GetMetadata = function()
						return meta
					end,
				}
				else nil
		)
		if value == nil then
			return nil
		end
		self.values[key] = value
		self.meta[key] = newMeta or {}
		self.writes += 1
		return value
	end
	return s
end

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local function noWait() end

	describe("SafeStore", function()
		it("a failed load gives no handle and leaves the real save alone", function()
			local s = fakeStore()
			s.values.u1 = { xp = 900 }
			s.failing = 99
			local h, value, problem = SafeStore.load(s, "u1", 1, "A", noWait)
			expect(h).toBe(nil)
			expect(value).toBe(nil)
			expect(problem ~= nil).toBe(true)
			expect(s.values.u1.xp).toBe(900)
			expect(s.writes).toBe(0)
		end)
		it("a short outage is retried", function()
			local s = fakeStore()
			s.values.u1 = { xp = 5 }
			s.failing = 2
			local h, value = SafeStore.load(s, "u1", 1, "A", noWait)
			expect(h ~= nil).toBe(true)
			expect(value.xp).toBe(5)
		end)
		it("a new player loads as an empty table and saves", function()
			local s = fakeStore()
			local h, value = SafeStore.load(s, "u1", 1, "A", noWait)
			expect(next(value)).toBe(nil)
			expect(SafeStore.save(h :: any, { xp = 3 }, true, noWait)).toBe(true)
			expect(s.values.u1.xp).toBe(3)
			expect(s.meta.u1.lock).toBe(nil)
		end)
		it("the next server waits for the old one to finish saving", function()
			local s = fakeStore()
			local a = SafeStore.load(s, "u1", 1, "A", noWait)
			local waits = 0
			local b, value = SafeStore.load(s, "u1", 1, "B", function()
				waits += 1
				if waits == 2 then
					SafeStore.save(a :: any, { xp = 77 }, true, noWait)
				end
			end)
			expect(waits).toBe(2)
			expect(b ~= nil).toBe(true)
			expect(value.xp).toBe(77)
		end)
		it("a crashed server's lock is taken over, and its late save is refused", function()
			local s = fakeStore()
			local a = SafeStore.load(s, "u1", 1, "A", noWait) :: any
			local b = SafeStore.load(s, "u1", 1, "B", noWait)
			expect(b ~= nil).toBe(true)
			SafeStore.save(b :: any, { xp = 10 }, false, noWait)
			expect(SafeStore.save(a, { xp = 1 }, false, noWait)).toBe(false)
			expect(a.lost).toBe(true)
			expect(s.values.u1.xp).toBe(10)
		end)
		it("releasing without changes keeps the value; after release nothing is written", function()
			local s = fakeStore()
			s.values.u1 = { xp = 4 }
			local h = SafeStore.load(s, "u1", 1, "A", noWait) :: any
			expect(SafeStore.save(h, nil, true, noWait)).toBe(true)
			expect(s.values.u1.xp).toBe(4)
			expect(SafeStore.save(h, { xp = 0 }, false, noWait)).toBe(false)
			expect(s.values.u1.xp).toBe(4)
		end)
		it("a failing save is retried", function()
			local s = fakeStore()
			local h = SafeStore.load(s, "u1", 1, "A", noWait) :: any
			s.failing = 2
			expect(SafeStore.save(h, { xp = 8 }, true, noWait)).toBe(true)
			expect(s.values.u1.xp).toBe(8)
		end)
	end)
end
