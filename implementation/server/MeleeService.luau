--!strict
-- MeleeService (owner request 2026-12-05): the quick knife. Remote MeleeRemotes.Stab (C->S: origin, direction).
-- Validated: types, finite, unit direction, origin within MAX_ORIGIN_OFFSET of the head, Alive, COOLDOWN.
-- The cut goes through DamageService.resolveShot with a melee def (cone, line of sight, MAX_TARGETS), so points
-- (melee kill bonus), stats, combos and hit markers work like any other kill.
-- Gap step 23 (2026-12-05): a 3rd Stab argument `lunged` (boolean) widens the origin check by LUNGE_TRAVEL (the client
-- moved toward a zombie just before the cut). InteractSlot Kind "meleebuy" = the Butcher's Hook knife upgrade
-- (Config.MELEE_UPGRADE_COST, Player attribute KnifeUpgrade; the knife then deals UPGRADE_DAMAGE); a new game
-- takes it back (MeleeService.resetGame).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MeleeConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MeleeConfig"))
local WeaponConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WeaponConfig"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local EconomyConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("EconomyConfig"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local InteractionService = require(script.Parent:WaitForChild("InteractionService"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))

local MeleeService = {}

local lastStab: { [Player]: number } = {}
local nextShotId = -1000000 -- negative and far from the grenade ids

local function finite(v: Vector3): boolean
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z and v.Magnitude < 1e6
end

local function knifeDef(): any
	local base = WeaponConfig.get("nightcleaver")
	local def: any = if base then table.clone(base :: any) else {}
	def.id = MeleeConfig.MODEL_ID
	def.displayName = "Knife"
	def.ATTACK = "melee"
	def.DAMAGE = MeleeConfig.DAMAGE
	def.HEADSHOT_MULT = 1
	def.LIMB_MULT = 1
	def.MELEE_RANGE = MeleeConfig.RANGE
	def.MELEE_ARC_DEG = MeleeConfig.ARC_DEG
	def.MELEE_MAX_TARGETS = MeleeConfig.MAX_TARGETS
	return def
end
local DEF = knifeDef()
local UPGRADED_DEF = table.clone(DEF)
UPGRADED_DEF.DAMAGE = MeleeConfig.UPGRADE_DAMAGE
UPGRADED_DEF.displayName = MeleeConfig.UPGRADE_NAME

-- D-122 Gutting Blade (bayonet attachment): the knife hits harder and reaches farther while the gun in hand has it.
local AttachmentConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AttachmentConfig"))
local WeaponKits = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WeaponKits"))
local function bayonetOf(def: any): any
	local out = table.clone(def)
	out.DAMAGE = def.DAMAGE * AttachmentConfig.config.BAYONET_DAMAGE
	out.MELEE_RANGE = def.MELEE_RANGE * AttachmentConfig.config.BAYONET_RANGE
	return out
end
local BAYONET_DEF, BAYONET_UPGRADED_DEF = bayonetOf(DEF), bayonetOf(UPGRADED_DEF)
local function hasBayonet(player: Player): boolean
	local weaponId = player:GetAttribute("WeaponId")
	if type(weaponId) ~= "string" then
		return false
	end
	return AttachmentConfig.logic.withFx(WeaponKits.kitOf(player, weaponId), "bayonet") ~= nil
end

-- D-087: told when a knife hit lands on a zombie that survives (Black Silk webs).
local hitHook: ((player: Player, zombieId: number, at: Vector3) -> ())? = nil
function MeleeService.setHitHook(fn: ((player: Player, zombieId: number, at: Vector3) -> ())?)
	hitHook = fn
end

local function onStab(player: Player, origin: any, direction: any, lunged: any)
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then
		return
	end
	if not finite(origin) or not finite(direction) then
		return
	end
	local mag = direction.Magnitude
	if mag < 0.9 or mag > 1.1 then
		return
	end
	local now = os.clock()
	if now - (lastStab[player] or -math.huge) < MeleeConfig.COOLDOWN * 0.9 then
		return
	end
	local state = player:GetAttribute("LifeState")
	if state ~= nil and state ~= "Alive" then
		return
	end
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if
		head == nil
		or not head:IsA("BasePart")
		or (head.Position - origin).Magnitude
			> MeleeConfig.MAX_ORIGIN_OFFSET + (if lunged == true then MeleeConfig.LUNGE_TRAVEL else 0)
	then
		return
	end
	lastStab[player] = now
	nextShotId -= 1
	local upgraded = player:GetAttribute(MeleeConfig.UPGRADE_ATTRIBUTE) == true
	local def = if hasBayonet(player)
		then (if upgraded then BAYONET_UPGRADED_DEF else BAYONET_DEF)
		else (if upgraded then UPGRADED_DEF else DEF)
	local result = DamageService.resolveShot(player, def, origin, direction.Unit, nextShotId)
	local hook = hitHook
	if hook and result.zombieId and not result.killed then
		task.spawn(hook, player, result.zombieId, result.position)
	end
