--!strict
-- PerkEffectsService (server, D-087): what Static Coil and Black Silk do (PerkExtraConfig; research/zombies/perks-extra.md).
--   Static Coil: a reload start shocks zombies around the player (bigger and stronger the emptier the mag); the 2nd,
--     3rd, 4th reload in a row hit 8 / 4 / 2 zombies, the 5th none, until COIL_RESET s pass without a reload. Kills
--     give +40, survivors are stunned. Going down releases one big shock.
--   Black Silk: a knife hit webs the zombie half the time; frag blasts web zombies near them; a zombie hitting you uses
--     one frag for a web blast at your feet. Webbed = slowed (or wrapped almost still when close), points over time.
-- Every dependency comes from Main (start(deps)), so this module requires no other service.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PerkExtraConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PerkExtraConfig"))

local PerkConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PerkConfig"))
local C = PerkExtraConfig
local L = PerkExtraConfig.logic

export type Handle = { id: number, model: Model, root: BasePart }
export type Deps = {
	hasPerk: (player: Player, perkId: string) -> boolean,
	getAlive: () -> { Handle },
	isAlive: (id: number) -> boolean,
	getHandle: (id: number) -> Handle?,
	damage: (player: Player, id: number, amount: number) -> boolean, -- true = killed (awards the kill)
	award: (player: Player, amount: number, reason: string) -> (),
	stun: (id: number, seconds: number, speedMult: number) -> (),
	stagger: (id: number, seconds: number, speedMult: number) -> (),
	useFrag: (player: Player) -> boolean,
	-- D-137
	giveAmmo: (player: Player, share: number) -> (),
	dropPouch: (at: Vector3) -> (),
}

local PerkEffectsService = {}
local deps: Deps? = nil

local coilCount: { [Player]: number } = {}
local coilLast: { [Player]: number } = {}
local lastContact: { [Player]: number } = {}
local webbed: { [number]: { token: number, highlight: Highlight? } } = {}
local webToken = 0

local function flash(at: Vector3, size: number, color: Color3, life: number)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 0.55
	p.Size = Vector3.one * size
	p.CFrame = CFrame.new(at)
	p.Parent = Workspace
	task.delay(life, function()
		p:Destroy()
	end)
end

local function nearest(center: Vector3, radius: number): { Handle }
	local d = deps :: Deps
	local out = {}
	for _, h in d.getAlive() do
		if (h.root.Position - center).Magnitude <= radius then
			table.insert(out, h)
		end
	end
	table.sort(out, function(a, b)
		return (a.root.Position - center).Magnitude < (b.root.Position - center).Magnitude
	end)
	return out
end

-- One shock: closest first, COIL_STEP s apart; kills +40, survivors stunned.
local function shock(player: Player, center: Vector3, radius: number, damage: number, limit: number?)
	local d = deps :: Deps
	flash(center, radius * 2, Color3.fromRGB(120, 200, 255), 0.25)
	local targets = nearest(center, radius)
	task.spawn(function()
		for i, h in targets do
			if limit and i > limit then
				break
			end
			if not d.isAlive(h.id) then
				continue
			end
			local killed = d.damage(player, h.id, damage)
			if killed then
				d.award(player, C.COIL_KILL_POINTS, "perk:coil_kill")
			else
				d.stun(h.id, C.COIL_STUN, C.COIL_STUN_SPEED)
			end
			task.wait(C.COIL_STEP)
		end
	end)
end

function PerkEffectsService.onReload(player: Player, mag: number, magMax: number)
	local d = deps
	if d == nil or not d.hasPerk(player, "perk_shock") then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local now = os.clock()
	if now - (coilLast[player] or -math.huge) > C.COIL_RESET then
		coilCount[player] = 0
	end
	coilLast[player] = now
	coilCount[player] = (coilCount[player] or 0) + 1
	local limit = L.coilLimit(coilCount[player])
	if limit == 0 then
		return
	end
	local radius, damage = L.coil(mag, magMax)
	shock(player, root.Position, radius, damage, limit)
end

function PerkEffectsService.onDowned(player: Player)
	local d = deps
	if d == nil or not d.hasPerk(player, "perk_shock") then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		shock(player, root.Position, C.COIL_DOWN_RADIUS, C.COIL_DOWN_DAMAGE, nil)
	end
end

