--!strict
-- ComboLogic (D-047): pure style-point rules (Lune-tested). ComboService keeps one State per player.

local ComboLogic = {}

export type State = {
	streak: number,
	lastKill: number, -- time of the last kill (-inf = none)
	headChain: number,
	shotId: number?, -- shot of the last kill (multi-kill tracking)
	shotKills: number, -- kills by that shot
	lastCloseCall: number,
}

export type KillEvent = {
	now: number,
	shotId: number,
	headshot: boolean,
	melee: boolean,
	healthShare: number, -- killer's health / max health (0..1)
}

export type Reward = { label: string, bonus: number }

function ComboLogic.new(): State
	return {
		streak = 0,
		lastKill = -math.huge,
		headChain = 0,
		shotId = nil,
		shotKills = 0,
		lastCloseCall = -math.huge,
	}
end

local function multiLabel(kills: number, cfg: any): string
	return cfg.MULTI_LABELS[kills] or cfg.MULTI_LABEL_MAX
end

-- Records a kill and returns the rewards it earned (possibly none), in display order.
function ComboLogic.onKill(state: State, e: KillEvent, cfg: any): { Reward }
	local rewards: { Reward } = {}
	-- streak
	if e.now - state.lastKill <= cfg.STREAK_WINDOW then
		state.streak += 1
	else
		state.streak = 1
	end
	state.lastKill = e.now
	for _, m in cfg.STREAKS do
		if state.streak == m.kills then
			table.insert(rewards, { label = m.label, bonus = m.bonus })
		end
	end
	-- multi-kill (same shot)
	if state.shotId == e.shotId then
		state.shotKills += 1
		table.insert(rewards, { label = multiLabel(state.shotKills, cfg), bonus = cfg.MULTI_BONUS_PER_EXTRA })
	else
		state.shotId = e.shotId
		state.shotKills = 1
	end
	-- headshot chain
	if e.headshot then
		state.headChain += 1
		if state.headChain % cfg.HEADSHOT_CHAIN == 0 then
			table.insert(rewards, { label = cfg.HEADSHOT_LABEL, bonus = cfg.HEADSHOT_BONUS })
		end
	else
		state.headChain = 0
	end
	-- close call
	if e.healthShare <= cfg.CLOSE_CALL_HEALTH and e.now - state.lastCloseCall >= cfg.CLOSE_CALL_COOLDOWN then
		state.lastCloseCall = e.now
		table.insert(rewards, { label = cfg.CLOSE_CALL_LABEL, bonus = cfg.CLOSE_CALL_BONUS })
	end
	if e.melee then
		table.insert(rewards, { label = cfg.MELEE_LABEL, bonus = 0 })
	end
	return rewards
end

-- Going down ends the streak and the headshot chain.
function ComboLogic.reset(state: State)
	state.streak = 0
	state.lastKill = -math.huge
	state.headChain = 0
	state.shotId = nil
	state.shotKills = 0
end

return table.freeze(ComboLogic)