end

-- The Butcher's Hook station: a dark board on the wall with a hook outline and a buy prompt.
local function buildStation(anchor: BasePart)
	anchor.Transparency = 1
	local cost = Config.MELEE_UPGRADE_COST
	local function part(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat
		p.Parent = anchor.Parent
		return p
	end
	local cf = anchor.CFrame
	local board =
		part("HookBoard", Vector3.new(2.4, 2.4, 0.2), cf, Color3.fromRGB(40, 26, 20), Enum.Material.WoodPlanks)
	local iron = Color3.fromRGB(70, 66, 62)
	part("HookShaft", Vector3.new(0.18, 1.4, 0.12), cf * CFrame.new(0, 0.3, -0.16), iron, Enum.Material.Metal)
	part("HookCurve", Vector3.new(0.6, 0.18, 0.12), cf * CFrame.new(0.21, -0.4, -0.16), iron, Enum.Material.Metal)
	part("HookTip", Vector3.new(0.18, 0.45, 0.12), cf * CFrame.new(0.42, -0.22, -0.16), iron, Enum.Material.Metal)
	part(
		"HookGrip",
		Vector3.new(0.3, 0.6, 0.2),
		cf * CFrame.new(0, 1.05, -0.16),
		Color3.fromRGB(90, 30, 20),
		Enum.Material.Fabric
	)
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = "Buy " .. MeleeConfig.UPGRADE_NAME
	pp.ObjectText = string.format("Knife upgrade  %d %s", cost, EconomyConfig.CURRENCY_NAME)
	pp.KeyboardKeyCode = Enum.KeyCode.F
	pp.GamepadKeyCode = Enum.KeyCode.ButtonX
	pp.HoldDuration = 0.4
	pp.RequiresLineOfSight = false
	pp.MaxActivationDistance = EconomyConfig.PROMPT_DISTANCE
	pp.Parent = board
	pp.Triggered:Connect(function(player: Player)
		if player:GetAttribute(MeleeConfig.UPGRADE_ATTRIBUTE) == true then
			return
		end
		local life = player:GetAttribute("LifeState")
		if life ~= nil and life ~= "Alive" then
			return
		end
		if not InteractionService.canBuy(player, anchor, EconomyConfig.PROMPT_DISTANCE + 3) then
			return
		end
		if EconomyService.trySpend(player, cost, "melee_upgrade") then
			player:SetAttribute(MeleeConfig.UPGRADE_ATTRIBUTE, true)
			player:SetAttribute("NoticeToast", MeleeConfig.UPGRADE_NAME .. " in hand|" .. tostring(os.clock()))
		end
	end)
end

function MeleeService.resetGame()
	for _, p in Players:GetPlayers() do
		p:SetAttribute(MeleeConfig.UPGRADE_ATTRIBUTE, nil)
	end
end

function MeleeService.init()
	local folder = ReplicatedStorage:FindFirstChild(MeleeConfig.REMOTES_FOLDER)
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = MeleeConfig.REMOTES_FOLDER
		folder.Parent = ReplicatedStorage
	end
	local stab = Instance.new("RemoteEvent")
	stab.Name = MeleeConfig.STAB_REMOTE
	stab.Parent = folder
	stab.OnServerEvent:Connect(onStab)
	for _, slot in if MapMarkers.hasMap() then MapMarkers.getInteractSlots() else {} do -- no-map / PvP places
		local ref = slot.ref :: Instance?
		if slot.kind == "meleebuy" and ref and ref:IsA("BasePart") then
			buildStation(ref)
		end
	end
end

function MeleeService.start()
	Players.PlayerRemoving:Connect(function(p: Player)
		lastStab[p] = nil
	end)
end

return MeleeService
