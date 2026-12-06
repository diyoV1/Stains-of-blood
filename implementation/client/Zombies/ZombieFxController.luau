--!strict
-- ZombieFxController (client): zombie hit reactions, death ragdolls and headshot mist (D-020). Presentation only: the server
-- decides damage and kills and writes, on the zombie model, HitDir (Vector3 shot direction), HitHead (bool), HitDist (studs)
-- and HitCount (increments per hit), then Dead = true on the killing hit. Nothing here is sent back to the server.
--
--   Hit (HitCount changed, alive): short flinch (body) or stronger stagger (head) - the torso (RootJoint) and head (Neck)
--     joints get a spring-driven C0 offset that is restored exactly when it settles. Local C0 edits are not replicated.
--   Death (Dead = true): the server freezes the body for ZombieFxConfig.DEATH_HANDOFF_TIME. This client clones it into a
--     local ragdoll (BallSocketConstraints, pushed along the bullet, harder for headshots and close kills), hides the original
--     with LocalTransparencyModifier, fades the copy after RAGDOLL_LIFETIME and destroys it. At most RAGDOLL_MAX copies; the
--     oldest goes first. Low graphics (SavedQualityLevel 1..3 or Effects = Low): no physics, the copy sinks and fades.
--   Headshot: a small red mist burst (pooled emitters) and the SOUND_HEADSHOT slot (empty until audio is approved).
-- UNVERIFIED in Studio: R6 joint names / axes ("RootJoint" in HumanoidRootPart, "Neck" in Torso) and local physics of the
-- cloned ragdoll. All numbers: implementation/shared/ZombieFxConfig.luau.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("ZombieFxConfig"))
local Presentation = require(Shared:WaitForChild("ZombiePresentationLogic"))
local MenuState = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("MenuState"))
local HitReactionLogic = require(Shared:WaitForChild("HitReactionLogic"))
local FxSettings = require(Shared:WaitForChild("FxSettings"))
local BloodFx = require(script.Parent:WaitForChild("BloodFx"))
local ZombieGait = require(script.Parent:WaitForChild("ZombieGait"))
local CamoKillFx = require(script.Parent:WaitForChild("CamoKillFx")) -- 2026-12-06 mastery camo kill bursts

local CORPSE_GROUP = "ZombieCorpses" -- registered by the server (NPCService)
local MAX_FRAME_DT = 0.1
local SETTLE = 0.05 -- deg / deg-per-s below which a reaction is finished

-- joint limits { cone, twist } in degrees (same shape as the server fallback ragdoll)
local LIMITS: { [string]: { number } } = {
	Neck = { 40, 30 },
	["Left Shoulder"] = { 90, 45 },
	["Right Shoulder"] = { 90, 45 },
	["Left Hip"] = { 60, 20 },
	["Right Hip"] = { 60, 20 },
}
local DEFAULT_LIMIT = { 60, 30 }

local ZombieFxController = {}

type Spring = { x: number, v: number }
type Reaction = {
	model: Model,
	root: Motor6D?,
	neck: Motor6D?,
	rootC0: CFrame,
	neckC0: CFrame,
	tPitch: Spring,
	tRoll: Spring,
	nPitch: Spring,
	nRoll: Spring,
	knock: Spring, -- run item 8: visual knockback (studs) along knockDir
	knockDir: Vector3, -- in HumanoidRootPart space
}
-- run item 8: a leg hit makes that leg limp for a while (hip C0 swing, restored exactly at the end)
type Limp = { motor: Motor6D, baseC0: CFrame, start: number, duration: number }
type Corpse = {
	model: Model,
	parts: { BasePart },
	base: { number }, -- original transparency per part
	decals: { Decal },
	born: number,
	sink: boolean,
	sinkFrom: { CFrame },
}

local started = false
local folder: Folder? = nil -- local (never replicated) parent for corpse copies and mist emitters
local watched: { [Model]: { RBXScriptConnection } } = {}
local reactions: { [Model]: Reaction } = {}
local reactionCount = 0
local limps: { [Model]: Limp } = {}
local corpses: { Corpse } = {}
local handled: { [Model]: boolean } = {} -- deaths already copied (until the model is reused)
-- Invisible-zombie fix (run item 1): which life (ZombieId) a model was hidden for. A model is only ever hidden while it is
-- that same, dead zombie; reconcileHidden() un-hides everything else 4x per second, so a missed event (pool reuse in one
-- replication frame, streaming, ChildRemoved not firing) can no longer leave a living zombie invisible.
local hiddenFor: { [Model]: any } = {}
local zombiesFolder: Instance? = nil
local RECONCILE_EVERY = 0.25
local lastReconcile = 0
local mistParts: { Part } = {}
local mistNext = 1
local random = Random.new()

