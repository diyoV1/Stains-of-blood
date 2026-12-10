--!strict
-- TrapService (server, gap step 13, owner go 2026-12-05): the Shock Gate electric trap (TrapConfig for the rules).
--   * Every InteractSlot of Kind "trap": the slot part is the trap AREA (invisible). Two iron posts stand at its sides
--     with shock bars between them; a switch box with the prompt stands just outside one side.
--   * Buy (Config[CostKey], 1000): needs the power on maps with a switch. On for ACTIVE_TIME: every TICK the area is
--     checked (GetPartBoundsInBox): zombies inside die (no kill points), standing players inside are shocked
--     (TrapConfig.logic.shock: downed, or 50 damage with the health perk). Then COOLDOWN, then buyable again.
--   * The switch light: green ready, red running, amber cooling down, dark without power.
-- Clients only trigger the prompt; the server checks reach, power, phase and Blood.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local SoundConfig = require(Shared:WaitForChild("SoundConfig"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local Trap = require(Shared:WaitForChild("TrapConfig"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local InteractionService = require(script.Parent:WaitForChild("InteractionService"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))
local PerkService = require(script.Parent:WaitForChild("PerkService"))
local PlayerStateService = require(script.Parent:WaitForChild("PlayerStateService"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

local C = Trap.config
local L = Trap.logic

local TrapService = {}

type TrapState = {
	id: string,
	area: BasePart,
	switch: BasePart,
	lamp: BasePart,
	light: PointLight,
	bars: { BasePart },
	prompt: ProximityPrompt,
	cost: number,
	boughtAt: number?,
	token: number,
}

local traps: { TrapState } = {}
local mapHasPower = false
local lastShock: { [Player]: number } = {}

local IRON = Color3.fromRGB(40, 38, 36)
local ZAP = Color3.fromRGB(120, 200, 255)
local GREEN = Color3.fromRGB(60, 220, 90)
local RED = Color3.fromRGB(240, 40, 30)
local AMBER = Color3.fromRGB(255, 170, 40)

local function powered(): boolean
	return not (C.REQUIRE_POWER and mapHasPower) or ZoneService.hasFlag("power_on")
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.CanQuery = false
	p.CanTouch = false
	p.Parent = parent
	return p
end

local function refresh(t: TrapState)
	local phase, left = L.phase(os.clock(), t.boughtAt)
	local on = powered()
	local color = if not on
		then Color3.fromRGB(30, 30, 30)
		elseif phase == "ready" then GREEN
		elseif phase == "active" then RED
		else AMBER
	t.lamp.Color = color
	t.light.Color = color
	t.light.Enabled = on
	for _, b in t.bars do
		b.Transparency = if phase == "active" then 0.15 else 1
	end
	t.prompt.Enabled = on and phase == "ready"
	t.prompt.ObjectText = if not on
		then C.DISPLAY_NAME .. "  needs power"
		else string.format("%s  %d %s", C.DISPLAY_NAME, t.cost, EconomyConfig.CURRENCY_NAME)
	if phase == "cooldown" then
		t.switch:SetAttribute("TrapCooldown", math.ceil(left))
	else
		t.switch:SetAttribute("TrapCooldown", nil)
	end
end

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include

-- One check of the running trap: zap what stands in it.
local function zap(t: TrapState)
	local include: { Instance } = {}
	local zombies = Workspace:FindFirstChild("Zombies")
	if zombies then
		table.insert(include, zombies)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(include, p.Character)
		end
	end
	overlap.FilterDescendantsInstances = include
	local hitZombies: { [number]: boolean } = {}
	local hitPlayers: { [Player]: boolean } = {}
	for _, hit in Workspace:GetPartBoundsInBox(t.area.CFrame, t.area.Size, overlap) do
		local model = hit:FindFirstAncestorOfClass("Model")
		while model and model.Parent and model.Parent:IsA("Model") do
			model = model.Parent :: Model -- the outer zombie / character model
		end
		if model == nil then
			continue
		end
		local zid = model:GetAttribute("ZombieId")
		if type(zid) == "number" then
			hitZombies[zid] = true
		else
			local p = Players:GetPlayerFromCharacter(model)
			if p then
				hitPlayers[p] = true
			end
		end
	end
	for zid in hitZombies do
		if NPCService.isAlive(zid) then
			local health = NPCService.getHealth(zid)
			NPCService.damage(zid, (health or 1e6) + 666, nil)
		end
	end
	local now = os.clock()
	for p in hitPlayers do
		if PlayerStateService.getState(p) ~= "Alive" then
			continue
		end
		if now - (lastShock[p] or -math.huge) < C.PLAYER_HIT_INTERVAL then
			continue
		end
		lastShock[p] = now
		local humanoid = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		local result, damage = L.shock(PerkService.hasPerk(p, C.HEALTH_PERK), if humanoid then humanoid.Health else 0)
		PlayerStateService.damage(p, if result == "down" then 1e6 else damage)
	end
end

local function onBuy(t: TrapState, player: Player)
	if not powered() or (L.phase(os.clock(), t.boughtAt)) ~= "ready" then
		return
	end
	if PlayerStateService.getState(player) ~= "Alive" then
		return
	end
	if not InteractionService.canBuy(player, t.switch, EconomyConfig.PROMPT_DISTANCE + 3) then
		return
	end
	if not EconomyService.trySpend(player, t.cost, "trap:" .. t.id) then
		return
	end
	t.boughtAt = os.clock()
	t.token += 1
	-- D-133: crackles while it is on
	local hum = Instance.new("Sound")
	hum.SoundId = SoundConfig.MISC.TRAP_ZAP
	hum.Looped = true
	hum.Volume = 0.6
	hum.PlaybackSpeed = 0.45
	hum.RollOffMaxDistance = 70
	hum.Parent = t.switch
	hum:Play()
	local token = t.token
	refresh(t)
	print(string.format("[TrapService] %s turned on %s", player.Name, t.id))
	task.spawn(function()
		while token == t.token do
			local phase = L.phase(os.clock(), t.boughtAt)
			if phase == "active" then
				zap(t)
			elseif hum.Parent then
				hum:Destroy()
			end
			refresh(t)
			if phase == "ready" then
				return
			end
			task.wait(C.TICK)
		end
		hum:Destroy()
	end)
end

local function build(id: string, area: BasePart, cost: number)
	area.Transparency = 1
	area.CanCollide = false
	area.CanQuery = false
	area.CanTouch = false
	local model = Instance.new("Model")
	model.Name = "ShockGate_" .. id
	local cf, size = area.CFrame, area.Size
	local floorY = -size.Y / 2
	local postH = math.min(size.Y, 7)
	local bars: { BasePart } = {}
	for _, side in { -1, 1 } do
		part(
			model,
			"Post",
			Vector3.new(0.6, postH, 0.6),
			cf * CFrame.new(side * size.X / 2, floorY + postH / 2, 0),
			IRON,
			Enum.Material.Metal
		)
	end
	for i = 1, 4 do
		local bar = part(
			model,
			"ShockBar",
			Vector3.new(size.X, 0.12, 0.12),
			cf * CFrame.new(0, floorY + i * postH / 5, 0),
			ZAP,
			Enum.Material.Neon
		)
		bar.CanCollide = false
		bar.Transparency = 1
		table.insert(bars, bar)
	end
	local switch = part(
		model,
		"Switch",
		Vector3.new(1.2, 1.8, 0.6),
		cf * CFrame.new(size.X / 2 + 1.4, floorY + 3.2, 0),
		IRON,
		Enum.Material.Metal
	)
	part(
		model,
		"SwitchPole",
		Vector3.new(0.3, 2.3, 0.3),
		cf * CFrame.new(size.X / 2 + 1.4, floorY + 1.15, 0),
		IRON,
		Enum.Material.Metal
	)
	local lamp = part(
		model,
		"Lamp",
		Vector3.new(0.5, 0.5, 0.5),
		switch.CFrame * CFrame.new(0, 1.15, 0),
		GREEN,
		Enum.Material.Neon
	)
	local light = Instance.new("PointLight")
	light.Range = 8
	light.Brightness = 1.5
	light.Parent = lamp
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = "Turn on"
	pp.KeyboardKeyCode = Enum.KeyCode.F
	pp.GamepadKeyCode = Enum.KeyCode.ButtonX
	pp.HoldDuration = 0.3
	pp.RequiresLineOfSight = false
	pp.MaxActivationDistance = EconomyConfig.PROMPT_DISTANCE
	pp.Parent = switch
	model.Parent = area.Parent
	local t: TrapState = {
		id = id,
		area = area,
		switch = switch,
		lamp = lamp,
		light = light,
		bars = bars,
		prompt = pp,
		cost = cost,
		boughtAt = nil,
		token = 0,
	}
	pp.Triggered:Connect(function(player: Player)
		onBuy(t, player)
	end)
	table.insert(traps, t)
	refresh(t)
end

-- New game: every trap off and ready.
function TrapService.resetGame()
	for _, t in traps do
		t.token += 1
		t.boughtAt = nil
		refresh(t)
	end
end

function TrapService.init()
	for _, slot in MapMarkers.getInteractSlots() do
		if slot.kind == "power" then
			mapHasPower = true
		end
	end
	for _, slot in MapMarkers.getInteractSlots() do
		local ref = slot.ref :: Instance?
		local cost = (Config :: any)[slot.costKey]
		if slot.kind == "trap" and ref and ref:IsA("BasePart") and type(cost) == "number" then
			build(slot.slotId, ref, cost)
		end
	end
	print(string.format("[TrapService] %d trap(s)", #traps))
end

function TrapService.start()
	task.spawn(function()
		local state = ReplicatedStorage:WaitForChild("GameState", 30)
		if state then
			state:GetAttributeChangedSignal("PowerOn"):Connect(function()
				for _, t in traps do
					refresh(t)
				end
			end)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastShock[p] = nil
	end)
end

return TrapService
