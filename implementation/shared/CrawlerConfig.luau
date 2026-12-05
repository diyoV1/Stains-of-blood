--!strict
-- CrawlerConfig (gap step 22, owner go 2026-12-05): blasts that do not kill a zombie can take its legs off.
-- BO3 (S01 `shared/ai/zombie_utility.gsc`, read 2026-12-05 from the local dump — [DECOMP] STRONGLY SUPPORTED):
--   * splash damage (no hit location) goes to `derive_damage_refs(point)`: the gib tag CLOSEST to the blast point
--     decides; if it is a hip, knee or ankle joint that leg is gibbed, the other one too 25 % of the time
--     (`randomint(100) > 75`), and the zombie becomes a crawler (`missinglegs = 1`) — unless it is a no-crawler type;
--   * `zombie_should_gib` first checks the share of health the hit took (`damage_percent`), but its threshold was lost
--     in decompilation: UNKNOWN -> MIN_SHARE [HYPOTHESIS];
--   * crawler speed comes from crawl animations: UNKNOWN -> SPEED_MULT [HYPOTHESIS].
-- Our stand-in for "closest tag is a leg joint": the blast point is lower than the hips (root height - HIP_DROP).
-- Pure rules (Lune-tested: Crawler.spec).

local CrawlerConfig = {
	MIN_SHARE = 0.1, -- [HYPOTHESIS] the blast took at least 10 % of the zombie's health
	HIP_DROP = 1.0, -- studs below the R6 root (torso centre) where the hips are
	SPEED_MULT = 0.35, -- [HYPOTHESIS]
	LEG_HEIGHT = 0.6, -- studs: legs shrink to stumps so the body sits low
	ATTRIBUTE = "Crawler", -- zombie model attribute
}

local Logic = {}

-- Does a non-lethal blast at height `blastY` make this zombie (root at `rootY`) a crawler?
function Logic.shouldCrawl(blastY: number, rootY: number, damage: number, healthBefore: number): boolean
	if healthBefore <= 0 or damage <= 0 or damage >= healthBefore then
		return false -- killed (or nothing happened)
	end
	if damage / healthBefore < CrawlerConfig.MIN_SHARE then
		return false
	end
	return blastY < rootY - CrawlerConfig.HIP_DROP
end

CrawlerConfig.logic = table.freeze(Logic)
return CrawlerConfig