-- Web one zombie: "cocoon" (almost still, can't attack) or "slow"; points every TIME / TICKS s while it lasts.
local function web(player: Player, h: Handle, kind: string)
	local d = deps :: Deps
	local time = if kind == "cocoon" then C.SILK_COCOON_TIME else C.SILK_SLOW_TIME
	local speed = if kind == "cocoon" then C.SILK_COCOON_SPEED else C.SILK_SLOW_SPEED
	local ticks = if kind == "cocoon" then C.SILK_COCOON_TICKS else C.SILK_SLOW_TICKS
	if kind == "cocoon" then
		d.stun(h.id, time, speed)
	else
		d.stagger(h.id, time, speed)
	end
	webToken += 1
	local token = webToken
	local entry = webbed[h.id]
	if entry and entry.highlight then
		entry.highlight:Destroy()
	end
	local hl = Instance.new("Highlight")
	hl.Name = "SilkWeb"
	hl.FillColor = Color3.fromRGB(235, 235, 240)
	hl.FillTransparency = if kind == "cocoon" then 0.35 else 0.7
	hl.OutlineColor = Color3.fromRGB(255, 255, 255)
	hl.OutlineTransparency = 0.4
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = h.model
	webbed[h.id] = { token = token, highlight = hl }
	task.spawn(function()
		for _ = 1, ticks do
			task.wait(time / ticks)
			local e = webbed[h.id]
			if e == nil or e.token ~= token or not d.isAlive(h.id) then
				break
			end
			if player.Parent then
				d.award(player, C.SILK_TICK_POINTS, "perk:silk_web")
			end
		end
		local e = webbed[h.id]
		if e and e.token == token then
			webbed[h.id] = nil
			if e.highlight then
				e.highlight:Destroy()
			end
		end
	end)
end

local function webBlast(player: Player, center: Vector3)
	flash(center, C.SILK_BLAST_RADIUS * 2, Color3.fromRGB(230, 230, 235), 0.35)
	for _, h in nearest(center, C.SILK_BLAST_RADIUS) do
		web(player, h, L.webKind((h.root.Position - center).Magnitude))
	end
end

function PerkEffectsService.onKnifeHit(player: Player, zombieId: number, at: Vector3)
	local d = deps
	if d == nil or not d.hasPerk(player, "perk_silk") or math.random() > C.SILK_KNIFE_CHANCE then
		return
	end
	local h = d.getHandle(zombieId)
	if h and d.isAlive(zombieId) then
		web(player, h, L.webKind((h.root.Position - at).Magnitude))
	end
end

function PerkEffectsService.onFragBlast(player: Player, center: Vector3)
	local d = deps
	if d and d.hasPerk(player, "perk_silk") then
		webBlast(player, center)
	end
end

-- A zombie's hit landed on `player` (before damage): with Black Silk and a frag, a web blast goes off at their feet.
function PerkEffectsService.onZombieHit(player: Player)
	local d = deps
	if d == nil or not d.hasPerk(player, "perk_silk") then
		return
	end
	local now = os.clock()
	if now - (lastContact[player] or -math.huge) < C.SILK_CONTACT_COOLDOWN then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") or not d.useFrag(player) then
		return
	end
	lastContact[player] = now
	webBlast(player, root.Position)
end

-- D-137: a kill by `player` (Leech Root, Grave Robber, Silk Pouch).
function PerkEffectsService.onKill(player: Player, zombieId: number, at: Vector3)
	local d = deps
	if d == nil then
		return
	end
	if d.hasPerk(player, "perk_leech") and player:GetAttribute("LifeState") == "Alive" then
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + PerkConfig.LEECH_HEAL)
		end
	end
	if d.hasPerk(player, "perk_scavenger") and math.random() < PerkConfig.SCAVENGE_CHANCE then
		d.giveAmmo(player, PerkConfig.SCAVENGE_SHARE)
	end
	if webbed[zombieId] and d.hasPerk(player, "perk_silk") and math.random() < PerkConfig.SILK_POUCH_CHANCE then
		d.dropPouch(at)
	end
end

function PerkEffectsService.start(d: Deps)
	deps = d
	Players.PlayerRemoving:Connect(function(player: Player)
		coilCount[player] = nil
		coilLast[player] = nil
		lastContact[player] = nil
	end)
end

return PerkEffectsService