---------------------------------------------------------------------------------------------------- helpers

local function step(s: Spring, dt: number)
	local omega = 2 * math.pi * C.REACT_FREQ
	local n = math.max(1, math.ceil(dt * 240))
	local h = dt / n
	for _ = 1, n do
		s.v += (-omega * omega * s.x - 2 * C.REACT_DAMPING * omega * s.v) * h
		s.x += s.v * h
	end
end

local function kick(s: Spring, deg: number)
	s.x = math.clamp(s.x + deg, -C.REACT_MAX_DEG, C.REACT_MAX_DEG)
end

local function settled(s: Spring): boolean
	return math.abs(s.x) < SETTLE and math.abs(s.v) < SETTLE * 10
end

-- Rotates a joint's C0 about its own pivot: pitch about X (positive = top goes backward), roll about Z.
local function offsetC0(c0: CFrame, pitch: number, roll: number): CFrame
	return CFrame.new(c0.Position) * CFrame.Angles(math.rad(pitch), 0, math.rad(-roll)) * c0.Rotation
end

local function isLowGraphics(): boolean
	local level: number? = nil
	pcall(function()
		level = (UserSettings():GetService("UserGameSettings") :: any).SavedQualityLevel.Value
	end)
	return Presentation.isLowGraphics(level, C.LOW_GRAPHICS_LEVEL_MAX) or MenuState.get().effects == "Low"
end

local function setHidden(model: Model, hidden: boolean)
	local value = if hidden then 1 else 0
	hiddenFor[model] = if hidden then (model:GetAttribute("ZombieId") or false) else nil
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			(d :: any).LocalTransparencyModifier = value
		end
	end
end

-- Un-hides every model that is not the same dead zombie it was hidden for (see hiddenFor).
local function reconcileHidden()
	-- 2026-12-04: keep the zombie posture on living zombies (not while a flinch / limp owns the joints)
	for model in watched do
		if model:GetAttribute("Dead") ~= true and reactions[model] == nil and limps[model] == nil then
			ZombieGait.ensure(model)
		end
	end
	for model, id in hiddenFor do
		local stillDead = model.Parent ~= nil
			and model.Parent == zombiesFolder
			and model:GetAttribute("Dead") == true
			and (model:GetAttribute("ZombieId") or false) == id
		if not stillDead then
			setHidden(model, false)
			if model.Parent == nil then
				hiddenFor[model] = nil
			end
		end
	end
end

-- Debug counter (run item 1): how many zombie models this client has, and how many of them it can actually draw.
export type VisibilityCount = {
	models: number,
	living: number,
	visible: number,
	hiddenByFx: number,
	missingParts: number,
}
function ZombieFxController.countVisible(): VisibilityCount
	local out = { models = 0, living = 0, visible = 0, hiddenByFx = 0, missingParts = 0 }
	local f = zombiesFolder
	if f == nil then
		return out
	end
	for _, m in f:GetChildren() do
		if not m:IsA("Model") then
			continue
		end
		out.models += 1
		if m:GetAttribute("Dead") == true then
			continue
		end
		out.living += 1
		local torso = m:FindFirstChild("Torso") or m:FindFirstChild("UpperTorso")
		local head = m:FindFirstChild("Head")
		if torso == nil or head == nil or not torso:IsA("BasePart") or not head:IsA("BasePart") then
			out.missingParts += 1
		elseif (torso :: any).LocalTransparencyModifier >= 1 or (head :: any).LocalTransparencyModifier >= 1 then
			out.hiddenByFx += 1
		elseif torso.Transparency < 1 and head.Transparency < 1 then
			out.visible += 1
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------- reactions

local function endLimp(model: Model)
	local l = limps[model]
	if l then
		if l.motor.Parent then
			l.motor.C0 = l.baseC0
		end
		limps[model] = nil
	end
end

