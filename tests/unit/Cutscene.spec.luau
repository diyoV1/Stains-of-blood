--!strict
-- Unit tests for implementation/shared/CutsceneConfig.luau and the D-128 story steps (StoryConfig).

local TestHarness = require("../TestHarness")
local Cutscene = require("../../implementation/shared/CutsceneConfig")
local Story = require("../../implementation/shared/StoryConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local C, L = Cutscene.config, Cutscene.logic
	local SL = Story.logic

	describe("CutsceneConfig", function()
		it("every scene is valid (set, rigs, shots tile the scene, acts / lines / fx inside it)", function()
			local n = 0
			for id, scene in C.SCENES do
				n += 1
				expect(scene.id).toBe(id)
				local err = L.validate(scene)
				if err then
					error(id .. ": " .. err)
				end
			end
			expect(n >= 10).toBe(true)
		end)
		it("every story cutscene step names scenes that exist", function()
			for _, ch in Story.CHAPTERS do
				local cuts = 0
				for _, step in ch.steps do
					if step.kind == "cutscene" then
						cuts += 1
						expect(#(step.scenes or {}) > 0).toBe(true)
						for _, id in step.scenes or {} do
							expect(C.SCENES[id] ~= nil).toBe(true)
						end
					end
				end
				expect(cuts >= 2).toBe(true) -- an opening and a closing scene per chapter
			end
		end)
		it("shot, line and queue timing", function()
			local s = C.SCENES.p1_village
			local i, a = L.shotAt(s, 0)
			expect(i).toBe(1)
			expect(a).toBe(0)
			i, a = L.shotAt(s, 10)
			expect(i).toBe(2)
			expect(a).toBeCloseTo(0.5, 1e-9)
			expect(L.lineAt(s, 1.5) ~= nil).toBe(true)
			expect(L.lineAt(s, 0.2)).toBeNil()
			local q = L.parseQueue("p1_village,nope,p1_ossuary")
			expect(#q).toBe(2)
			local qi, qt = L.queueAt(q, 25)
			expect(qi).toBe(2)
			expect(qt).toBeCloseTo(25 - 24 - C.GAP, 1e-9)
			expect(L.queueAt(q, L.queueLength(q) + 1)).toBeNil()
			expect(#L.parseQueue(5)).toBe(0)
		end)
		it("skip needs a majority; squad names fill the speaker", function()
			expect(L.skipNeed(1)).toBe(1)
			expect(L.skipNeed(2)).toBe(2)
			expect(L.skipNeed(3)).toBe(2)
			expect(L.skipNeed(4)).toBe(3)
			expect(L.speaker("{squad2}", { "Ann", "Bo" })).toBe("BO")
			expect(L.speaker("{squad3}", { "Ann" })).toBe("DIEGO") -- D-130: named survivors fill empty seats
			expect(L.fill("Run, {squad1}! Wait, {squad2}!", { "Ann" })).toBe("Run, Ann! Wait, Ruth!")
			expect(L.speaker("DR. VASK", {})).toBe("DR. VASK")
		end)
	end)

	describe("Story D-128 steps", function()
		it("four chapters; chapter 3 is Ashfall, chapter 4 goes home", function()
			expect(#Story.CHAPTERS).toBe(4)
			expect(SL.chapterFor("Hollowmere", Story.MODE_ID, 4)).toBe(4)
			expect(SL.chapterFor("Ashfall", Story.MODE_ID, nil)).toBe(3)
			expect(SL.chapterFor("Ashfall", Story.MODE_ID, 1)).toBeNil()
		end)
		it("terminals need every switch inside the window", function()
			expect(SL.terminalsDone({ 1, 20, 40 }, 3, 60)).toBe(true)
			expect(SL.terminalsDone({ 1, 20, 90 }, 3, 60)).toBe(false)
			expect(SL.terminalsDone({ 1, nil, 3 }, 3, 60)).toBe(false)
		end)
		it("co-op: more XP and tougher elites with friends", function()
			expect(SL.squadXp(1000, 1)).toBe(1000)
			expect(SL.squadXp(1000, 4)).toBe(1450)
			expect(SL.squadXp(1000, 9)).toBe(1450)
			expect(SL.huntHealth(10, 1)).toBe(10)
			expect(SL.huntHealth(10, 3)).toBeCloseTo(22, 1e-9)
		end)
		it("every chapter has more missions than before and pays Blood along the way", function()
			for _, ch in Story.CHAPTERS do
				local kinds: { [string]: boolean } = {}
				local paid = 0
				for _, step in ch.steps do
					kinds[step.kind] = true
					paid += step.reward or 0
				end
				expect(#ch.steps >= 12).toBe(true)
				if ch.number == 4 then -- D-139: the finale is its own thing
					expect(kinds.hunt and kinds.memory and kinds.cutscene and kinds.turned).toBe(true)
				else
					expect(kinds.hunt and kinds.terminals and kinds.cutscene and kinds.rite).toBe(true)
				end
				expect(paid >= 5000).toBe(true)
			end
		end)
	end)
end
