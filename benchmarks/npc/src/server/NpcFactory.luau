--!strict
-- NpcFactory: builds benchmark NPCs for rigs H6, L, H15 (optional) and A (optional)
-- (architecture/npc-benchmark.md §1, D-009).
--
-- Humanoid rigs: one template is built once in `prepare()` (yields) and cloned per spawn.
--   Primary route: Players:CreateHumanoidModelFromDescriptionAsync(HumanoidDescription.new(), rigType).
--   The spec names Players:CreateHumanoidModelFromDescription; the engine API reference (Roblox/creator-docs
--   YAML, read 2026-12-01) marks that method Deprecated and superseded by ...Async with the same
--   (description, rigType) parameters, so the Async form is used here.
--   Fallback (R6 only): 6 parts + Motor6Ds + Humanoid built in code.
--   Scripts inside the template (e.g. a default Animate script, if any) are removed: animations are a
--   non-goal of the mandatory runs (spec "Risks / limitations").
-- Rig L: one unanchored collision root (no Humanoid) + massless, non-colliding R6-like cosmetic parts.
--   Root footprint (owner ruling 2026-12-01 on QA-02, spec Rigs table): the horizontal footprint matches
--   what collides on the R6 Humanoid rig, so the rigs differ in cost, not in crowding. On R6 the colliding
--   parts are Torso (2 x 2 x 1) and Head (2 x 1 x 1), stacked; HumanoidRootPart is non-colliding (this
--   file sets that for the manual rig). Their union footprint is the Torso's: 2 wide (X) x 1 deep (Z).
--   UNCONFIRMED: that the engine-built R6 rig's arms and legs do not collide (Humanoid behaviour, not
--   checked in docs or Studio). If they do collide, the H6 footprint is 4 wide (arms) and this root must
--   be widened to match. First-run check in benchmarks/npc/README.md.
--   Height = AGENT_HEIGHT (5): the root spans feet to head top like the silhouette, so it rests on the
--   floor under gravity (Humanoids hover on HipHeight instead; the L rig has no such mechanism).
-- Rig A: same model with an anchored root, moved by AnchoredDriver.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BenchTunables = require(ReplicatedStorage.NpcBenchShared.BenchTunables)
local DriverTypes = require(script.Parent.drivers.DriverTypes)
local HumanoidDriver = require(script.Parent.drivers.HumanoidDriver)
local LiteDriver = require(script.Parent.drivers.LiteDriver)
local AnchoredDriver = require(script.Parent.drivers.AnchoredDriver)

type Driver = DriverTypes.Driver
type Rig = BenchTunables.Rig

export type Npc = {
	model: Model,
	root: BasePart,
	driver: Driver,
	unanchored: boolean,
}

export type Factory = {
	-- "description" | "manual" | "lite" | "anchored": how the rig was built (echoed in BENCH_RESULT)
	source: string,
	spawn: (floorPosition: Vector3, facing: Vector3) -> Npc,
}

-- Humanoid states disabled on every NPC (spec §1).
local DISABLED_STATES: { Enum.HumanoidStateType } = {
	Enum.HumanoidStateType.Climbing,
	Enum.HumanoidStateType.Swimming,
	Enum.HumanoidStateType.Seated,
	Enum.HumanoidStateType.Ragdoll,
	Enum.HumanoidStateType.FallingDown,
	Enum.HumanoidStateType.GettingUp,
	Enum.HumanoidStateType.Flying,
	Enum.HumanoidStateType.StrafingNoPhysics,
}

-- Classic R6 part sizes (studs), shared by the manual R6 fallback, the L/A silhouette and the L root footprint.
local R6_TORSO_SIZE = Vector3.new(2, 2, 1)
local R6_HEAD_SIZE = Vector3.new(2, 1, 1)

-- Rig L collision root: R6 colliding footprint (Torso X/Z, see header) x AGENT_HEIGHT — QA-02 owner ruling.
local LITE_ROOT_SIZE = Vector3.new(R6_TORSO_SIZE.X, BenchTunables.AGENT_HEIGHT, R6_TORSO_SIZE.Z)

-- R6-like silhouette, offsets relative to a root whose centre is 2.5 studs above the feet.
type PartSpec = { name: string, size: Vector3, offset: Vector3 }
local SILHOUETTE: { PartSpec } = {
	{ name = "Head", size = R6_HEAD_SIZE, offset = Vector3.new(0, 2, 0) },
	{ name = "Torso", size = R6_TORSO_SIZE, offset = Vector3.new(0, 0.5, 0) },
	{ name = "Left Arm", size = Vector3.new(1, 2, 1), offset = Vector3.new(-1.5, 0.5, 0) },
	{ name = "Right Arm", size = Vector3.new(1, 2, 1), offset = Vector3.new(1.5, 0.5, 0) },
	{ name = "Left Leg", size = Vector3.new(1, 2, 1), offset = Vector3.new(-0.5, -1.5, 0) },
	{ name = "Right Leg", size = Vector3.new(1, 2, 1), offset = Vector3.new(0.5, -1.5, 0) },
}
local LITE_ROOT_HALF_HEIGHT = LITE_ROOT_SIZE.Y / 2

local NPC_COLOR = Color3.fromRGB(110, 140, 90)

local function npcFolder(): Folder
	local existing = Workspace:FindFirstChild("BenchNpcs")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "BenchNpcs"
	folder.Parent = Workspace
	return folder
end