local function endReaction(r: Reaction)
	if r.root and r.root.Parent then
		r.root.C0 = r.rootC0
	end
	if r.neck and r.neck.Parent then
		r.neck.C0 = r.neckC0
	end
	reactions[r.model] = nil
	reactionCount -= 1
end

local function react(model: Model)
	local dir = model:GetAttribute("HitDir")
	local head = model:GetAttribute("HitHead") == true
	local rootPart = model:FindFirstChild("HumanoidRootPart")
	if typeof(dir) ~= "Vector3" or rootPart == nil or not rootPart:IsA("BasePart") then
		return
	end
	local r = reactions[model]
	if r == nil then
		if reactionCount >= C.REACT_MAX_ACTIVE then
			return
		end
		local torso = model:FindFirstChild("Torso")
		local rootJoint = rootPart:FindFirstChild("RootJoint")
		local neck = torso and torso:FindFirstChild("Neck")
		local rj = if rootJoint and rootJoint:IsA("Motor6D") then rootJoint else nil
		local nk = if neck and neck:IsA("Motor6D") then neck else nil
		if rj == nil and nk == nil then
			return
		end
		local created: Reaction = {
			model = model,
			root = rj,
			neck = nk,
			rootC0 = if rj then rj.C0 else CFrame.identity,
			neckC0 = if nk then nk.C0 else CFrame.identity,
			tPitch = { x = 0, v = 0 },
			tRoll = { x = 0, v = 0 },
			nPitch = { x = 0, v = 0 },
			nRoll = { x = 0, v = 0 },
			knock = { x = 0, v = 0 },
			knockDir = Vector3.zero,
		}
		reactions[model] = created
		reactionCount += 1
		r = created
	end
	local rr = r :: Reaction
	local look = rootPart.CFrame.LookVector
	-- run item 8: size of the reaction from the hit location and the gun class (HitReactionLogic)
	local loc = model:GetAttribute("HitLoc")
	local class = model:GetAttribute("HitClass")
	local dist = model:GetAttribute("HitDist")
	local reaction = HitReactionLogic.reactionFor(
		if type(loc) == "string" then loc elseif head then "head" else nil,
		if type(class) == "string" then class else nil,
		if type(dist) == "number" then dist else nil
	)
	local torsoSize = reaction.torsoDeg
	local neckSize = reaction.neckDeg
	if reaction.knock > 0 then
		local flat = Vector3.new(dir.X, 0, dir.Z)
		if flat.Magnitude > 1e-3 then
			rr.knockDir = rootPart.CFrame:VectorToObjectSpace(flat.Unit)
			rr.knock.x = math.max(rr.knock.x, reaction.knock)
		end
	end
	if reaction.limp > 0 then
		local part = model:GetAttribute("HitPart")
		local torso = model:FindFirstChild("Torso")
		local hipName = if part == "Hitbox_LegL" then "Left Hip" else "Right Hip"
		local hip = torso and torso:FindFirstChild(hipName)
		local existing = limps[model]
		if existing then
			existing.start = os.clock() -- a new leg hit refreshes the limp
		elseif hip and hip:IsA("Motor6D") then
			limps[model] = { motor = hip, baseC0 = hip.C0, start = os.clock(), duration = reaction.limp }
		end
	end
	local tp, tr = Presentation.reactionKick(dir.X, dir.Z, look.X, look.Z, torsoSize)
	local np, nr = Presentation.reactionKick(dir.X, dir.Z, look.X, look.Z, neckSize)
	kick(rr.tPitch, tp)
	kick(rr.tRoll, tr)
	kick(rr.nPitch, np)
	kick(rr.nRoll, nr)
end

local function stepLimps(now: number)
	for model, l in limps do
		local age = now - l.start
		if model.Parent == nil or model:GetAttribute("Dead") == true or age >= l.duration or l.motor.Parent == nil then
			endLimp(model)
		else
			l.motor.C0 = l.baseC0 * CFrame.Angles(math.rad(HitReactionLogic.limpAngle(age, l.duration)), 0, 0)
		end
	end
end

