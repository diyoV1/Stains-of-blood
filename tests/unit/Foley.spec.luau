--!strict
-- Unit tests for implementation/shared/FoleyConfig.luau (D-140).

local TestHarness = require("../TestHarness")
local Cutscene = require("../../implementation/shared/CutsceneConfig")
local Foley = require("../../implementation/shared/FoleyConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = Foley.Logic

	describe("FoleyConfig", function()
		it("every set has a background and every speaker a voice of their own", function()
			for id in Cutscene.config.SETS do
				expect(#L.ambience(id) > 0).toBe(true)
			end
			for _, scene in Cutscene.config.SCENES do
				for _, line in scene.lines do
					if Foley.VOICES[line.who] == nil then
						error("no voice for " .. line.who)
					end
				end
			end
		end)
		it("reads lines like a person", function()
			expect(L.spoken("...Correction. RUN, NOW!")).toBe("Correction. Run, Now!")
			expect(#L.spoken(string.rep("a ", 400))).toBe(Foley.VOICE_MAX)
		end)
		it("saves the last voice requests for long lines", function()
			expect(L.maySpeak(0.5, 9)).toBe(false)
			expect(L.maySpeak(2, 1)).toBe(false)
			expect(L.maySpeak(2, 3)).toBe(true)
			expect(L.maySpeak(5, 1)).toBe(true)
		end)
		it("fits the voice to the subtitle and fades steps with distance", function()
			expect(L.fit(2, 5)).toBe(1)
			expect(L.fit(20, 5)).toBe(1.3)
			expect(L.near(0)).toBe(1)
			expect(L.near(500)).toBe(0)
			expect(L.footfall(0)).toBe(0)
			expect(L.footfall(0.4)).toBe(1)
		end)
		it("monsters sound like monsters", function()
			expect(L.pose("fall", true) ~= L.pose("fall", false)).toBe(true)
			expect(L.pose("lunge", true) == L.pose("lunge", false)).toBe(true)
			expect(L.pose("idle", false)).toBe(nil)
		end)
	end)
end