local function newPart(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = NPC_COLOR
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

-- Fallback R6 rig built in code. Joint C0/C1 values place limbs like the classic R6 layout;
-- no animation is played, so only the static pose matters.
-- UNCONFIRMED: that a hand-built rig behaves identically (cost-wise) to the engine-built R6 rig.
local function buildManualR6(): Model
	local model = Instance.new("Model")
	model.Name = "NpcTemplate"

	local root = newPart("HumanoidRootPart", Vector3.new(2, 2, 1))
	root.Transparency = 1
	root.CanCollide = false
	root.Parent = model

	local torso = newPart("Torso", R6_TORSO_SIZE)
	torso.Parent = model
	local head = newPart("Head", R6_HEAD_SIZE)
	head.Parent = model
	local limbs: { [string]: Part } = {}
	for _, name in { "Left Arm", "Right Arm", "Left Leg", "Right Leg" } do
		local limb = newPart(name, Vector3.new(1, 2, 1))
		limb.CanCollide = false
		limb.Parent = model
		limbs[name] = limb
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

	-- place parts at their joint-implied positions (root at origin + 3, feet at 0)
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
	model.PrimaryPart = root
	return model
end

local function buildHumanoidTemplate(rig: Rig): (Model, string)
	local rigType = if rig == "H15" then Enum.HumanoidRigType.R15 else Enum.HumanoidRigType.R6
	local ok, result = pcall(function(): Model
		return Players:CreateHumanoidModelFromDescriptionAsync(Instance.new("HumanoidDescription"), rigType)
	end)
	if ok and result then
		local model = result :: Model
		for _, d in model:GetDescendants() do
			if d:IsA("LuaSourceContainer") then
				d:Destroy()
			end
		end
		model.Name = "NpcTemplate"
		return model, "description"
	end
	warn("[NpcBench] CreateHumanoidModelFromDescriptionAsync failed: " .. tostring(result))
	if rig == "H15" then
		error("[NpcBench] rig H15 needs CreateHumanoidModelFromDescriptionAsync; no manual R15 fallback")
	end
	return buildManualR6(), "manual"
end

local function configureHumanoid(humanoid: Humanoid)
	for _, state in DISABLED_STATES do
		humanoid:SetStateEnabled(state, false)
	end
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.WalkSpeed = BenchTunables.BENCH_SPEED
end

-- Height of the root centre above the model's lowest point.
local function rootHeightAboveFeet(model: Model, root: BasePart): number
	local cf, size = model:GetBoundingBox()
	return root.Position.Y - (cf.Position.Y - size.Y / 2)
end

local function buildLiteModel(anchored: boolean): Model
	local model = Instance.new("Model")
	model.Name = "NpcTemplate"
	local root = newPart("Root", LITE_ROOT_SIZE)
	root.Transparency = 1
	root.Anchored = anchored
	root.CanCollide = not anchored -- rig A has no physics collision (spec: needs its own avoidance)
	-- low friction so the LinearVelocity is not fighting the floor — HYPOTHESIS values
	root.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 1)
	root.CFrame = CFrame.new(0, LITE_ROOT_HALF_HEIGHT, 0)
	root.Parent = model
	for _, spec in SILHOUETTE do
		local part = newPart(spec.name, spec.size)
		part.Massless = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CFrame = root.CFrame * CFrame.new(spec.offset)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = part
		weld.Parent = part
		part.Parent = model
	end
	model.PrimaryPart = root
	return model
end

local NpcFactory = {}

-- Builds the template for `rig` (may yield for Humanoid rigs) and returns a factory.
function NpcFactory.prepare(rig: Rig, tickDt: number): Factory
	local folder = npcFolder()
	local template: Model
	local source: string
	if rig == "H6" or rig == "H15" then
		template, source = buildHumanoidTemplate(rig)
	elseif rig == "L" then
		template, source = buildLiteModel(false), "lite"
	else
		template, source = buildLiteModel(true), "anchored"
	end
	local found: Instance? = template.PrimaryPart or template:FindFirstChild("HumanoidRootPart")
	if found == nil or not found:IsA("BasePart") then
		error("[NpcBench] template has no root part")
	end
	local templateRoot = found :: BasePart
	template.PrimaryPart = templateRoot
	local rootHeight = rootHeightAboveFeet(template, templateRoot)
	local counter = 0

	local function spawnNpc(floorPosition: Vector3, facing: Vector3): Npc
		counter += 1
		local model = template:Clone()
		model.Name = "Npc" .. tostring(counter)
		local root = model.PrimaryPart :: BasePart
		-- +0.25 so the rig drops onto the floor instead of starting interpenetrated
		local rootPos = floorPosition + Vector3.new(0, rootHeight + 0.25, 0)
		local flatFacing = Vector3.new(facing.X, 0, facing.Z)
		if flatFacing.Magnitude < 0.05 then
			flatFacing = -Vector3.zAxis
		end
		model:PivotTo(CFrame.lookAt(rootPos, rootPos + flatFacing.Unit))
		model.Parent = folder

		local driver: Driver
		local unanchored = true
		if rig == "H6" or rig == "H15" then
			local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
			configureHumanoid(humanoid)
			driver = HumanoidDriver.new(humanoid, root)
		elseif rig == "L" then
			driver = LiteDriver.new(root, {
				maxForce = BenchTunables.LITE_MAX_FORCE,
				responsiveness = BenchTunables.LITE_ALIGN_RESPONSIVENESS,
			})
		else
			unanchored = false
			driver = AnchoredDriver.new(root, tickDt)
		end
		if unanchored then
			-- keep NPC physics on the server (network-ownership docs; roblox-networking skill)
			root:SetNetworkOwner(nil)
		end
		return { model = model, root = root, driver = driver, unanchored = unanchored }
	end

	return { source = source, spawn = spawnNpc }
end

return NpcFactory