local function stepReactions(dt: number)
	for model, r in reactions do
		if model.Parent == nil or model:GetAttribute("Dead") == true then
			endReaction(r)
			continue
		end
		step(r.tPitch, dt)
		step(r.tRoll, dt)
		step(r.nPitch, dt)
		step(r.nRoll, dt)
		step(r.knock, dt)
		if
			settled(r.tPitch)
			and settled(r.tRoll)
			and settled(r.nPitch)
			and settled(r.nRoll)
			and math.abs(r.knock.x) < 0.01
		then
			endReaction(r)
			continue
		end
		if r.root then
			r.root.C0 = CFrame.new(r.knockDir * r.knock.x) * offsetC0(r.rootC0, r.tPitch.x, r.tRoll.x)
		end
		if r.neck then
			r.neck.C0 = offsetC0(r.neckC0, r.nPitch.x, r.nRoll.x)
		end
	end
end

---------------------------------------------------------------------------------------------------- headshot mist

local function buildMist(parent: Instance)
	local col = Color3.fromRGB(C.MIST_COLOR[1], C.MIST_COLOR[2], C.MIST_COLOR[3])
	for i = 1, C.MIST_POOL do
		local p = Instance.new("Part")
		p.Name = "Mist" .. i
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 1
		p.Size = Vector3.one * 0.2
		p.Parent = parent
		local e = Instance.new("ParticleEmitter")
		e.Enabled = false
		e.Rate = 0
		e.Color = ColorSequence.new(col)
		e.LightEmission = 0
		e.Lifetime = NumberRange.new(C.MIST_LIFETIME * 0.6, C.MIST_LIFETIME)
		e.Speed = NumberRange.new(C.MIST_SPEED * 0.4, C.MIST_SPEED)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Drag = 4
		e.Acceleration = Vector3.new(0, -6, 0)
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, C.MIST_SIZE * 0.3),
			NumberSequenceKeypoint.new(1, C.MIST_SIZE),
		})
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Parent = p
		table.insert(mistParts, p)
	end
end

local function playHeadshotSound(position: Vector3)
	if C.SOUND_HEADSHOT == "" or folder == nil then
		return
	end
	local holder = Instance.new("Attachment")
	holder.WorldPosition = position
	holder.Parent = Workspace.Terrain
	local sound = Instance.new("Sound")
	sound.SoundId = C.SOUND_HEADSHOT
	sound.Volume = C.SOUND_HEADSHOT_VOLUME
	sound.Parent = holder
	sound:Play()
	task.delay(3, function()
		holder:Destroy()
	end)
end

local function mist(model: Model)
	local head = model:FindFirstChild("Head")
	if head == nil or not head:IsA("BasePart") or #mistParts == 0 then
		return
	end
	local p = mistParts[mistNext]
	mistNext = mistNext % #mistParts + 1
	p.CFrame = CFrame.new(head.Position)
	local emitter = p:FindFirstChildOfClass("ParticleEmitter")
	if emitter then
		emitter:Emit(math.max(1, math.round(C.MIST_PARTICLES * MenuState.effectDensity())))
	end
	playHeadshotSound(head.Position)
end

---------------------------------------------------------------------------------------------------- death

local function removeCorpse(index: number)
	local corpse = table.remove(corpses, index) :: Corpse
	corpse.model:Destroy()
end

-- Turns the copy's Motor6Ds into limited ball sockets (the root part was removed, so the torso is free).
local function ragdollCopy(copy: Model)
	for _, d in copy:GetDescendants() do
		if d:IsA("Motor6D") and d.Part0 and d.Part1 then
			local part0, part1 = d.Part0 :: BasePart, d.Part1 :: BasePart
			local a0 = Instance.new("Attachment")
			a0.CFrame = d.C0
			a0.Parent = part0
			local a1 = Instance.new("Attachment")
			a1.CFrame = d.C1
			a1.Parent = part1
			local limit = LIMITS[d.Name] or DEFAULT_LIMIT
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
			d:Destroy()
		end
	end
end

