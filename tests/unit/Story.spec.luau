--!strict
-- Unit tests for implementation/shared/StoryConfig.luau (D-107 story mode).

local TestHarness = require("../TestHarness")
local C = require("../../implementation/shared/StoryConfig")

local KINDS = {
	intro = true,
	cutscene = true, -- D-128
	terminals = true,
	hold = true,
	carry = true,
	hunt = true,
	round = true,
	power = true,
	items = true,
	charge = true,
	claim = true,
	bell = true,
	sigils = true,
	rite = true,
	ending = true,
	choice = true, -- D-130
	stalk = true,
	escape = true,
}

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = C.logic

	describe("StoryConfig", function()
		it(
			"chapter 1 is Hollowmere, steps are known kinds with titles and texts, ends with the rite then ending",
			function()
				local c = L.chapter(1)
				expect(c ~= nil).toBe(true)
				local ch = c :: any
				expect(ch.map).toBe("Hollowmere")
				local ids = {}
				for _, s in ch.steps do
					expect(KINDS[s.kind]).toBe(true)
					expect(#s.title > 0).toBe(true)
					expect(#s.texts > 0 or s.kind == "cutscene").toBe(true) -- D-128 cutscenes speak for themselves
					expect(ids[s.id]).toBe(nil)
					ids[s.id] = true
				end
				expect(ch.steps[#ch.steps].kind).toBe("ending")
				expect(ch.steps[#ch.steps - 1].kind).toBe("cutscene") -- D-128: the closing scene
				expect(ch.steps[#ch.steps - 2].kind).toBe("rite")
				expect(#ch.epilogue > 0).toBe(true)
				expect(L.chapter(99)).toBe(nil)
				expect(L.chapter("1")).toBe(nil)
			end
		)
		it("chapterFor needs the story mode and the chapter's map", function()
			expect(L.chapterFor("Hollowmere", C.MODE_ID, 1)).toBe(1)
			expect(L.chapterFor("Hollowmere", C.MODE_ID, nil)).toBe(1)
			expect(L.chapterFor("Zone7", C.MODE_ID, 1)).toBe(nil)
			expect(L.chapterFor("Zone7", C.MODE_ID, nil)).toBe(2) -- D-126 chapter 2
			expect(L.chapterFor("TestArena", C.MODE_ID, nil)).toBe(nil)
			expect(L.chapterFor("Hollowmere", "normal", 1)).toBe(nil)
			expect(L.chapterFor("Hollowmere", C.MODE_ID, 7)).toBe(nil)
			expect(L.chapterFor(5, C.MODE_ID, 1)).toBe(nil)
		end)
		it("goal text shows progress", function()
			local s = { id = "x", kind = "sigils", title = "Feed", texts = { "a" } }
			expect(L.goalText(s, 1, 3)).toBe("Feed (1/3)")
			expect(L.goalText(s, 5, 3)).toBe("Feed (3/3)")
			expect(L.goalText(s)).toBe("Feed")
		end)
		it("sigil kills go to the nearest hungry sigil in range", function()
			expect(L.sigilFor({ 5, 3, 50 }, { 0, 0, 0 }, 12, 22)).toBe(2)
			expect(L.sigilFor({ 5, 3, 50 }, { 0, 12, 0 }, 12, 22)).toBe(1)
			expect(L.sigilFor({ 30, 40, 50 }, { 0, 0, 0 }, 12, 22)).toBe(0)
			expect(L.sigilsDone({ 12, 3, 20 }, 12)).toBe(2)
		end)
		it("D-130: every chapter has acts, spoken lines, a choice, a stalker, an escape and checkpoints", function()
			for _, ch in C.CHAPTERS do
				local acts, talk, beats, cps = 0, 0, 0, 0
				local kinds: { [string]: boolean } = {}
				local choices: { [string]: boolean } = {}
				for _, s in ch.steps do
					kinds[s.kind] = true
					acts += if s.act then 1 else 0
					talk += #(s.talk or {}) + #(s.mid or {})
					beats += #(s.beats or {})
					cps += if s.checkpoint then 1 else 0
					for _, l in s.talk or {} do
						expect(#l.who > 0 and #l.text > 0).toBe(true)
					end
					if s.choice then
						choices[s.choice.id] = true
						expect(#s.choice.options).toBe(2)
						expect(#s.choice.replies).toBe(2)
					end
					if s.when then
						expect(choices[s.when.id]).toBe(true) -- the choice comes first
					end
				end
				if ch.number == 4 then -- D-139: the finale has five acts and almost no shooting
					expect(acts).toBe(5)
					expect(cps >= 2).toBe(true)
					expect(kinds.choice and kinds.memory and kinds.turned).toBe(true)
					continue
				end
				expect(acts).toBe(3)
				expect(talk >= 15).toBe(true)
				expect(beats >= 10).toBe(true)
				expect(cps >= 4).toBe(true)
				expect(kinds.choice and kinds.stalk and kinds.escape).toBe(true)
			end
		end)
		it("D-139: chapters open one after another", function()
			local done: { [number]: boolean } = {}
			local function has(n: number): boolean
				return done[n] == true
			end
			expect(L.unlocked(1, has)).toBe(true)
			expect(L.unlocked(2, has)).toBe(false)
			expect(L.allowed(4, has)).toBe(1)
			done[1] = true
			expect(L.unlocked(2, has)).toBe(true)
			expect(L.unlocked(3, has)).toBe(false)
			expect(L.allowed(4, has)).toBe(2)
			done[2], done[3] = true, true
			expect(L.unlocked(4, has)).toBe(true)
			expect(L.allowed(4, has)).toBe(4)
			expect(L.unlocked(5, has)).toBe(false)
		end)
		it("D-139: two chapters can share a map", function()
			expect(L.mapKey(1)).toBe("Hollowmere")
			expect(L.mapKey(4)).toBe("Hollowmere#4")
			for n, ch in C.CHAPTERS do
				local map, k = L.splitKey(L.mapKey(n))
				expect(map).toBe(ch.map)
				expect(L.chapterFor(map, C.MODE_ID, k)).toBe(n)
			end
			local plain, none = L.splitKey("Zone7")
			expect(plain).toBe("Zone7")
			expect(none).toBeNil()
		end)
		it("D-139 chapter 4: memory spots speak, fights are known, the ending comes last", function()
			local ch = C.CHAPTERS[4]
			for _, s in ch.steps do
				if s.kind == "memory" then
					expect(#(s.spots or {}) >= 3).toBe(true)
					for _, spot in s.spots or {} do
						expect(#spot.say > 0 and #spot.label > 0).toBe(true)
					end
				elseif s.kind == "turned" then
					expect(s.fight == "husk" or s.fight == "boss").toBe(true)
					expect(s.turned).toBe(s.fight)
				end
			end
			expect(ch.steps[#ch.steps].kind).toBe("ending")
		end)
		it("D-130: choices, checkpoints, votes", function()
			local s: any = { id = "x", kind = "round", title = "t", texts = {}, when = { id = "a", is = 2 } }
			expect(L.plays(s, {})).toBe(false)
			expect(L.plays(s, { a = 2 })).toBe(true)
			expect(L.plays({ id = "y", kind = "round", title = "t", texts = {} } :: any, {})).toBe(true)
			local c = C.CHAPTERS[1]
			expect(L.resumeAt(c, 2)).toBe(1)
			local k = L.resumeAt(c, #c.steps)
			expect(c.steps[k].id).toBe("rite")
			expect(L.voteWinner({ 1, 2, 2 }, 1)).toBe(2)
			expect(L.voteWinner({ 1, 2 }, 1)).toBe(1)
			expect(L.voteWinner({}, 2)).toBe(2)
			expect(L.escapeTime(35, 100)).toBe(35)
			expect(L.escapeTime(35, 400)).toBe(49)
			expect(L.resumeBlood(5)).toBe(3500)
			expect(L.resumeBlood(99)).toBe(8000)
			local three = C.CHAPTERS[3]
			local _, good = L.epilogue(three, { marta = 1 })
			local _, dark = L.epilogue(three, { marta = 2 })
			expect(good ~= dark).toBe(true)
		end)
		it("save points: pack and unpack every checkpoint, junk is ignored (D-140)", function()
			for n, c in C.CHAPTERS do
				for i, s in c.steps do
					local made: { [string]: number } = {}
					for k, other in c.steps do
						if other.choice then
							made[other.choice.id] = k % 2 + 1
						end
					end
					local step, round, choices = L.unpackSave(c, L.packSave(c, i, 12, made))
					if s.checkpoint then
						expect(step).toBe(i)
						expect(round).toBe(12)
						for id, pick in made do
							expect(choices[id]).toBe(pick)
						end
					else
						expect(step).toBe(nil)
					end
				end
				expect((L.unpackSave(c, 0))).toBe(nil)
				expect((L.unpackSave(c, "x"))).toBe(nil)
				expect((L.unpackSave(c, 199))).toBe(nil)
				local map, chapter, fresh = L.splitKey(L.mapKey(n, true))
				expect(map).toBe(c.map)
				expect(chapter).toBe(n)
				expect(fresh).toBe(true)
			end
		end)
		it("spread picks far-apart points", function()
			local pts = { { 0, 0 }, { 1, 0 }, { 100, 0 }, { 50, 80 } }
			local pick = L.spread(pts, 3)
			expect(#pick).toBe(3)
			expect(table.find(pick, 3) ~= nil).toBe(true)
			expect(table.find(pick, 4) ~= nil).toBe(true)
			expect(table.find(pick, 2)).toBe(nil)
			expect(#L.spread({}, 3)).toBe(0)
			expect(#L.spread({ { 0, 0 } }, 3)).toBe(1)
		end)
	end)
end
