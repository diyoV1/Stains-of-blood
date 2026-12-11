--!strict
-- NPCService: creates, pools and despawns zombie models; owns authoritative zombie health on the server.
-- Spec: architecture/game-systems.md, NPCService row "Create/pool/destroy zombie models, server health, network
-- ownership" (D-003, APPROVED); prototype order step after Config; go-ahead D-010.
-- Rig: Humanoid R6, alive cap Config.ZOMBIE_AI_LIMIT — D-005 PROVISIONAL (benchmark M1 only).
-- Research: research/zombies/zombie-health.md (max health per round via RoundFormulas.zombieHealth).
--
-- Scope: no AI, no spawn loop, no zones (later services). Server only.
--
-- Authority model ([ROBLOX]):
--   * Authoritative health lives in a ZombieHealth state held in this module, never in the Humanoid.
--   * The Humanoid is only a movement/physics controller: its own Health is never changed and its Dead state is
--     disabled, so engine effects (e.g. neck joint loss) cannot kill a zombie behind our back.
--   * Model attributes Health / MaxHealth / ZombieId / Dead mirror the state for client display only. Clients
--     cannot change them for anyone else (client-side attribute writes do not replicate).
--   * All parts are server network-owned (SetNetworkOwner(nil)) every time a model enters the workspace.
--
-- Lifecycle: init() (no yield) -> start() (builds the zombie template; may yield on the Async character API).
-- spawn() before start() is an error.
--
-- Spawn position contract: `cframe.Position` is the point on the floor where the zombie's feet go; the zombie
-- faces cframe.LookVector projected onto the horizontal plane.
--
-- Pooling: despawned models are parked (Parent = nil) in a pool of at most Config.ZOMBIE_POOL_SIZE and reused
-- by later spawns; extra or damaged models are destroyed. A model whose root part is destroyed by the engine
-- (e.g. fell below FallenPartsDestroyHeight) is despawned without a Died event and never pooled.
--
-- Presentation ([ROBLOX], server side; animations on a server-owned Animator replicate to clients):
--   * Animations: stock Roblox R6 assets (ZombiePresentationLogic.ANIMATION_IDS). Locomotion (idle/walk/run) follows
--     Humanoid.Running (event driven, no per-zombie loop); playback rate = WalkSpeed / Config.ZOMBIE_ANIM_REFERENCE_SPEED.
--     The attack swing is played via NPCService.playAttack (ZombieAIService calls it on the melee windup).
--   * Ragdoll death: on the killing hit every Motor6D (except the invisible root joint) is disabled and replaced by a
--     BallSocketConstraint, and the body gets a push away from the damage source. Ragdolled models are NEVER pooled:
--     they are destroyed when the corpse delay ends. Restoring a ragdoll (Motor6Ds, part poses, attachments,
--     constraints, velocities, collision flags) is more fragile than cloning a fresh R6 template, and corpses are rare
--     compared with the pool-saving cases (stuck/explicit despawns still pool).
--   * Corpses use collision group "ZombieCorpses": collide with the world (Default) only, not with Players/Zombies/
--     each other (Config.ZOMBIE_CORPSE_COLLIDES_WITH_PLAYERS = false).
--   * D-020 (ZombieFxConfig.CLIENT_RAGDOLL = true, the default): the server does NOT ragdoll. On the killing hit the body is
--     frozen in place (root anchored, animations stopped, parts moved to "ZombieCorpses" so shots pass through) and pooled
--     after ZombieFxConfig.DEATH_HANDOFF_TIME; every client copies it into its own ragdoll (ZombieFxController). Frozen
--     models ARE pooled: spawn() undoes the freeze. The server ragdoll above stays as the fallback (flag false).

