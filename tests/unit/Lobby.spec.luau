--!strict
-- Unit tests for PartyLogic, MatchTicket and LobbyConfig (D-117 lobby).

local TestHarness = require("../TestHarness")
local P = require("../../implementation/shared/PartyLogic")
local M = require("../../implementation/shared/MatchTicket")
local C = require("../../implementation/shared/LobbyConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("LobbyConfig", function()
		it("party sizes: 4 zombies and story, 8 versus", function()
			expect(C.PARTY_MAX.Zombies).toBe(4)
			expect(C.PARTY_MAX.Story).toBe(4)
			expect(C.PARTY_MAX.Versus).toBe(8)
		end)
		it("MAPS has the same ids as the all-maps build script", function()
			local fs = require("@lune/fs")
			local py = fs.readFile("maps/tools/build_all_maps.py")
			local ids = {}
			for id in py:gmatch('%(%"(%w+)%", %"[%w%-]+%", %"') do
				table.insert(ids, id)
			end
			expect(#ids).toBe(#C.MAPS)
			for i, m in C.MAPS do
				expect(m.id).toBe(ids[i])
			end
		end)
	end)

	describe("PartyLogic membership", function()
		it("the creator is leader; join keeps order; leader leaving hands over to the oldest", function()
			local p = P.new("a:1", 1, "Zombies")
			expect(P.leader(p)).toBe(1)
			expect((P.join(p, 2, C, false))).toBe(true)
			expect((P.join(p, 3, C, false))).toBe(true)
			expect(P.leave(p, 1)).toBe(false)
			expect(P.leader(p)).toBe(2)
		end)
		it("refuses a second join, a full party and a started party", function()
			local p = P.new("a:1", 1, "Zombies")
			local _, why = P.join(p, 1, C, false)
			expect(why).toBe("member")
			for uid = 2, 4 do
				P.join(p, uid, C, false)
			end
			_, why = P.join(p, 5, C, false)
			expect(why).toBe("full")
			local q = P.new("a:2", 9, "Versus")
			q.started = true
			_, why = P.join(q, 10, C, false)
			expect(why).toBe("started")
		end)
		it("strangers (fill joins) need FILL on; invites do not", function()
			local p = P.new("a:1", 1, "Zombies")
			local ok, why = P.join(p, 2, C, true)
			expect(ok).toBe(false)
			expect(why).toBe("closed")
			expect((P.join(p, 2, C, false))).toBe(true)
			expect(P.setFill(p, 2, true)).toBe(false) -- not the leader
			expect(P.setFill(p, 1, true)).toBe(true)
			expect((P.join(p, 3, C, true))).toBe(true)
		end)
		it("last member leaving empties the party", function()
			local p = P.new("a:1", 1, "Zombies")
			expect(P.leave(p, 1)).toBe(true)
		end)
		it("only the leader kicks, never themself", function()
			local p = P.new("a:1", 1, "Zombies")
			P.join(p, 2, C, false)
			expect(P.kick(p, 2, 1)).toBe(false)
			expect(P.kick(p, 1, 1)).toBe(false)
			expect(P.kick(p, 1, 2)).toBe(true)
			expect(P.isMember(p, 2)).toBe(false)
		end)
	end)

	describe("PartyLogic pick, ready and start", function()
		it("START needs a map and every other member ready (the leader's own READY is not needed)", function()
			local p = P.new("a:1", 1, "Zombies")
			P.join(p, 2, C, false)
			local ok, why = P.canStart(p, 1, C)
			expect(ok).toBe(false)
			expect(why).toBe("no_map")
			P.setPick(p, 1, { mode = "Zombies", map = "Hollowmere", opt = "normal" }, C)
			_, why = P.canStart(p, 1, C)
			expect(why).toBe("not_ready")
			P.setReady(p, 2, true)
			expect((P.canStart(p, 1, C))).toBe(true)
			_, why = P.canStart(p, 2, C)
			expect(why).toBe("leader")
		end)
		it("a new pick clears the others' READY", function()
			local p = P.new("a:1", 1, "Zombies")
			P.join(p, 2, C, false)
			P.setReady(p, 1, true)
			P.setReady(p, 2, true)
			P.setPick(p, 1, { mode = "Zombies", map = "Zone7" }, C)
			expect(p.ready[2]).toBeNil()
			expect(p.ready[1]).toBe(true)
		end)
		it("cannot switch to a mode smaller than the party, nor to an unknown mode; only the leader picks", function()
			local p = P.new("a:1", 1, "Versus")
			for uid = 2, 6 do
				P.join(p, uid, C, false)
			end
			local ok, why = P.setPick(p, 1, { mode = "Zombies", map = "Zone7" }, C)
			expect(ok).toBe(false)
			expect(why).toBe("too_many")
			_, why = P.setPick(p, 1, { mode = "Racing" }, C)
			expect(why).toBe("mode")
			_, why = P.setPick(p, 2, { mode = "Versus", map = "ThePit" }, C)
			expect(why).toBe("leader")
		end)
		it("isOpen = FILL on, room left, not started", function()
			local p = P.new("a:1", 1, "Zombies")
			expect(P.isOpen(p, C)).toBe(false)
			P.setFill(p, 1, true)
			expect(P.isOpen(p, C)).toBe(true)
			for uid = 2, 4 do
				P.join(p, uid, C, true)
			end
			expect(P.isOpen(p, C)).toBe(false)
		end)
	end)

	describe("PartyLogic.pickQuick", function()
		local list = {
			{ id = "a", mode = "Zombies", count = 1, max = 4 },
			{ id = "b", mode = "Zombies", count = 3, max = 4 },
			{ id = "c", mode = "Zombies", count = 4, max = 4 },
			{ id = "d", mode = "Versus", count = 7, max = 8 },
		}
		it("takes the fullest entry of the mode that still has room", function()
			expect((P.pickQuick(list, "Zombies") :: any).id).toBe("b")
			expect((P.pickQuick(list, "Versus") :: any).id).toBe("d")
		end)
		it("skips the excluded party and returns nil when nothing fits", function()
			expect((P.pickQuick(list, "Zombies", "b") :: any).id).toBe("a")
			expect(P.pickQuick(list, "Story")).toBeNil()
		end)
	end)

	describe("MatchTicket.validate", function()
		local known = {
			mapMode = { Hollowmere = "Zombies", Zone7 = "Zombies", ThePit = "Deathmatch" },
			isDifficulty = function(v: any): boolean
				return v == "normal" or v == "hard"
			end,
			isRules = function(v: any): boolean
				return v == "ffa" or v == "gungame"
			end,
			isStoryMap = function(m: string): boolean
				return m == "Hollowmere"
			end,
		}
		it("accepts a good zombies ticket and keeps the party id", function()
			local t = M.validate({ mode = "Zombies", map = "Zone7", opt = "hard", p = "job:1", junk = 5 }, known) :: any
			expect(t.map).toBe("Zone7")
			expect(t.opt).toBe("hard")
			expect(t.p).toBe("job:1")
			expect(t.junk).toBeNil()
		end)
		it("drops a bad option instead of refusing the ticket", function()
			local t = M.validate({ mode = "Versus", map = "ThePit", opt = "hard" }, known) :: any
			expect(t.opt).toBeNil()
		end)
		it("refuses unknown maps, wrong map modes, unknown modes and non-story maps for story", function()
			local _, why = M.validate({ mode = "Zombies", map = "Nowhere" }, known)
			expect(why).toBe("map")
			_, why = M.validate({ mode = "Zombies", map = "ThePit" }, known)
			expect(why).toBe("map_mode")
			_, why = M.validate({ mode = "Versus", map = "Zone7" }, known)
			expect(why).toBe("map_mode")
			_, why = M.validate({ mode = "Racing", map = "Zone7" }, known)
			expect(why).toBe("mode")
			_, why = M.validate({ mode = "Story", map = "Zone7" }, known)
			expect(why).toBe("story")
			_, why = M.validate("Zone7", known)
			expect(why).toBe("type")
			_, why = M.validate({ mode = "Zombies", map = string.rep("x", 65) }, known)
			expect(why).toBe("fields")
		end)
		it("toChoice gives MapSelect's arguments; story passes the story mode id", function()
			local a, b, c = M.toChoice({ mode = "Story", map = "Hollowmere", opt = "normal" }, "story")
			expect(a).toBe("Hollowmere")
			expect(b).toBe("normal")
			expect(c).toBe("story")
			local _, _, z = M.toChoice({ mode = "Zombies", map = "Zone7" }, "story")
			expect(z).toBeNil()
		end)
	end)
end
