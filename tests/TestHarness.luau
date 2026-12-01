--!strict
-- Minimal describe/it/expect test harness (decision D-007, APPROVED).
-- Pure Luau: no Roblox or Lune APIs, so specs can be run with `lune run`
-- and the harness itself stays portable. Runners decide the exit code.
--
-- Usage:
--   local T = require("<relative path>/tests/TestHarness")
--   T.describe("Thing", function()
--       T.it("works", function()
--           T.expect(1 + 1).toBe(2)
--       end)
--   end)
--   local failed = T.run() -- prints a summary, returns the number of failed tests

export type Expectation = {
	toBe: (expected: any) -> (),
	toEqual: (expected: any) -> (),
	toBeCloseTo: (expected: number, epsilon: number?) -> (),
	toBeTruthy: () -> (),
	toBeFalsy: () -> (),
	toBeNil: () -> (),
	toBeGreaterThanOrEqual: (expected: number) -> (),
	toBeLessThanOrEqual: (expected: number) -> (),
}

type TestCase = { name: string, fn: () -> () }

local TestHarness = {}

local cases: { TestCase } = {}
local prefixStack: { string } = {}

local function fullName(name: string): string
	if #prefixStack == 0 then
		return name
	end
	return table.concat(prefixStack, " > ") .. " > " .. name
end

local function show(value: any): string
	if type(value) == "string" then
		return string.format("%q", value)
	end
	return tostring(value)
end

local function deepEqual(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

function TestHarness.describe(name: string, body: () -> ())
	table.insert(prefixStack, name)
	body()
	table.remove(prefixStack)
end

function TestHarness.it(name: string, fn: () -> ())
	table.insert(cases, { name = fullName(name), fn = fn })
end

function TestHarness.expect(actual: any): Expectation
	local function fail(message: string)
		error(message, 3)
	end
	return {
		toBe = function(expected: any)
			if actual ~= expected then
				fail(string.format("expected %s to be %s", show(actual), show(expected)))
			end
		end,
		toEqual = function(expected: any)
			if not deepEqual(actual, expected) then
				fail(string.format("expected %s to deep-equal %s", show(actual), show(expected)))
			end
		end,
		toBeCloseTo = function(expected: number, epsilon: number?)
			local eps = epsilon or 1e-9
			if type(actual) ~= "number" or math.abs(actual - expected) > eps then
				fail(string.format("expected %s to be within %s of %s", show(actual), tostring(eps), show(expected)))
			end
		end,
		toBeTruthy = function()
			if not actual then
				fail(string.format("expected %s to be truthy", show(actual)))
			end
		end,
		toBeFalsy = function()
			if actual then
				fail(string.format("expected %s to be falsy", show(actual)))
			end
		end,
		toBeNil = function()
			if actual ~= nil then
				fail(string.format("expected %s to be nil", show(actual)))
			end
		end,
		toBeGreaterThanOrEqual = function(expected: number)
			if type(actual) ~= "number" or actual < expected then
				fail(string.format("expected %s to be >= %s", show(actual), show(expected)))
			end
		end,
		toBeLessThanOrEqual = function(expected: number)
			if type(actual) ~= "number" or actual > expected then
				fail(string.format("expected %s to be <= %s", show(actual), show(expected)))
			end
		end,
	}
end

-- Runs every registered case, prints PASS/FAIL lines and a summary.
-- Returns the number of failed cases. Clears the registry afterwards.
function TestHarness.run(): number
	local passed, failed = 0, 0
	for _, case in cases do
		local ok, err = pcall(case.fn)
		if ok then
			passed += 1
			print("PASS  " .. case.name)
		else
			failed += 1
			print("FAIL  " .. case.name .. "\n      " .. tostring(err))
		end
	end
	print(string.format("\n%d passed, %d failed, %d total", passed, failed, passed + failed))
	table.clear(cases)
	return failed
end

return TestHarness
