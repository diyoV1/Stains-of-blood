--!strict
-- Unit tests for implementation/shared/CosmeticsConfig.luau (D-118 LOCKER).

local TestHarness = require("../TestHarness")
local C = require("../../implementation/shared/CosmeticsConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = C.logic

	local function owned(facts: { [string]: number }?): any
		return { facts = facts or {}, bought = {}, passes = {}, owner = false }
	end

	describe("CosmeticsConfig data", function()
		it("ids are unique and every kind has exactly one free default", function()
			local seen = {}
			for _, item in C.ITEMS do
				expect(seen[item.id]).toBeNil()
				seen[item.id] = true
			end
			for _, kind in C.KINDS do
				local free = 0
				for _, item in L.ofKind(kind) do
					if item.free then
						free += 1
					end
				end
				expect(free).toBe(1)
			end
		end)
		it("every item has exactly one way to own it", function()
			for _, item in C.ITEMS do
				local ways = (if item.free then 1 else 0)
					+ (if item.need then 1 else 0)
					+ (if item.sigils then 1 else 0)
					+ (if item.pass then 1 else 0)
				expect(ways).toBe(1)
			end
		end)
		it(
			"owner rules: MYTHIC = Robux pass at 400-1000 R$; LEGENDARY = earn only; sigils never for MYTHIC/LEGENDARY",
			function()
				for _, item in C.ITEMS do
					if item.rarity == "MYTHIC" then
						expect(item.pass ~= nil).toBe(true)
						expect(item.robux :: number).toBeGreaterThanOrEqual(400)
						expect(item.robux :: number).toBeLessThanOrEqual(1000)
						expect(C.PASS_IDS[item.pass :: string] ~= nil).toBe(true)
					else
						expect(item.pass).toBeNil()
						expect(item.robux).toBeNil()
					end
					if item.rarity == "LEGENDARY" or item.rarity == "INFERNAL" then
						expect(item.need ~= nil).toBe(true)
					end
					if item.sigils then
						expect(item.rarity == "MYTHIC" or item.rarity == "LEGENDARY" or item.rarity == "INFERNAL").toBe(
							false
						)
					end
				end
			end
		)
		it("D-120 codex: 12 pages, each 4-5 earn-only items; the final set needs every page", function()
			expect(#C.CODEX).toBe(12)
			for _, page in C.CODEX do
				local items = L.setItems(page.id)
				expect(#items >= 4 and #items <= 5).toBe(true)
				for _, it in items do
					expect(it.need ~= nil).toBe(true)
					expect(it.sigils).toBeNil()
					expect(it.robux).toBeNil()
				end
			end
			for _, it in L.setItems(C.CODEX_FINAL.id) do
				expect((it.need :: any).fact).toBe("CodexPages")
				expect((it.need :: any).atLeast).toBe(#C.CODEX)
			end
		end)
		it("D-120 codex: pages count only when every item is earned", function()
			local facts: { [string]: number } = { Kills = 300, Games = 10, HighestRound = 10, Revives = 9 }
			expect(L.pageDone("ukobach", facts)).toBe(false)
			facts.Revives = 10
			expect(L.pageDone("ukobach", facts)).toBe(true)
			expect(L.pagesDone(facts)).toBe(1)
			local big: { [string]: number } = {}
			for _, it in C.ITEMS do
				if it.need and it.need.fact ~= "CodexPages" then
					big[it.need.fact] = math.max(big[it.need.fact] or 0, it.need.atLeast)
				end
			end
			expect(L.pagesDone(big)).toBe(12)
			local f = L.addFacts(big, { k = big.KatanaKills }, 0, 0, big.SoulSeals)
			expect(f.CodexPages).toBe(12)
		end)
		it("D-120 every kill FX but Plain has a style; auras with extras use known ones", function()
			local known = {
				wings = true,
				horns = true,
				crown = true,
				chains = true,
				cracks = true,
				eyes = true,
				flies = true,
				halo = true,
				orbit = true,
			}
			local styles = {
				ash = true,
				mist = true,
				void = true,
				embers = true,
				pillar = true,
				smite = true,
				skull = true,
				chains = true,
				flies = true,
				soulrip = true,
			}
			for _, it in C.ITEMS do
				if it.kind == "killfx" and it.id ~= "kfx_none" then
					expect(styles[it.style or ""]).toBe(true)
				end
				for _, x in it.fx or {} do
					expect(known[x]).toBe(true)
				end
			end
		end)
		it("earned items have a hint", function()
			for _, item in C.ITEMS do
				if item.need then
					expect(type(item.hint)).toBe("string")
				end
			end
		end)
	end)

	describe("CosmeticsConfig.logic ownership", function()
		it("free always; need from facts; sigils from bought; pass from live passes; owner everything", function()
			local o = owned({ Kills = 999 })
			expect(L.owns(L.get("aura_ember"), o)).toBe(true)
			expect(L.owns(L.get("aura_crimson"), o)).toBe(false)
			o.facts.Kills = 1000
			expect(L.owns(L.get("aura_crimson"), o)).toBe(true)
			expect(L.owns(L.get("aura_dusk"), o)).toBe(false)
			o.bought.aura_dusk = true
			expect(L.owns(L.get("aura_dusk"), o)).toBe(true)
			expect(L.owns(L.get("aura_bloodmoon"), o)).toBe(false)
			o.passes.aura_bloodmoon = true
			expect(L.owns(L.get("aura_bloodmoon"), o)).toBe(true)
			expect(L.owns(L.get("blade_triad"), { facts = {}, bought = {}, passes = {}, owner = true })).toBe(true)
		end)
		it("canBuy: only sigil items, not owned, enough sigils", function()
			local o = owned()
			local _, why = L.canBuy(L.get("aura_bloodmoon"), 99999, o)
			expect(why).toBe("not_for_sigils")
			_, why = L.canBuy(L.get("aura_dusk"), 599, o)
			expect(why).toBe("poor")
			expect((L.canBuy(L.get("aura_dusk"), 600, o))).toBe(true)
			o.bought.aura_dusk = true
			_, why = L.canBuy(L.get("aura_dusk"), 600, o)
			expect(why).toBe("owned")
			_, why = L.canBuy(nil, 600, o)
			expect(why).toBe("item")
		end)
		it("worn: the pick when owned and the right kind, else the free default", function()
			local o = owned()
			expect(L.worn("aura", "aura_crimson", o)).toBe("aura_ember")
			expect(L.worn("aura", "blade_gravesteel", o)).toBe("aura_ember")
			expect(L.worn("aura", nil, o)).toBe("aura_ember")
			o.facts.Kills = 5000
			expect(L.worn("aura", "aura_crimson", o)).toBe("aura_crimson")
		end)
		it("addFacts: katana kills and katana Devil camo, Soul Seals", function()
			local f = L.addFacts({}, { k = 320 }, 58, 58, 1)
			expect(f.KatanaKills).toBe(320)
			expect(f.KatanaDevil).toBe(1)
			expect(f.SoulSeals).toBe(1)
			f = L.addFacts({}, nil, 3, 58, nil)
			expect(f.KatanaKills).toBe(0)
			expect(f.KatanaDevil).toBe(0)
			expect(f.SoulSeals).toBe(0)
		end)
		it("comboColor: same theme gives the aura's glow colour, else nil", function()
			local c = L.comboColor("blade_triad", "aura_voidcoil") :: { number }
			expect(c[1]).toBe(170)
			expect(L.comboColor("blade_triad", "aura_crimson")).toBeNil()
			expect(L.comboColor("nope", "aura_crimson")).toBeNil()
		end)
		it("progress caps at the goal", function()
			local have, need = L.progress(L.get("aura_abyss"), { Kills = 5000 })
			expect(have).toBe(2000)
			expect(need).toBe(2000)
		end)
	end)
end
