--!strict
-- MeleeService (owner request 2026-12-05): the quick knife. Remote MeleeRemotes.Stab (C->S: origin, direction).
-- Validated: types, finite, unit direction, origin within MAX_ORIGIN_OFFSET of the head, Alive, COOLDOWN.
-- The cut goes through DamageService.resolveShot with a melee def (cone, line of sight, MAX_TARGETS), so points
-- (melee kill bonus), stats, combos and hit markers work like any other kill.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MeleeConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MeleeConfig"))
local WeaponConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WeaponConfig"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))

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

local function onStab(player: Player, origin: any, direction: any)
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
		or (head.Position - origin).Magnitude > MeleeConfig.MAX_ORIGIN_OFFSET
	then
		return
	end
	lastStab[player] = now
	nextShotId -= 1
	DamageService.resolveShot(player, DEF, origin, direction.Unit, nextShotId)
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
end

function MeleeService.start()
	Players.PlayerRemoving:Connect(function(p: Player)
		lastStab[p] = nil
	end)
end

return MeleeService
