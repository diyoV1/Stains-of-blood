--!strict
-- Unit tests for implementation/shared/Signal.luau.

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local Signal = require("../../implementation/shared/Signal")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("Signal", function()
		it("passes all arguments to handlers in connection order", function()
			local s = Signal.new()
			local log: { string } = {}
			s.connect(function(a, b, c)
				table.insert(log, "1:" .. tostring(a) .. tostring(b) .. tostring(c))
			end)
			s.connect(function(a)
				table.insert(log, "2:" .. tostring(a))
			end)
			s.fire(7, nil, "x")
			expect(log).toEqual({ "1:7nilx", "2:7" })
		end)

		it("disconnect stops delivery and is idempotent", function()
			local s = Signal.new()
			local count = 0
			local conn = s.connect(function()
				count += 1
			end)
			s.fire()
			conn.disconnect()
			conn.disconnect()
			s.fire()
			expect(count).toBe(1)
			expect(conn.isConnected()).toBeFalsy()
			expect(s.connectionCount()).toBe(0)
		end)

		it("a handler may disconnect itself while firing without skipping others", function()
			local s = Signal.new()
			local log: { number } = {}
			local conn: any
			conn = s.connect(function()
				table.insert(log, 1)
				conn.disconnect()
			end)
			s.connect(function()
				table.insert(log, 2)
			end)
			s.fire()
			s.fire()
			expect(log).toEqual({ 1, 2, 2 })
		end)

		it("a handler connected during fire runs from the next fire", function()
			local s = Signal.new()
			local count = 0
			local added = false
			s.connect(function()
				if not added then
					added = true
					s.connect(function()
						count += 1
					end)
				end
			end)
			s.fire()
			expect(count).toBe(0)
			s.fire()
			expect(count).toBe(1)
		end)

		it("an erroring handler does not stop later handlers", function()
			local s = Signal.new()
			local reached = false
			s.connect(function()
				error("boom")
			end)
			s.connect(function()
				reached = true
			end)
			s.fire()
			expect(reached).toBeTruthy()
		end)

		it("disconnectAll removes every handler", function()
			local s = Signal.new()
			local count = 0
			local conn = s.connect(function()
				count += 1
			end)
			s.connect(function()
				count += 1
			end)
			s.disconnectAll()
			s.fire()
			expect(count).toBe(0)
			expect(conn.isConnected()).toBeFalsy()
		end)

		it("rejects non-function handlers", function()
			local s = Signal.new()
			local ok = pcall(function()
				s.connect(5 :: any)
			end)
			expect(ok).toBeFalsy()
		end)
	end)
end