local InsertService = game:GetService("InsertService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local SoundConfig = require(Shared:WaitForChild("SoundConfig"))
local ZombieFxConfig = require(Shared:WaitForChild("ZombieFxConfig"))
local RoundFormulas = require(Shared:WaitForChild("RoundFormulas"))
local Signal = require(Shared:WaitForChild("Signal"))
local Presentation = require(Shared:WaitForChild("ZombiePresentationLogic"))
local ZombieHealth = require(Shared:WaitForChild("ZombieHealth"))
local ZombieBodyConfig = require(Shared:WaitForChild("ZombieBodyConfig"))
local ZombieLookConfig = require(Shared:WaitForChild("ZombieLookConfig"))

-- D-094: the difficulty picked with the map (Normal when none).
local DifficultyConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DifficultyConfig"))
local function difficulty(): DifficultyConfig.Preset
	return DifficultyConfig.logic.preset(ReplicatedStorage:GetAttribute(DifficultyConfig.ATTRIBUTE))
end

export type ZombieHandle = {
	id: number,
	model: Model,
	root: BasePart,
	humanoid: Humanoid,
	round: number,
	maxHealth: number,
}

-- Who/what caused damage (a Player, a hazard name, ...). Opaque to this service; passed through to Died.
export type DamageSource = any

type PooledModel = {
	model: Model,
	root: BasePart,
	humanoid: Humanoid,
	parts: { BasePart },
	broken: boolean,
	destroyingConn: RBXScriptConnection,
	tracks: { [string]: AnimationTrack }?,
	runningConn: RBXScriptConnection?,
	locomotion: Presentation.Locomotion?,
	animating: boolean, -- true while the zombie is alive in play (gates Humanoid.Running handling)
	ragdolled: boolean, -- true once the body was turned into a ragdoll: never pooled
	frozen: boolean, -- true while the body is frozen for the client ragdoll hand-off (D-020); undone on reuse
	groups: { [BasePart]: string }, -- collision groups before the freeze
	look: { [BasePart]: number }, -- template Transparency per part, restored on every spawn (invisible-zombie fix)
}

type ZombieRecord = {
	handle: ZombieHandle,
	pooled: PooledModel,
	health: ZombieHealth.Health,
	alive: boolean,
}

-- Humanoid states never needed by zombies (same set as the NPC benchmark, D-009) plus Dead (see header).
local DISABLED_STATES: { Enum.HumanoidStateType } = {
	Enum.HumanoidStateType.Climbing,
	Enum.HumanoidStateType.Swimming,
	Enum.HumanoidStateType.Seated,
	Enum.HumanoidStateType.Ragdoll,
	Enum.HumanoidStateType.FallingDown,
	Enum.HumanoidStateType.GettingUp,
	Enum.HumanoidStateType.Flying,
	Enum.HumanoidStateType.StrafingNoPhysics,
	Enum.HumanoidStateType.Dead,
}

-- Placeholder look ([ROBLOX] original art, not BO3 content).
local SKIN_COLOR = Color3.fromRGB(104, 118, 86) -- 2026-12-04: greyer, sicker green
local SHIRT_COLOR = Color3.fromRGB(70, 60, 55)
local PANTS_COLOR = Color3.fromRGB(45, 45, 60)

-- Classic R6 part sizes (studs) for the in-code fallback rig.
local R6_TORSO_SIZE = Vector3.new(2, 2, 1)
local R6_HEAD_SIZE = Vector3.new(2, 1, 1)
local R6_LIMB_SIZE = Vector3.new(1, 2, 1)

-- Presentation constants ([ROBLOX] HYPOTHESIS).
local CORPSE_GROUP = "ZombieCorpses"
local IDLE_BELOW_SPEED = 0.5 -- studs/s: Humanoid.Running below this shows the idle animation
local ANIM_FADE = 0.15 -- seconds
-- Ragdoll joint limits in degrees: { cone half-angle, twist half-angle }.
local RAGDOLL_LIMITS: { [string]: { number } } = {
	Neck = { 45, 30 },
	["Left Shoulder"] = { 100, 45 },
	["Right Shoulder"] = { 100, 45 },
	["Left Hip"] = { 70, 25 },
	["Right Hip"] = { 70, 25 },
}
local RAGDOLL_DEFAULT_LIMIT = { 60, 30 }
local ROOT_JOINT = "RootJoint" -- HumanoidRootPart <-> Torso: kept as a rigid joint

-- Small lift so a spawned rig settles onto the floor instead of starting interpenetrated.
local SPAWN_LIFT = 0.1

local NPCService = {}

-- Fired as (id: number, source: DamageSource, position: Vector3) on the hit that kills a zombie.
NPCService.Died = Signal.new()
-- Fired as (id: number) whenever a zombie's model leaves play (after death delay, explicit despawn, or breakage).
NPCService.Despawned = Signal.new()

local initialised = false
local started = false
local folder: Folder? = nil
local formulas: RoundFormulas.Formulas? = nil
local healthByRound: { [number]: number } = {}
local template: Model? = nil
local templateSource = "none" -- "description" | "manual"
local rootHeight = 3 -- root centre above feet, measured from the template in start()
local records: { [number]: ZombieRecord } = {}
local idByModel: { [Model]: number } = {}
local pool: { PooledModel } = {}
local alive = 0
local nextId = 0
local spawnedTotal = 0

-- Debug counter (item 1, invisible zombies): the client overlay compares these with what it can see.
local function publishCounts()
	if folder then
		folder:SetAttribute("Alive", alive)
		folder:SetAttribute("SpawnedTotal", spawnedTotal)
		folder:SetAttribute("Pooled", #pool)
	end
end

-- Model construction ---------------------------------------------------------------------------------------

local function newPart(name: string, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

-- In-code R6 rig (fallback when the character API fails, e.g. offline/no asset access). Same joint layout as the
-- benchmark's manual rig; static pose only (no animations yet).
local function buildManualR6(): Model
	local model = Instance.new("Model")

	local root = newPart("HumanoidRootPart", R6_TORSO_SIZE, SKIN_COLOR)
	root.Transparency = 1
	root.CanCollide = false
	root.Parent = model

	local torso = newPart("Torso", R6_TORSO_SIZE, SHIRT_COLOR)
	torso.Parent = model
	local head = newPart("Head", R6_HEAD_SIZE, SKIN_COLOR)
	head.Parent = model
	local limbs: { [string]: Part } = {}
	for _, name in { "Left Arm", "Right Arm" } do
		limbs[name] = newPart(name, R6_LIMB_SIZE, SKIN_COLOR)
	end
	for _, name in { "Left Leg", "Right Leg" } do
		limbs[name] = newPart(name, R6_LIMB_SIZE, PANTS_COLOR)
	end
	for _, limb in limbs do
		limb.CanCollide = false
		limb.Parent = model
	end

	local function motor(name: string, part0: BasePart, part1: BasePart, c0: CFrame, c1: CFrame)
		local m = Instance.new("Motor6D")
		m.Name = name
		m.Part0 = part0
		m.Part1 = part1
		m.C0 = c0
		m.C1 = c1
		m.Parent = part0
	end
	motor("RootJoint", root, torso, CFrame.identity, CFrame.identity)
	motor("Neck", torso, head, CFrame.new(0, 1, 0), CFrame.new(0, -0.5, 0))
	motor("Left Shoulder", torso, limbs["Left Arm"], CFrame.new(-1, 0.5, 0), CFrame.new(0.5, 0.5, 0))
	motor("Right Shoulder", torso, limbs["Right Arm"], CFrame.new(1, 0.5, 0), CFrame.new(-0.5, 0.5, 0))
	motor("Left Hip", torso, limbs["Left Leg"], CFrame.new(-1, -1, 0), CFrame.new(-0.5, 1, 0))
	motor("Right Hip", torso, limbs["Right Leg"], CFrame.new(1, -1, 0), CFrame.new(0.5, 1, 0))

	-- root at y = 3 so the feet are at y = 0
	local rootCf = CFrame.new(0, 3, 0)
	root.CFrame = rootCf
	torso.CFrame = rootCf
	head.CFrame = rootCf * CFrame.new(0, 1.5, 0)
	limbs["Left Arm"].CFrame = rootCf * CFrame.new(-1.5, 0, 0)
	limbs["Right Arm"].CFrame = rootCf * CFrame.new(1.5, 0, 0)
	limbs["Left Leg"].CFrame = rootCf * CFrame.new(-0.5, -2, 0)
	limbs["Right Leg"].CFrame = rootCf * CFrame.new(0.5, -2, 0)

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R6
	humanoid.Parent = model
	return model
end

local function buildDescription(): HumanoidDescription
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = SKIN_COLOR
	description.LeftArmColor = SKIN_COLOR
	description.RightArmColor = SKIN_COLOR
	description.TorsoColor = SHIRT_COLOR
	description.LeftLegColor = PANTS_COLOR
	description.RightLegColor = PANTS_COLOR
	return description
end

-- Run item 2: invisible hit parts welded to the body (ZombieBodyConfig.HITBOXES). The visible parts stop answering
-- raycasts (CanQuery = false) so DamageService only ever hits a hitbox and gets an exact location from its name.
-- Hitboxes never collide (CanCollide/CanTouch false, Massless) and do not change the Humanoid's physics.
local function addHitboxes(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanQuery = false
		end
	end
	for _, spec in ZombieBodyConfig.HITBOXES do
		local body = model:FindFirstChild(spec.attach)
		if body == nil or not body:IsA("BasePart") then
			warn("[NPCService] no body part for hitbox " .. spec.name)
			continue
		end
		local box = Instance.new("Part")
		box.Name = spec.name
		box.Size = Vector3.new(spec.size[1], spec.size[2], spec.size[3])
		box.CFrame = body.CFrame
		box.Transparency = 1
		box.CanCollide = false
		box.CanTouch = false
		box.CanQuery = true
		box.Massless = true
		box.CastShadow = false
		box:SetAttribute("Hitbox", true)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = body
		weld.Part1 = box
		weld.Parent = box
		box.Parent = model
	end
end

-- Owner request 2026-12-04 (zombie model): no default smiley. The face decal is removed and two small glowing eyes are
-- welded in front of the head. Parts (not a SurfaceGui) so they scale with ScaleTo, hide with the body
-- (LocalTransparencyModifier) and come off with the head on a head pop (client, name "ZombieEye").
local EYE_COLOR = Color3.fromRGB(255, 70, 40)
-- Owner request 2026-12-04 ("style more than 3 or 4 zombies"): per-spawn look from ZombieLookConfig.pick(id): skin,
-- shirt, pants, sleeves and small welded gear parts (hard hat, helmet, cap, hood, gas mask, bandage, vest, lab coat).
-- Gear never collides or answers raycasts (hitboxes do the hit detection) and is massless. Old gear is removed on reuse.
local GEAR_NAME = "LookGear"
local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end
local function gearPart(
	model: Model,
	attach: BasePart,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = GEAR_NAME
	p.Size = size
	p.Shape = shape or Enum.PartType.Block
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CFrame = cf
	local w = Instance.new("WeldConstraint")
	w.Part0 = attach
	w.Part1 = p
	w.Parent = p
	p.Parent = model
	return p
end
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- cylinder axis (X) pointing up

-- D-140 wounds ------------------------------------------------------------------------------------------------------

local MEAT = Color3.fromRGB(74, 10, 10)
local BONE = Color3.fromRGB(176, 160, 124)
local TOOTH = Color3.fromRGB(150, 130, 84)
local ribsMesh: MeshPart? = nil

-- Fetches the open chest once; zombies spawned before it arrives simply have none.
local function loadRibs()
	local ok, got = pcall(InsertService.LoadAsset, InsertService, ZombieLookConfig.RIBS_ASSET)
	if not ok then
		warn("[NPCService] ribs mesh did not load: " .. tostring(got))
		return
	end
	local mesh = (got :: Instance):FindFirstChildWhichIsA("MeshPart", true)
	if mesh then
		mesh:ClearAllChildren()
		mesh.Name = GEAR_NAME
		mesh.Color, mesh.Material = BONE, Enum.Material.SmoothPlastic
		mesh.Anchored, mesh.CanCollide, mesh.CanQuery, mesh.CanTouch = false, false, false, false
		mesh.Massless, mesh.CastShadow = true, false
		mesh.Parent = nil
		ribsMesh = mesh
	end
	(got :: Instance):Destroy()
end

local function applyWounds(model: Model, head: BasePart, torso: BasePart, u: number, id: number, gear: { any })
	local h, t = head.CFrame, torso.CFrame
	local rng = Random.new(id)
	local function quiet(p: BasePart)
		p.CastShadow = false
		p:SetAttribute("Wound", true) -- chapter 4's human fighters take these off again
	end
	-- grime on the chest and the legs: one texture object per part that shows it
	local tex = ZombieLookConfig.GRIME[id % #ZombieLookConfig.GRIME + 1]
	for _, name in { "Torso", "Left Arm", "Right Leg" } do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
				local grime = part:FindFirstChild("Grime" .. face.Name) :: Texture?
				if grime == nil then
					local fresh = Instance.new("Texture")
					fresh.Name = "Grime" .. face.Name
					fresh.Face = face
					fresh.StudsPerTileU, fresh.StudsPerTileV = 2.4 * u, 2.4 * u
					fresh.Parent = part
					grime = fresh
				end
				local g = grime :: Texture
				g.Texture = "rbxassetid://" .. string.format("%d", tex)
				g.Transparency = 0.35 + (id % 4) * 0.1
				g.OffsetStudsU, g.OffsetStudsV = rng:NextNumber(0, 2), rng:NextNumber(0, 2)
			end
		end
	end
	for _, w in ZombieLookConfig.wounds(id, gear) do
		if w == "maw" then
			quiet(
				gearPart(
					model,
					head,
					Vector3.new(0.56, 0.36, 0.06) * u,
					h * CFrame.new(0, -0.26 * u, -0.59 * u),
					Color3.fromRGB(30, 2, 2)
				)
			)
			for i = -1.5, 1.5 do
				for _, row in { 1, -1 } do
					local tooth = gearPart(
						model,
						head,
						Vector3.new(0.09, rng:NextNumber(0.08, 0.15), 0.05) * u,
						h
							* CFrame.new(i * 0.13 * u, (-0.26 + row * 0.12) * u, -0.63 * u)
							* CFrame.Angles(0, 0, rng:NextNumber(-0.25, 0.25)),
						TOOTH
					)
					quiet(tooth)
				end
			end
		elseif w == "ribs" and ribsMesh then
			quiet(
				gearPart(
					model,
					torso,
					Vector3.new(1.35, 1.4, 0.06) * u,
					t * CFrame.new(0, 0.15 * u, -torso.Size.Z / 2 - 0.01 * u),
					MEAT
				)
			)
			local ribs = (ribsMesh :: MeshPart):Clone()
			ribs.Size = Vector3.new(1.3, 0.75, 1.35) * u
			ribs.CFrame = t
				* CFrame.new(0, 0.15 * u, -torso.Size.Z / 2 - 0.1 * u)
				* CFrame.Angles(0, 0, math.rad(90))
				* CFrame.Angles(math.rad(90), 0, 0)
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = torso, ribs
			weld.Parent = ribs
			ribs.Parent = model
			quiet(ribs)
		elseif w == "deadeye" then
			local side = if id % 2 == 0 then 1 else -1
			quiet(
				gearPart(
					model,
					head,
					Vector3.new(0.3, 0.3, 0.12) * u,
					h * CFrame.new(side * 0.22 * u, 0.12 * u, -0.6 * u),
					Color3.fromRGB(20, 0, 0),
					Enum.PartType.Ball
				)
			)
			quiet(
				gearPart(
					model,
					head,
					Vector3.new(0.12, 0.42, 0.04) * u,
					h * CFrame.new(side * 0.24 * u, -0.16 * u, -0.6 * u),
					MEAT
				)
			)
		elseif w == "bone" then
			local arm = model:FindFirstChild(if id % 2 == 0 then "Left Arm" else "Right Arm")
			if arm and arm:IsA("BasePart") then
				local c = arm.CFrame
				quiet(
					gearPart(
						model,
						arm,
						Vector3.new(arm.Size.X + 0.06 * u, 0.5 * u, arm.Size.Z + 0.06 * u),
						c * CFrame.new(0, -0.1 * u, 0),
						MEAT
					)
				)
				for _, x in { -0.16, 0.16 } do
					quiet(
						gearPart(
							model,
							arm,
							Vector3.new(0.9, 0.16, 0.16) * u,
							c * CFrame.new(x * u, -0.25 * u, -arm.Size.Z / 2 - 0.06 * u) * UPRIGHT,
							BONE,
							Enum.PartType.Cylinder
						)
					)
				end
			end
		elseif w == "gash" then
			for i = -1, 1 do
				quiet(
					gearPart(
						model,
						torso,
						Vector3.new(0.1, rng:NextNumber(0.9, 1.4), 0.04) * u,
						t
							* CFrame.new(i * 0.32 * u, 0.1 * u, -torso.Size.Z / 2 - 0.02 * u)
							* CFrame.Angles(0, 0, math.rad(24)),
						MEAT
					)
				)
			end
		elseif w == "spike" then
			local rod = gearPart(
				model,
				torso,
				Vector3.new(3, 0.14, 0.14) * u,
				t
					* CFrame.new(rng:NextNumber(-0.5, 0.5) * u, 0.3 * u, 0)
					* CFrame.Angles(0, math.rad(90 + rng:NextNumber(-25, 25)), math.rad(rng:NextNumber(-25, 25))),
				Color3.fromRGB(92, 60, 44),
				Enum.PartType.Cylinder
			)
			quiet(rod)
			rod.Material = Enum.Material.CorrodedMetal
		end
	end
end

local function applyLook(model: Model, id: number)
	for _, d in model:GetChildren() do
		if d.Name == GEAR_NAME then
			d:Destroy()
		end
	end
	local look = ZombieLookConfig.pick(id)
	model:SetAttribute("Look", look.outfit)
	local skin, shirt, pants = rgb(look.skin), rgb(look.shirt), rgb(look.pants)
	local colors: { [string]: Color3 } = {
		Head = skin,
		Torso = shirt,
		["Left Arm"] = if look.sleeves then shirt else skin,
		["Right Arm"] = if look.sleeves then shirt else skin,
		["Left Leg"] = pants,
		["Right Leg"] = pants,
	}
	for name, color in colors do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part.Color = color
		end
	end
	local head = model:FindFirstChild("Head")
	local torso = model:FindFirstChild("Torso")
	if head == nil or torso == nil or not head:IsA("BasePart") or not torso:IsA("BasePart") then
		return
	end
	local u = torso.Size.X / 2 -- 1 stud at scale 1
	local gc = rgb(look.gearColor)
	local h = head.CFrame
	local t = torso.CFrame
	for _, g in look.gear do
		if g == "hardhat" or g == "helmet" then
			local brim = if g == "hardhat" then 1.55 else 1.3
			gearPart(
				model,
				head,
				Vector3.new(0.1 * u, brim * u, brim * u),
				h * CFrame.new(0, 0.5 * u, 0) * UPRIGHT,
				gc,
				Enum.PartType.Cylinder
			)
			gearPart(
				model,
				head,
				Vector3.new(0.5 * u, 1.2 * u, 1.2 * u),
				h * CFrame.new(0, 0.72 * u, 0) * UPRIGHT,
				gc,
				Enum.PartType.Cylinder
			)
		elseif g == "cap" then
			gearPart(
				model,
				head,
				Vector3.new(0.4 * u, 1.18 * u, 1.18 * u),
				h * CFrame.new(0, 0.62 * u, 0) * UPRIGHT,
				gc,
				Enum.PartType.Cylinder
			)
			gearPart(model, head, Vector3.new(0.9 * u, 0.08 * u, 0.55 * u), h * CFrame.new(0, 0.48 * u, -0.75 * u), gc)
		elseif g == "hood" then
			gearPart(model, head, Vector3.new(1.45 * u, 1.45 * u, 1.3 * u), h * CFrame.new(0, 0.12 * u, 0.22 * u), gc)
			gearPart(
				model,
				head,
				Vector3.new(0.5 * u, 0.5 * u, 0.5 * u),
				h * CFrame.new(0, 0.75 * u, 0.55 * u) * CFrame.Angles(math.rad(45), 0, 0),
				gc
			)
		elseif g == "gasmask" then
			gearPart(model, head, Vector3.new(0.85 * u, 0.5 * u, 0.3 * u), h * CFrame.new(0, -0.18 * u, -0.55 * u), gc)
			gearPart(
				model,
				head,
				Vector3.new(0.3 * u, 0.36 * u, 0.36 * u),
				h * CFrame.new(0, -0.24 * u, -0.78 * u) * CFrame.Angles(0, math.rad(90), 0),
				gc,
				Enum.PartType.Cylinder
			)
		elseif g == "bandage" then
			gearPart(
				model,
				head,
				Vector3.new(1.24 * u, 0.2 * u, 1.24 * u),
				h * CFrame.new(0, 0.36 * u, 0) * CFrame.Angles(0, 0, math.rad(8)),
				gc
			)
		elseif g == "vest" then
			local vc = rgb(ZombieLookConfig.GEAR_COLORS.vest[1])
			local col = if look.outfit == "soldier" then Color3.fromRGB(56, 60, 42) else vc
			gearPart(
				model,
				torso,
				Vector3.new(torso.Size.X + 0.1 * u, torso.Size.Y * 0.62, torso.Size.Z + 0.14 * u),
				t * CFrame.new(0, 0.12 * u, 0),
				col
			)
		elseif g == "coat" then
			gearPart(
				model,
				torso,
				Vector3.new(torso.Size.X + 0.12 * u, 0.95 * u, torso.Size.Z + 0.12 * u),
				t * CFrame.new(0, -torso.Size.Y / 2 - 0.42 * u, 0.04 * u),
				gc
			)
		end
	end
	applyWounds(model, head, torso, u, id, look.gear)
end

local function dressFace(model: Model)
	for _, d in model:GetChildren() do
		if d:IsA("BodyColors") or d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") then
			d:Destroy() -- part colours are set per spawn by applyLook
		end
	end
	local head = model:FindFirstChild("Head")
	if head == nil or not head:IsA("BasePart") then
		return
	end
	for _, d in head:GetChildren() do
		if d:IsA("Decal") then
			d:Destroy()
		end
	end
	for _, side in { -1, 1 } do
		local eye = Instance.new("Part")
		eye.Name = "ZombieEye"
		eye.Size = Vector3.new(0.22, 0.12, 0.05)
		eye.Material = Enum.Material.Neon
		eye.Color = EYE_COLOR
		eye.CanCollide = false
		eye.CanTouch = false
		eye.CanQuery = false
		eye.Massless = true
		eye.CastShadow = false
		eye.CFrame = head.CFrame
			* CFrame.new(side * 0.22, 0.12, -head.Size.Z / 2 - 0.01)
			* CFrame.Angles(0, 0, math.rad(side * -12))
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = head
		weld.Part1 = eye
		weld.Parent = eye
		eye.Parent = model
	end
end

-- Builds the zombie template. Primary: Players:CreateHumanoidModelFromDescriptionAsync (the non-Async form is
-- deprecated, see benchmarks/npc NpcFactory notes); fallback: in-code R6. Yields.
local function buildTemplate(): (Model, string)
	local description = buildDescription()
	local ok, result = pcall(function(): Model
		return Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R6)
	end)
	description:Destroy()
	local model: Model
	local source: string
	if ok and result then
		model, source = result :: Model, "description"
	else
		warn("[NPCService] CreateHumanoidModelFromDescriptionAsync failed, using in-code R6 rig: " .. tostring(result))
		model, source = buildManualR6(), "manual"
	end

	-- Strip every script (e.g. a default Animate script): zombies run no per-model code.
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or root == nil or not root:IsA("BasePart") then
		error("[NPCService] zombie template has no Humanoid or HumanoidRootPart")
	end
	model.PrimaryPart = root
	model.Name = "Zombie"
	-- Invisible-zombie fix: with StreamingEnabled a zombie must never arrive on a client part by part (or not at all).
	-- Persistent = always replicated whole to every client ([ROBLOX] Model.ModelStreamingMode). At most ZOMBIE_AI_LIMIT.
	pcall(function()
		model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
	humanoid.RigType = Enum.HumanoidRigType.R6
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.NameDisplayDistance = 0
	if humanoid:FindFirstChildOfClass("Animator") == nil then
		Instance.new("Animator").Parent = humanoid
	end
	dressFace(model)
	addHitboxes(model)
	-- Run item 2: bigger zombies. ScaleTo scales parts, joints, meshes and the hitboxes together ([ROBLOX] Model:ScaleTo).
	if ZombieBodyConfig.SCALE ~= 1 then
		local scaled, scaleErr = pcall(function()
			model:ScaleTo(ZombieBodyConfig.SCALE)
		end)
		if not scaled then
			warn("[NPCService] zombie ScaleTo failed, using scale 1: " .. tostring(scaleErr))
		end
	end
	return model, source
end

-- Height of the root centre above the model's lowest point.
local function measureRootHeight(model: Model, root: BasePart): number
	local cf, size = model:GetBoundingBox()
	return root.Position.Y - (cf.Position.Y - size.Y / 2)
end

-- Per-instance Humanoid settings that are not cloneable properties (state enable flags).
local function configureHumanoid(humanoid: Humanoid)
	for _, state in DISABLED_STATES do
		humanoid:SetStateEnabled(state, false)
	end
end

-- Animation ---------------------------------------------------------------------------------------------------

local function stopAnimations(entry: PooledModel)
	entry.animating = false
	entry.locomotion = nil
	if entry.tracks then
		for _, track in entry.tracks do
			track:Stop(0)
		end
	end
end

local function setLocomotion(entry: PooledModel, speed: number)
	local tracks = entry.tracks
	if tracks == nil or not entry.animating then
		return
	end
	local runFrom = (Config.ZOMBIE_WALK_SPEED + Config.ZOMBIE_RUN_SPEED) / 2
	local state = Presentation.locomotionState(speed, IDLE_BELOW_SPEED, runFrom)
	local rate = Presentation.playbackSpeed(
		entry.humanoid.WalkSpeed,
		Config.ZOMBIE_ANIM_REFERENCE_SPEED,
		Config.ZOMBIE_ANIM_SPEED_MIN,
		Config.ZOMBIE_ANIM_SPEED_MAX
	)
	if state ~= entry.locomotion then
		local old = if entry.locomotion then tracks[entry.locomotion] else nil
		if old then
			old:Stop(ANIM_FADE)
		end
		entry.locomotion = state
		tracks[state]:Play(ANIM_FADE)
	end
	if state ~= "idle" then
		tracks[state]:AdjustSpeed(rate)
	end
end

-- Loads the animation tracks once per pooled model (needs the model inside the DataModel). Does not yield.
local function ensureAnimations(entry: PooledModel)
	if entry.tracks ~= nil then
		return
	end
	local animator = entry.humanoid:FindFirstChildOfClass("Animator")
	if animator == nil then
		local created = Instance.new("Animator")
		created.Parent = entry.humanoid
		animator = created
	end
	local tracks: { [string]: AnimationTrack } = {}
	for name, id in Presentation.ANIMATION_IDS do
		local animation = Instance.new("Animation")
		animation.Name = name
		animation.AnimationId = id
		local track = (animator :: Animator):LoadAnimation(animation)
		if name == "attack" then
			track.Priority = Enum.AnimationPriority.Action
			track.Looped = false
		elseif name == "idle" then
			track.Priority = Enum.AnimationPriority.Idle
			track.Looped = true
		else
			track.Priority = Enum.AnimationPriority.Movement
			track.Looped = true
		end
		tracks[name] = track
	end
	entry.tracks = tracks
	entry.runningConn = entry.humanoid.Running:Connect(function(speed: number)
		setLocomotion(entry, speed)
	end)
end

local function startAnimations(entry: PooledModel)
	ensureAnimations(entry)
	stopAnimations(entry)
	entry.animating = true
	setLocomotion(entry, 0)
end

-- Pool --------------------------------------------------------------------------------------------------------

local despawnInternal: (id: number) -> boolean

local function createPooledModel(): PooledModel
	local model = (template :: Model):Clone()
	local root = model.PrimaryPart :: BasePart
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local parts: { BasePart } = {}
	local look: { [BasePart]: number } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
			look[d] = d.Transparency
		end
	end
	local entry: PooledModel
	entry = {
		model = model,
		root = root,
		humanoid = humanoid,
		parts = parts,
		broken = false,
		tracks = nil,
		runningConn = nil,
		locomotion = nil,
		animating = false,
		ragdolled = false,
		frozen = false,
		groups = {},
		look = look,
		destroyingConn = root.Destroying:Connect(function()
			entry.broken = true
			local id = idByModel[model]
			if id ~= nil then
				-- deferred: we are inside the engine's destroy of the root part
				task.defer(despawnInternal, id)
			end
		end),
	}
	return entry
end

local function isIntact(entry: PooledModel): boolean
	return not entry.broken
		and entry.root.Parent == entry.model
		and entry.humanoid.Parent == entry.model
		and entry.model.PrimaryPart == entry.root
end

local function destroyPooledModel(entry: PooledModel)
	entry.destroyingConn:Disconnect()
	if entry.runningConn then
		entry.runningConn:Disconnect()
		entry.runningConn = nil
	end
	entry.model:Destroy()
end

local function takeModel(): PooledModel
	while #pool > 0 do
		local entry = table.remove(pool) :: PooledModel
		if isIntact(entry) then
			return entry
		end
		destroyPooledModel(entry)
	end
	return createPooledModel()
end

local function releaseModel(entry: PooledModel)
	idByModel[entry.model] = nil
	stopAnimations(entry)
	if
		entry.ragdolled
		or not isIntact(entry)
		or #pool >= Config.ZOMBIE_POOL_SIZE
		or entry.model:GetAttribute("Boss")
		or entry.model:GetAttribute("Variant") -- D-044: scaled / tinted special zombies are not reused
		or entry.model:GetAttribute("Crawler") -- gap step 22: legless bodies are not reused
	then
		destroyPooledModel(entry)
		return
	end
	entry.model.Parent = nil
	for _, name in
		{
			"ZombieId",
			"Health",
			"MaxHealth",
			"Dead",
			"HitDir",
			"HitHead",
			"HitDist",
			"HitCount",
			"HitLoc",
			"HitClass",
			"HitPos",
			"HitPart",
			"HitCamo",
			"SoulAura", -- D-114
		}
	do
		entry.model:SetAttribute(name, nil)
	end
	entry.model.Name = "Zombie"
	table.insert(pool, entry)
end

-- Helpers -----------------------------------------------------------------------------------------------------

local function healthForRound(round: number): number
	local cached = healthByRound[round]
	if cached == nil then
		cached = (formulas :: RoundFormulas.Formulas).zombieHealth(round) -- errors on an invalid round
		healthByRound[round] = cached
	end
	return cached
end

local function isFiniteVector(v: Vector3): boolean
	for _, c in { v.X, v.Y, v.Z } do
		if c ~= c or c == math.huge or c == -math.huge then
			return false
		end
	end
	return true
end

local function placementFor(cframe: CFrame): CFrame
	local feet = cframe.Position
	local look = cframe.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.05 then
		flat = -Vector3.zAxis
	end
	local rootPos = feet + Vector3.new(0, rootHeight + SPAWN_LIFT, 0)
	return CFrame.lookAt(rootPos, rootPos + flat.Unit)
end

local function setServerOwnership(entry: PooledModel)
	for _, part in entry.parts do
		if part:IsDescendantOf(Workspace) and not part.Anchored then
			local canSet = part:CanSetNetworkOwnership()
			if canSet then
				part:SetNetworkOwner(nil)
			end
		end
	end
end

-- Ragdoll -----------------------------------------------------------------------------------------------------

local function registerGroup(name: string)
	if not PhysicsService:IsCollisionGroupRegistered(name) then
		PhysicsService:RegisterCollisionGroup(name)
	end
end

local function setupCorpseGroup()
	registerGroup(CORPSE_GROUP)
	registerGroup("Players")
	registerGroup("Zombies")
	PhysicsService:CollisionGroupSetCollidable(CORPSE_GROUP, CORPSE_GROUP, false)
	local collides = Config.ZOMBIE_CORPSE_COLLIDES_WITH_PLAYERS
	PhysicsService:CollisionGroupSetCollidable(CORPSE_GROUP, "Players", collides)
	PhysicsService:CollisionGroupSetCollidable(CORPSE_GROUP, "Zombies", collides)
end

-- Where the damage came from, when the opaque source says so: a Player (their root part), a BasePart or a Vector3.
local function sourcePosition(source: DamageSource?): Vector3?
	if typeof(source) == "Vector3" then
		return source
	elseif typeof(source) == "Instance" then
		local inst = source :: Instance
		if inst:IsA("BasePart") then
			return inst.Position
		elseif inst:IsA("Player") then
			local character = inst.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				return root.Position
			end
		end
	end
	return nil
end

-- Replaces the Motor6Ds with BallSocketConstraints so the body collapses under physics, then pushes it.
local function ragdollBody(entry: PooledModel, from: Vector3?)
	entry.ragdolled = true
	stopAnimations(entry)
	local humanoid = entry.humanoid
	humanoid.PlatformStand = true
	humanoid.WalkSpeed = 0
	humanoid.AutoRotate = false

	for _, d in entry.model:GetDescendants() do
		if d:IsA("Motor6D") and d.Name ~= ROOT_JOINT and d.Part0 and d.Part1 then
			local part0, part1 = d.Part0, d.Part1
			local a0 = Instance.new("Attachment")
			a0.Name = "RagdollAttachment0"
			a0.CFrame = d.C0
			a0.Parent = part0
			local a1 = Instance.new("Attachment")
			a1.Name = "RagdollAttachment1"
			a1.CFrame = d.C1
			a1.Parent = part1
			local limit = RAGDOLL_LIMITS[d.Name] or RAGDOLL_DEFAULT_LIMIT
			local socket = Instance.new("BallSocketConstraint")
			socket.Attachment0 = a0
			socket.Attachment1 = a1
			socket.LimitsEnabled = true
			socket.UpperAngle = limit[1]
			socket.TwistLimitsEnabled = true
			socket.TwistLowerAngle = -limit[2]
			socket.TwistUpperAngle = limit[2]
			socket.Parent = part0
			local noCollide = Instance.new("NoCollisionConstraint")
			noCollide.Part0 = part0
			noCollide.Part1 = part1
			noCollide.Parent = part0
			d.Enabled = false
		end
	end

	for _, part in entry.parts do
		part.CollisionGroup = CORPSE_GROUP
		part.CanCollide = part ~= entry.root
	end

	local pos = entry.root.Position
	local dx, dy, dz = 0, 1, 0
	if from then
		dx, dy, dz = Presentation.impulseDirection(from.X, from.Z, pos.X, pos.Z, Config.ZOMBIE_RAGDOLL_UPWARD)
	end
	local push = Vector3.new(dx, dy, dz) * Config.ZOMBIE_RAGDOLL_IMPULSE
	for _, part in entry.parts do
		part.AssemblyLinearVelocity += push
	end
	setServerOwnership(entry)
end

-- D-020: freeze the body where it died so every client can copy its pose into a local ragdoll. Shots and players pass
-- through it (corpse group). Undone by unfreezeBody when the pooled model is reused.
local function freezeBody(entry: PooledModel)
	entry.frozen = true
	stopAnimations(entry)
	entry.animating = false
	local humanoid = entry.humanoid
	humanoid.WalkSpeed = 0
	humanoid.AutoRotate = false
	humanoid:Move(Vector3.zero)
	table.clear(entry.groups)
	for _, part in entry.parts do
		entry.groups[part] = part.CollisionGroup
		part.CollisionGroup = CORPSE_GROUP
		part.AssemblyLinearVelocity = Vector3.zero
	end
	entry.root.Anchored = true
end

local function unfreezeBody(entry: PooledModel)
	if not entry.frozen then
		return
	end
	entry.frozen = false
	entry.root.Anchored = false
	for part, group in entry.groups do
		part.CollisionGroup = group
	end
	table.clear(entry.groups)
	entry.humanoid.AutoRotate = true
end

-- Lifecycle ---------------------------------------------------------------------------------------------------

-- Sets up state. Does not yield.
function NPCService.init()
	if initialised then
		return
	end
	initialised = true
	setupCorpseGroup()
	formulas = RoundFormulas.new(Config)
	local existing = Workspace:FindFirstChild("Zombies")
	if existing and existing:IsA("Folder") then
		folder = existing
	else
		local f = Instance.new("Folder")
		f.Name = "Zombies"
		f.Parent = Workspace
		folder = f
	end
end

-- Builds the zombie template. May yield (character API).
function NPCService.start()
	assert(initialised, "[NPCService] start() called before init()")
	if started then
		return
	end
	NPCService.prepareTemplate()
	started = true
end

-- Builds the zombie template once (yields). Main calls it early (in parallel with the map pick, D-065) so the slow
-- character API work is done before the game starts; start() then finds it ready.
local preparing = false
function NPCService.prepareTemplate()
	while preparing do
		task.wait(0.05)
	end
	if template ~= nil then
		return
	end
	preparing = true
	local ok, err = pcall(function()
		task.spawn(loadRibs)
		local model, source = buildTemplate()
		template = model
		templateSource = source
		rootHeight = measureRootHeight(model, model.PrimaryPart :: BasePart)
	end)
	preparing = false
	if not ok then
		error(err)
	end
end

-- "description" (engine-built R6) or "manual" (in-code fallback); "none" before start().
function NPCService.getTemplateSource(): string
	return templateSource
end

-- Public API --------------------------------------------------------------------------------------------------

-- Spawns a zombie with the given round's health. Returns nil (no error) when the alive cap is reached.
-- Errors on programmer mistakes: not started, bad cframe, invalid round.
function NPCService.spawn(cframe: CFrame, round: number): ZombieHandle?
	assert(started, "[NPCService] spawn() called before start()")
	if typeof(cframe) ~= "CFrame" or not isFiniteVector(cframe.Position) then
		error("[NPCService] spawn: cframe must be a finite CFrame", 2)
	end
	if alive >= Config.ZOMBIE_AI_LIMIT then
		return nil
	end
	local maxHealth = DifficultyConfig.logic.health(healthForRound(round), difficulty()) -- D-094

	local entry = takeModel()
	nextId += 1
	local id = nextId
	local model = entry.model

	model.Name = "Zombie_" .. tostring(id)
	model:SetAttribute("ZombieId", id)
	model:SetAttribute("MaxHealth", maxHealth)
	model:SetAttribute("Health", maxHealth)
	model:SetAttribute("Dead", false)
	unfreezeBody(entry)
	model:PivotTo(placementFor(cframe))
	applyLook(model, id) -- 2026-12-04: per-spawn skin, clothes and gear
	for _, part in entry.parts do
		-- Invisible-zombie fix: every reuse restores the template look and physics flags, whatever touched the part.
		part.Transparency = entry.look[part] or 0
		if part ~= entry.root then
			part.Anchored = false
		end
		part.AssemblyLinearVelocity = Vector3.zero
		part.AssemblyAngularVelocity = Vector3.zero
	end
	model.Parent = folder
	configureHumanoid(entry.humanoid)
	setServerOwnership(entry)
	startAnimations(entry)

	local handle: ZombieHandle = table.freeze({
		id = id,
		model = model,
		root = entry.root,
		humanoid = entry.humanoid,
		round = round,
		maxHealth = maxHealth,
	})
	records[id] = {
		handle = handle,
		pooled = entry,
		health = ZombieHealth.new(maxHealth),
		alive = true,
	}
	idByModel[model] = id
	alive += 1
	spawnedTotal += 1
	publishCounts()
	return handle
end

-- Applies damage to a live zombie. Invalid amounts (NaN, inf, negative, non-number), unknown ids and dead zombies
-- are ignored. Returns true only on the killing hit. On death: fires Died(id, source, position) and despawns the
-- model after ZombieFxConfig.DEATH_HANDOFF_TIME (client ragdolls, D-020) or Config.ZOMBIE_CORPSE_DESPAWN_DELAY (server
-- ragdoll fallback).
function NPCService.damage(id: number, amount: number, source: DamageSource?): boolean
	local record = records[id]
	if record == nil or not record.alive then
		return false
	end
	local before = record.health.getHealth()
	local health, died = record.health.applyDamage(amount)
	if health ~= before then
		record.handle.model:SetAttribute("Health", health)
	end
	if not died then
		return false
	end

	record.alive = false
	alive -= 1
	publishCounts()
	record.handle.model:SetAttribute("Dead", true)
	local position = record.handle.root.Position
	local delay = Config.ZOMBIE_CORPSE_DESPAWN_DELAY
	if ZombieFxConfig.CLIENT_RAGDOLL then
		delay = ZombieFxConfig.DEATH_HANDOFF_TIME
		local ok, err = pcall(freezeBody, record.pooled)
		if not ok then
			warn("[NPCService] freeze failed: " .. tostring(err))
		end
	else
		local ragdolled, ragdollErr = pcall(ragdollBody, record.pooled, sourcePosition(source))
		if not ragdolled then
			warn("[NPCService] ragdoll failed: " .. tostring(ragdollErr))
		end
	end
	task.delay(delay, function()
		if records[id] == record then
			despawnInternal(id)
		end
	end)
	NPCService.Died.fire(id, source, position)
	return true
end

despawnInternal = function(id: number): boolean
	local record = records[id]
	if record == nil then
		return false
	end
	records[id] = nil
	if record.alive then
		record.alive = false
		alive -= 1
	end
	releaseModel(record.pooled)
	publishCounts()
	NPCService.Despawned.fire(id)
	return true
end

-- D-040: turns a live zombie into the boss: new max health, bigger body (feet kept on the floor), a dark aura and the
-- attributes the AI reads (SpeedMult, DamageMult, ReachBonus). The model is destroyed instead of pooled on release.
function NPCService.makeBoss(id: number, maxHealth: number, scale: number, attrs: { [string]: any }): boolean
	local record = records[id]
	if record == nil or not record.alive or maxHealth ~= maxHealth or maxHealth <= 0 then
		return false
	end
	local model = record.handle.model
	record.health = ZombieHealth.new(maxHealth)
	model:SetAttribute("MaxHealth", maxHealth)
	model:SetAttribute("Health", maxHealth)
	model:SetAttribute("Boss", true)
	for k, v in attrs do
		model:SetAttribute(k, v)
	end
	local _, sizeBefore = model:GetBoundingBox()
	local bottomBefore = model:GetBoundingBox().Position.Y - sizeBefore.Y / 2
	local ok, err = pcall(function()
		model:ScaleTo(model:GetScale() * scale)
	end)
	if not ok then
		warn("[NPCService] boss scale failed: " .. tostring(err))
	end
	local cf, sizeAfter = model:GetBoundingBox()
	local bottomAfter = cf.Position.Y - sizeAfter.Y / 2
	model:PivotTo(model:GetPivot() + Vector3.new(0, bottomBefore - bottomAfter, 0))
	local aura = Instance.new("Highlight")
	aura.Name = "BossAura"
	aura.FillColor = Color3.fromRGB(70, 8, 8)
	aura.FillTransparency = 0.55
	aura.OutlineColor = Color3.fromRGB(255, 70, 30)
	aura.OutlineTransparency = 0.2
	aura.DepthMode = Enum.HighlightDepthMode.Occluded
	aura.Parent = model
	return true
end

-- D-044: turns a freshly spawned zombie into a special type: health x healthMult, body scale (feet kept on the floor),
-- a coloured Highlight and the attributes the AI reads (SpeedMult, DamageMult) plus Variant = id. Not pooled afterwards.
function NPCService.applyVariant(
	id: number,
	variantId: string,
	healthMult: number,
	scale: number,
	color: Color3,
	attrs: { [string]: any }
): boolean
	local record = records[id]
	if record == nil or not record.alive or healthMult ~= healthMult or healthMult <= 0 then
		return false
	end
	local model = record.handle.model
	local maxHealth = math.max(1, math.floor(record.handle.maxHealth * healthMult + 0.5))
	record.health = ZombieHealth.new(maxHealth)
	model:SetAttribute("MaxHealth", maxHealth)
	model:SetAttribute("Health", maxHealth)
	model:SetAttribute("Variant", variantId)
	for k, v in attrs do
		model:SetAttribute(k, v)
	end
	if scale ~= 1 and scale == scale and scale > 0 then
		local _, sizeBefore = model:GetBoundingBox()
		local bottomBefore = model:GetBoundingBox().Position.Y - sizeBefore.Y / 2
		local ok, err = pcall(function()
			model:ScaleTo(model:GetScale() * scale)
		end)
		if not ok then
			warn("[NPCService] variant scale failed: " .. tostring(err))
		end
		local cf, sizeAfter = model:GetBoundingBox()
		model:PivotTo(model:GetPivot() + Vector3.new(0, bottomBefore - (cf.Position.Y - sizeAfter.Y / 2), 0))
	end
	local glow = Instance.new("Highlight")
	glow.Name = "VariantGlow"
	glow.FillColor = color
	glow.FillTransparency = 0.7
	glow.OutlineColor = color
	glow.OutlineTransparency = 0.35
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Parent = model
	return true
end

-- Gap step 22 (2026-12-05): a blast took this zombie's legs. The legs become small hidden stumps (an R6 body stands on
-- its legs, so it sinks to the floor), their hitboxes stop answering shots, attribute Crawler = true and SpeedMult is
-- multiplied by `speedMult` (ZombieAIService.refreshSpeed applies it). Not pooled afterwards. False for unknown /
-- dead ids, bosses, special types and zombies that already crawl.
function NPCService.makeCrawler(id: number, speedMult: number, legHeight: number): boolean
	local record = records[id]
	if record == nil or not record.alive then
		return false
	end
	local model = record.handle.model
	if model:GetAttribute("Boss") or model:GetAttribute("Variant") or model:GetAttribute("Crawler") then
		return false
	end
	model:SetAttribute("Crawler", true)
	local mult = model:GetAttribute("SpeedMult")
	model:SetAttribute("SpeedMult", (if type(mult) == "number" then mult else 1) * speedMult)
	local torso = model:FindFirstChild("Torso")
	for _, side in { "Left", "Right" } do
		local leg = model:FindFirstChild(side .. " Leg")
		if leg and leg:IsA("BasePart") then
			leg.Transparency = 1
			leg.Size = Vector3.new(leg.Size.X, legHeight, leg.Size.Z)
			local hip = torso and torso:FindFirstChild(side .. " Hip")
			if hip and hip:IsA("Motor6D") then
				hip.C1 = CFrame.new(hip.C1.Position.X, legHeight / 2, hip.C1.Position.Z)
			end
		end
	end
	-- crawl pose (2026-12-05, no animation asset): the torso tips forward and drops near the floor, the arms reach
	-- ahead; the walk animation's arm swing then reads as clawing along. Hitboxes are welded to the torso and follow.
	local root = record.handle.root
	local rootJoint = root:FindFirstChild("RootJoint")
	if rootJoint and rootJoint:IsA("Motor6D") then
		-- D-138: x C1 (the R6 joint frame is turned); without it the chest faced backwards
		rootJoint.C0 = CFrame.new(0, -0.95, -0.5) * CFrame.Angles(math.rad(-72), 0, 0) * rootJoint.C1.Rotation
	end
	if torso then
		for _, side in { "Left", "Right" } do
			local shoulder = torso:FindFirstChild(side .. " Shoulder")
			if shoulder and shoulder:IsA("Motor6D") then
				shoulder.C0 = CFrame.new(shoulder.C0.Position)
					* CFrame.Angles(math.rad(160), 0, 0)
					* CFrame.Angles(0, math.rad(if side == "Right" then 90 else -90), 0)
			end
		end
	end
	for _, spec in ZombieBodyConfig.HITBOXES do
		if string.find(spec.attach, "Leg", 1, true) then
			local box = model:FindFirstChild(spec.name)
			if box and box:IsA("BasePart") then
				box.CanQuery = false
			end
		end
	end
	return true
end

-- Removes a zombie (alive or dead) immediately without a Died event. Returns false for unknown ids.
function NPCService.despawn(id: number): boolean
	return despawnInternal(id)
end

-- Plays the attack swing on a living zombie (no-op for unknown/dead ids). Called by ZombieAIService on the melee windup.
function NPCService.playAttack(id: number)
	local record = records[id]
	if record == nil or not record.alive or record.handle.model:GetAttribute("Human") then -- D-139 people do not snarl
		return
	end
	local tracks = record.pooled.tracks
	if tracks and record.pooled.animating then
		tracks.attack:Play(ANIM_FADE)
	end
	-- 2026-12-06 sound: a snarl with the swing (one Sound per pooled body, made on first use)
	local snarl = SoundConfig.MISC.ZOMBIE_ATTACK
	local root = record.handle.root
	if snarl ~= "" and root then
		local snd = root:FindFirstChild("AttackSound") :: Sound?
		if snd == nil then
			local made = Instance.new("Sound")
			made.Name = "AttackSound"
			made.SoundId = snarl
			made.Volume = 0.6
			made.RollOffMaxDistance = 80
			made.Parent = root
			snd = made
		end
		local sound = snd :: Sound
		sound.PlaybackSpeed = 0.75 + math.random() * 0.2 -- lower and different each time
		sound:Play()
	end
end

-- Handles of all living zombies (a new array each call; order unspecified).
function NPCService.getAlive(): { ZombieHandle }
	local list = {}
	for _, record in records do
		if record.alive then
			table.insert(list, record.handle)
		end
	end
	return list
end

function NPCService.aliveCount(): number
	return alive
end

function NPCService.isAlive(id: number): boolean
	local record = records[id]
	return record ~= nil and record.alive
end

-- Handle for a zombie that is still in play (alive or corpse), else nil.
function NPCService.getHandle(id: number): ZombieHandle?
	local record = records[id]
	return if record then record.handle else nil
end

-- (health, maxHealth) for a zombie in play, else nil.
function NPCService.getHealth(id: number): (number?, number?)
	local record = records[id]
	if record == nil then
		return nil, nil
	end
	return record.health.getHealth(), record.health.getMaxHealth()
end

-- Number of idle models waiting in the pool (diagnostics).
function NPCService.poolCount(): number
	return #pool
end

return NPCService