-- Owner request 2026-12-04: headshot kill = the head comes off the corpse in a red burst. Removes the copy's Head with its
-- face decal and any hat / hair welded to it, and makes the neck joint go away so the ragdoll has no head.
local function popHead(copy: Model, at: Vector3)
	local headPart = copy:FindFirstChild("Head")
	if headPart == nil or not headPart:IsA("BasePart") then
		return
	end
	for _, acc in copy:GetChildren() do
		if acc:IsA("Accessory") then
			local handle = acc:FindFirstChild("Handle")
			local weld = handle and handle:FindFirstChildWhichIsA("JointInstance")
			if weld and ((weld :: any).Part0 == headPart or (weld :: any).Part1 == headPart) then
				acc:Destroy()
			end
		end
	end
	for _, d in copy:GetChildren() do
		local weld = d:FindFirstChildOfClass("WeldConstraint")
		local onHead = weld ~= nil and (weld.Part0 == headPart or weld.Part1 == headPart)
		if d.Name == "ZombieEye" or (d.Name == "BloodWound" or d.Name == "LookGear") and onHead then
			d:Destroy()
		end
	end
	headPart:Destroy() -- also removes the Neck motor's Part1 (ragdollCopy skips joints without both parts)
	if #mistParts > 0 then
		local p = mistParts[mistNext]
		mistNext = mistNext % #mistParts + 1
		p.CFrame = CFrame.new(at)
		local emitter = p:FindFirstChildOfClass("ParticleEmitter")
		if emitter then
			emitter:Emit(math.max(1, math.round(C.MIST_PARTICLES * C.HEAD_POP_BURST_MULT * MenuState.effectDensity())))
		end
	end
	BloodFx.burst(at)
end

-- Owner request 2026-12-04: short procedural death before the ragdoll (body-shot kills). The torso is held (anchored) and
-- moved along a little arc while the joints go limp: style 1 staggers back, style 2 buckles forward to the knees.
local function playDeathPose(copy: Model, back: boolean): BasePart?
	local torso = copy:FindFirstChild("Torso") or copy:FindFirstChild("UpperTorso")
	if torso == nil or not torso:IsA("BasePart") then
		return nil
	end
	torso.Anchored = true
	local info = TweenInfo.new(C.DEATH_ANIM_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local pitch = if back then math.rad(-24) else math.rad(30)
	local drop = if back then 0.5 else 1.4
	local slide = if back then 0.9 else -0.3 -- along the torso's back (+Z)
	local goal = torso.CFrame
		* CFrame.new(0, -drop, slide)
		* CFrame.Angles(pitch, math.rad(random:NextNumber(-12, 12)), 0)
	TweenService:Create(torso, info, { CFrame = goal }):Play()
	local poses: { [string]: CFrame } = {
		Neck = CFrame.Angles(math.rad(if back then -30 else 35), 0, 0),
		["Right Shoulder"] = CFrame.Angles(0, 0, math.rad(if back then 40 else -25)),
		["Left Shoulder"] = CFrame.Angles(0, 0, math.rad(if back then -40 else 25)),
		["Right Hip"] = CFrame.Angles(0, 0, math.rad(if back then 10 else 45)),
		["Left Hip"] = CFrame.Angles(0, 0, math.rad(if back then -10 else -45)),
	}
	for _, d in copy:GetDescendants() do
		if d:IsA("Motor6D") then
			local pose = poses[d.Name]
			if pose then
				TweenService:Create(d, info, { C0 = d.C0 * pose }):Play()
			end
		end
	end
	return torso
end

local function onDeath(model: Model)
	if handled[model] or folder == nil then
		return
	end
	handled[model] = true
	local r = reactions[model]
	if r then
		endReaction(r) -- copy the un-flinched pose
	end
	endLimp(model)
	local rootForPool = model:FindFirstChild("HumanoidRootPart")
	if rootForPool and rootForPool:IsA("BasePart") then
		BloodFx.corpse(rootForPool.Position) -- heavy-blood only (FxSettings.bloodPools)
	end
	-- (the headshot mist already played from the HitCount change, which arrives before Dead)

	local wasArchivable = model.Archivable
	model.Archivable = true
	local ok, copy = pcall(function()
		return model:Clone()
	end)
	model.Archivable = wasArchivable
	if not ok or copy == nil then
		return
	end
	local c = copy :: Model
	for _, d in c:GetDescendants() do
		-- (hitboxes, run item 2, are invisible server hit parts: not part of the corpse)
		if
			d:IsA("Humanoid")
			or d:IsA("Script")
			or d:IsA("LocalScript")
			or d:IsA("ModuleScript")
			or d:GetAttribute("Hitbox") == true
		then
			d:Destroy()
		end
	end
	local copyRoot = c:FindFirstChild("HumanoidRootPart")
	if copyRoot then
		copyRoot:Destroy()
	end

	while #corpses >= C.RAGDOLL_MAX do
		removeCorpse(1)
	end

	local low = isLowGraphics()
	local parts: { BasePart } = {}
	local base: { number } = {}
	local decals: { Decal } = {}
	local sinkFrom: { CFrame } = {}
	for _, d in c:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = low
			d.CanCollide = not low
			d.CanQuery = false
			d.CanTouch = false
			d.CollisionGroup = CORPSE_GROUP
			d.LocalTransparencyModifier = 0
			table.insert(parts, d)
			table.insert(base, d.Transparency)
			table.insert(sinkFrom, d.CFrame)
		elseif d:IsA("Decal") then
			d.LocalTransparencyModifier = 0
			table.insert(decals, d)
		end
	end
	-- 2026-12-06: killed by a gun wearing a mastery camo: freeze, glow, burst (CamoKillFx) instead of a ragdoll
	local camoStyle = CamoKillFx.styleOf(model)
	if camoStyle then
		c.Name = "Corpse"
		c.Parent = folder
		setHidden(model, true)
		CamoKillFx.play(c, parts, camoStyle)
		return
	end
	local head = model:GetAttribute("HitHead") == true
	local headWorld = (function(): Vector3?
		local h = c:FindFirstChild("Head")
		return if h and h:IsA("BasePart") then h.Position else nil
	end)()
	local animate = C.DEATH_ANIM and not low and not head
	if not low and not animate then
		ragdollCopy(c)
	end
	c.Name = "Corpse"
	c.Parent = folder
	setHidden(model, true)
	if head and C.HEAD_POP and headWorld then
		popHead(c, headWorld)
	end

	local function launch(pushMult: number)
		local dir = model:GetAttribute("HitDir")
		local distance = model:GetAttribute("HitDist")
		local torso = c:FindFirstChild("Torso")
		local center = if torso and torso:IsA("BasePart") then torso.Position else c:GetPivot().Position
		local flat = if typeof(dir) == "Vector3" then dir else Vector3.new(0, 0, 0)
		local dx, dy, dz =
			Presentation.impulseDirection(center.X - flat.X, center.Z - flat.Z, center.X, center.Z, C.RAGDOLL_UPWARD)
		local speed = Presentation.deathPushSpeed(C, if type(distance) == "number" then distance else math.huge, head)
		local push = Vector3.new(dx, dy, dz) * speed * pushMult
		for _, part in parts do
			part.AssemblyLinearVelocity = push
		end
		if torso and torso:IsA("BasePart") then
			torso.AssemblyAngularVelocity = Vector3.new(
				random:NextNumber(-1, 1),
				random:NextNumber(-1, 1),
				random:NextNumber(-1, 1)
			) * C.RAGDOLL_SPIN
		end
		local headPart = c:FindFirstChild("Head")
		if head and headPart and headPart:IsA("BasePart") then
			headPart.AssemblyLinearVelocity = push + Vector3.new(dx, 0.2, dz).Unit * C.RAGDOLL_HEAD_SNAP_SPEED
		end
	end
	if animate then
		local torsoHeld = playDeathPose(c, random:NextNumber() < 0.5)
		task.delay(C.DEATH_ANIM_TIME, function()
			if c.Parent == nil then
				return -- corpse already removed (cap)
			end
			ragdollCopy(c)
			if torsoHeld then
				torsoHeld.Anchored = false
			end
			launch(C.DEATH_ANIM_PUSH_MULT)
		end)
	elseif not low then
		launch(1)
	end

	table.insert(corpses, {
		model = c,
		parts = parts,
		base = base,
		decals = decals,
		born = os.clock(),
		sink = low,
		sinkFrom = sinkFrom,
	})
end

local function stepCorpses(now: number)
	for i = #corpses, 1, -1 do
		local corpse = corpses[i]
		local age = now - corpse.born
		local fadeStart = if corpse.sink then 0 else C.RAGDOLL_LIFETIME
		local fadeTime = if corpse.sink then C.RAGDOLL_FADE_TIME * 1.5 else C.RAGDOLL_FADE_TIME
		if age >= fadeStart then
			local alpha = math.clamp((age - fadeStart) / math.max(fadeTime, 0.01), 0, 1)
			if alpha >= 1 or corpse.model.Parent == nil then
				removeCorpse(i)
				continue
			end
			for j, part in corpse.parts do
				part.Transparency = corpse.base[j] + (1 - corpse.base[j]) * alpha
				if corpse.sink then
					part.CFrame = corpse.sinkFrom[j] - Vector3.new(0, C.SINK_DEPTH * alpha, 0)
				end
			end
			for _, decal in corpse.decals do
				decal.Transparency = alpha
			end
		end
	end
end

---------------------------------------------------------------------------------------------------- watching

local function unwatch(model: Model)
	ZombieGait.forget(model)
	local conns = watched[model]
	if conns then
		for _, c in conns do
			c:Disconnect()
		end
		watched[model] = nil
	end
	local r = reactions[model]
	if r then
		endReaction(r)
	end
	endLimp(model)
	handled[model] = nil
end

local function watch(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local m = model :: Model
	if watched[m] then
		-- re-added without a ChildRemoved we saw: still make sure a living zombie is drawn
		if m:GetAttribute("Dead") ~= true then
			setHidden(m, false)
			handled[m] = nil
		end
		return
	end
	-- a pooled model coming back: undo our local hiding
	setHidden(m, false)
	handled[m] = nil
	ZombieGait.apply(m) -- 2026-12-04: zombie posture (arms forward, hunch, head tilt)
	local conns: { RBXScriptConnection } = {}
	table.insert(
		conns,
		m.DescendantAdded:Connect(function(d: Instance)
			-- parts that stream in late follow the model's current hidden state
			if hiddenFor[m] ~= nil and (d:IsA("BasePart") or d:IsA("Decal")) then
				(d :: any).LocalTransparencyModifier = 1
			end
		end)
	)
	table.insert(
		conns,
		m:GetAttributeChangedSignal("ZombieId"):Connect(function()
			-- a new life on a pooled model is always drawn
			if m:GetAttribute("Dead") ~= true then
				setHidden(m, false)
				handled[m] = nil
			end
			if reactions[m] == nil and limps[m] == nil then
				ZombieGait.apply(m) -- new life, new posture
			end
			BloodFx.clearWounds(m)
		end)
	)
	table.insert(
		conns,
		m:GetAttributeChangedSignal("HitCount"):Connect(function()
			local headHit = m:GetAttribute("HitHead") == true
			if headHit and m:GetAttribute("Dead") ~= true and FxSettings.blood() ~= "Off" then
				mist(m)
			end
			-- run item 8: blood spray at the exact hit point along the bullet + a splat behind / below
			local pos, dir = m:GetAttribute("HitPos"), m:GetAttribute("HitDir")
			if typeof(pos) == "Vector3" and typeof(dir) == "Vector3" then
				BloodFx.hit(pos, dir, headHit)
				BloodFx.wound(m, pos) -- 2026-12-04: the hit leaves a mark on the body
			end
			if m:GetAttribute("Dead") ~= true then
				react(m)
			end
		end)
	)
	table.insert(
		conns,
		m:GetAttributeChangedSignal("Dead"):Connect(function()
			if m:GetAttribute("Dead") == true then
				onDeath(m)
			else
				setHidden(m, false)
				handled[m] = nil
			end
		end)
	)
	watched[m] = conns
	if m:GetAttribute("Dead") == true then
		onDeath(m)
	end
end

---------------------------------------------------------------------------------------------------- public

function ZombieFxController.start()
	if started then
		return
	end
	started = true
	local f = Instance.new("Folder")
	f.Name = "LocalZombieFx"
	f.Parent = Workspace
	folder = f
	buildMist(f)
	BloodFx.start(f)
	task.spawn(function()
		local zombies = Workspace:WaitForChild("Zombies", 30)
		if zombies == nil then
			return
		end
		zombiesFolder = zombies
		for _, child in zombies:GetChildren() do
			watch(child)
		end
		zombies.ChildAdded:Connect(watch)
		zombies.ChildRemoved:Connect(function(child: Instance)
			if child:IsA("Model") then
				unwatch(child)
			end
		end)
	end)
	RunService.RenderStepped:Connect(function(dtRaw: number)
		local dt = math.min(dtRaw, MAX_FRAME_DT)
		stepReactions(dt)
		local now = os.clock()
		stepLimps(now)
		BloodFx.step(now)
		stepCorpses(now)
		if now - lastReconcile >= RECONCILE_EVERY then
			lastReconcile = now
			reconcileHidden()
		end
	end)
end

return ZombieFxController
