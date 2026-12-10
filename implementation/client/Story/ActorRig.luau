--!strict
-- ActorRig (client, D-128): the people and objects in a cutscene.
--   * Part-built characters from a CutsceneConfig rig (skin / shirt / pants colours, robe, hood, coat, hat, white mask,
--     hair, glasses, glowing eyes, scale). Every limb is placed from the root each frame, so poses blend and walking
--     swings arms and legs. Poses: idle, kneel, raise, hold, aim, point, cower, zombie, fall, sit, phone, cheer.
--   * "squad" actors are clones of the players' own avatars (Archivable copy, anchored, no scripts); their shoulders,
--     hips and neck are posed through the Motor6D Transforms, so friends see themselves in the story.
--   * Props (heart, half heart, screen, train) are glowing objects with their own idle motion (beat, flicker).
-- Presentation only: built and destroyed by CutscenePlayer, never sent to the server.

local Players = game:GetService("Players")

local ActorRig = {}

export type Actor = {
	model: Model,
	root: CFrame, -- feet position + facing
	pose: string,
	poseFrom: string,
	poseAt: number, -- clock when the pose changed (blend)
	walkFrom: Vector3?,
	walkTo: Vector3?,
	walkStart: number,
	walkTime: number,
	glow: boolean,
	hidden: boolean,
	kind: string, -- "rig" | "avatar" | "prop"
	parts: { [string]: BasePart },
	motors: { [string]: Motor6D },
	scale: number,
	propKind: string?,
	update: (self: Actor, now: number) -> (),
}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function mk(
	model: Model,
	name: string,
	size: Vector3,
	color: Color3,
	mat: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	if shape then
		p.Shape = shape
	end
	p.Parent = model
	return p
end

-- limb angles (radians, about the actor's right axis; + = forward / up) per pose
type Pose = {
	armL: number,
	armR: number,
	armLOut: number?, -- sideways spread
	armROut: number?,
	legL: number,
	legR: number,
	drop: number, -- how far the body sinks (studs, before scale)
	lean: number, -- body pitch (+ = forward)
	head: number, -- head pitch (+ = down)
	lie: boolean?,
}
local POSES: { [string]: Pose } = {
	idle = { armL = 0.05, armR = 0.05, legL = 0, legR = 0, drop = 0, lean = 0, head = 0 },
	kneel = { armL = 0.2, armR = 0.2, legL = 1.5, legR = -0.2, drop = 1.3, lean = 0.15, head = 0.35 },
	raise = {
		armL = 2.7,
		armR = 2.7,
		armLOut = 0.35,
		armROut = 0.35,
		legL = 0,
		legR = 0,
		drop = 0,
		lean = -0.12,
		head = -0.3,
	},
	hold = {
		armL = 1.4,
		armR = 1.4,
		armLOut = -0.15,
		armROut = -0.15,
		legL = 0,
		legR = 0,
		drop = 0,
		lean = 0,
		head = 0.2,
	},
	aim = {
		armL = 1.45,
		armR = 1.5,
		armLOut = -0.45,
		armROut = 0,
		legL = 0.25,
		legR = -0.2,
		drop = 0.1,
		lean = 0.05,
		head = 0,
	},
	point = { armL = 0.05, armR = 1.55, legL = 0, legR = 0, drop = 0, lean = 0, head = 0 },
	cower = {
		armL = 2.1,
		armR = 2.1,
		armLOut = -0.5,
		armROut = -0.5,
		legL = 0.35,
		legR = 0.2,
		drop = 0.5,
		lean = 0.35,
		head = 0.4,
	},
	zombie = { armL = 1.5, armR = 1.35, legL = 0, legR = 0, drop = 0.1, lean = 0.2, head = 0.25 },
	fall = { armL = 2.9, armR = 0.4, legL = 0, legR = 0.2, drop = 0, lean = 0, head = 0, lie = true },
	sit = { armL = 0.3, armR = 0.4, legL = 1.55, legR = 1.55, drop = 1.15, lean = 0, head = 0.1 },
	-- D-130
	stagger = {
		armL = 0.9,
		armR = 1.3,
		armLOut = 0.5,
		armROut = 0.6,
		legL = -0.35,
		legR = 0.3,
		drop = 0.25,
		lean = -0.4,
		head = -0.25,
	},
	lunge = { armL = 1.75, armR = 1.65, legL = 0.6, legR = -0.5, drop = 0.35, lean = 0.6, head = -0.2 },
	bow = { armL = 0.4, armR = 0.4, armLOut = 0.6, armROut = 0.6, legL = 0, legR = 0, drop = 0, lean = 0.7, head = 0.3 },
	sit_hold = {
		armL = 1.2,
		armR = 1.2,
		armLOut = -0.2,
		armROut = -0.2,
		legL = 1.55,
		legR = 1.55,
		drop = 1.15,
		lean = 0.1,
		head = 0.4,
	},
	phone = { armL = 0.05, armR = 2.2, armROut = -0.6, legL = 0, legR = 0, drop = 0, lean = 0, head = 0.15 },
	cheer = {
		armL = 2.9,
		armR = 2.9,
		armLOut = 0.2,
		armROut = 0.2,
		legL = 0,
		legR = 0,
		drop = 0,
		lean = -0.15,
		head = -0.25,
	},
}
local BLEND = 0.35

local function blend(a: Pose, b: Pose, k: number): Pose
	local function m(x: number?, y: number?): number
		return (x or 0) + ((y or 0) - (x or 0)) * k
	end
	return {
		armL = m(a.armL, b.armL),
		armR = m(a.armR, b.armR),
		armLOut = m(a.armLOut, b.armLOut),
		armROut = m(a.armROut, b.armROut),
		legL = m(a.legL, b.legL),
		legR = m(a.legR, b.legR),
		drop = m(a.drop, b.drop),
		lean = m(a.lean, b.lean),
		head = m(a.head, b.head),
		lie = if k < 0.5 then a.lie else b.lie,
	}
end

local function currentPose(self: Actor, now: number): Pose
	local k = math.clamp((now - self.poseAt) / BLEND, 0, 1)
	return blend(POSES[self.poseFrom] or POSES.idle, POSES[self.pose] or POSES.idle, k)
end

-- walking: position along the path + swing phase
local function walkState(self: Actor, now: number): (Vector3?, number)
	local from, to = self.walkFrom, self.walkTo
	if from == nil or to == nil then
		return nil, 0
	end
	local a = math.clamp((now - self.walkStart) / math.max(self.walkTime, 1e-3), 0, 1)
	local pos = from:Lerp(to, a)
	if a >= 1 then
		self.walkFrom, self.walkTo = nil, nil
		local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
		self.root = if flat.Magnitude > 0.05 then CFrame.lookAt(to, to + flat) else CFrame.new(to) * self.root.Rotation
		return nil, 0
	end
	return pos, math.sin((now - self.walkStart) * 9)
end

------------------------------------------------------------------------------------------------ part-built rigs

local function buildRig(def: any): (Model, { [string]: BasePart })
	local m = Instance.new("Model")
	m.Name = "Actor_" .. def.name
	local parts: { [string]: BasePart } = {}
	local skin, shirt, pants = rgb(def.skin), rgb(def.shirt), rgb(def.pants)
	local fabric = if def.robe then Enum.Material.Fabric else Enum.Material.SmoothPlastic
	parts.torso = mk(m, "Torso", Vector3.new(2, 2, 1), shirt, fabric)
	parts.head = mk(m, "Head", Vector3.new(1.2, 1.2, 1.2), skin)
	parts.armL = mk(m, "ArmL", Vector3.new(0.9, 2, 0.9), if def.coat then rgb(def.coat) else shirt, fabric)
	parts.armR = mk(m, "ArmR", Vector3.new(0.9, 2, 0.9), if def.coat then rgb(def.coat) else shirt, fabric)
	parts.legL = mk(m, "LegL", Vector3.new(0.95, 2, 0.95), pants)
	parts.legR = mk(m, "LegR", Vector3.new(0.95, 2, 0.95), pants)
	parts.handL = mk(m, "HandL", Vector3.new(0.6, 0.6, 0.6), skin)
	parts.handR = mk(m, "HandR", Vector3.new(0.6, 0.6, 0.6), skin)
	if def.robe then
		parts.robe = mk(m, "Robe", Vector3.new(2.3, 2.1, 1.5), shirt, Enum.Material.Fabric)
	end
	if def.coat then
		parts.coat = mk(m, "Coat", Vector3.new(2.15, 2.6, 1.15), rgb(def.coat), Enum.Material.Fabric)
	end
	if def.hood then
		parts.hood = mk(m, "Hood", Vector3.new(1.5, 1.45, 1.45), shirt, Enum.Material.Fabric)
	end
	if def.hat then
		parts.hat = mk(m, "Hat", Vector3.new(2, 0.15, 2), rgb(def.hat), Enum.Material.Fabric, Enum.PartType.Cylinder)
		parts.hatTop =
			mk(m, "HatTop", Vector3.new(0.9, 1.1, 1.1), rgb(def.hat), Enum.Material.Fabric, Enum.PartType.Cylinder)
	end
	if def.hair then
		parts.hair = mk(m, "Hair", Vector3.new(1.3, 0.45, 1.3), rgb(def.hair))
	end
	if def.mask then
		parts.mask = mk(m, "Mask", Vector3.new(1.05, 1.15, 0.2), Color3.fromRGB(245, 242, 235), Enum.Material.Marble)
	end
	if def.glasses then
		parts.glasses = mk(m, "Glasses", Vector3.new(1.0, 0.22, 0.1), Color3.fromRGB(20, 20, 24), Enum.Material.Glass)
	end
	-- eyes: dark, or glowing when the rig has an eye colour (and when an act makes it glow)
	-- D-130 a mouth: a thin line on people, a wide black one with teeth on anything with glowing eyes
	local monster = def.eyes ~= nil and def.name ~= "Marta"
	parts.mouth = mk(
		m,
		"Mouth",
		if monster then Vector3.new(0.5, 0.2, 0.05) else Vector3.new(0.3, 0.05, 0.05),
		Color3.fromRGB(28, 10, 10)
	)
	if monster then
		parts.teeth = mk(m, "Teeth", Vector3.new(0.4, 0.05, 0.07), Color3.fromRGB(214, 200, 170))
	end
	parts.eyeL = mk(m, "EyeL", Vector3.new(0.18, 0.14, 0.05), Color3.fromRGB(20, 16, 14))
	parts.eyeR = mk(m, "EyeR", Vector3.new(0.18, 0.14, 0.05), Color3.fromRGB(20, 16, 14))
	for _, p in parts do
		p.CastShadow = p ~= parts.eyeL and p ~= parts.eyeR
	end
	return m, parts
end

local function setGlow(self: Actor, color: Color3)
	for _, n in { "eyeL", "eyeR" } do
		local e = self.parts[n]
		if e then
			e.Material = Enum.Material.Neon
			e.Color = color
			e.Size = Vector3.new(0.22, 0.16, 0.06)
		end
	end
	local head = self.parts.head
	if head and head:FindFirstChild("EyeGlow") == nil then
		local l = Instance.new("PointLight")
		l.Name = "EyeGlow"
		l.Color = color
		l.Range = 6
		l.Brightness = 1.2
		l.Parent = head
	end
end

local function placeRig(self: Actor, now: number)
	local s = self.scale
	local walkPos, swing = walkState(self, now)
	local pose = currentPose(self, now)
	local base = self.root
	if walkPos then
		local to = self.walkTo :: Vector3
		local flat = Vector3.new(to.X - walkPos.X, 0, to.Z - walkPos.Z)
		base = if flat.Magnitude > 0.05
			then CFrame.lookAt(walkPos, walkPos + flat)
			else CFrame.new(walkPos) * base.Rotation
	end
	local p = self.parts
	local breathe = math.sin(now * 2.2 + self.walkStart) * 0.03
	local zombieSway = if self.pose == "zombie" then math.sin(now * 3 + self.walkStart) * 0.08 else 0
	local legSwing = if walkPos then swing * 0.6 else 0
	local armSwing = if walkPos
			and self.pose ~= "zombie"
			and self.pose ~= "aim"
			and self.pose ~= "hold"
		then swing * 0.5
		else 0
	local hips: CFrame
	if pose.lie then
		-- lying on the back along the facing direction
		hips = base * CFrame.new(0, 0.5 * s, 0) * CFrame.Angles(-math.pi / 2, 0, 0) * CFrame.new(0, 0, 0)
	else
		hips = base
			* CFrame.new(0, (2 - pose.drop) * s, 0)
			* CFrame.Angles(-pose.lean + zombieSway * 0.3, 0, zombieSway)
	end
	local torso = hips * CFrame.new(0, 1 * s, 0) * CFrame.new(0, breathe * s, 0)
	p.torso.Size = Vector3.new(2, 2, 1) * s
	p.torso.CFrame = torso
	local neck = torso * CFrame.new(0, 1 * s, 0) * CFrame.Angles(-pose.head, 0, 0)
	p.head.Size = Vector3.new(1.2, 1.2, 1.2) * s
	p.head.CFrame = neck * CFrame.new(0, 0.65 * s, 0)
	local function limb(
		part: BasePart,
		hand: BasePart?,
		at: CFrame,
		angle: number,
		out: number,
		len: number,
		size: Vector3
	)
		local cf = at * CFrame.Angles(angle, 0, out) * CFrame.new(0, -len / 2 * s, 0)
		part.Size = size * s
		part.CFrame = cf
		if hand then
			hand.Size = Vector3.new(0.6, 0.6, 0.6) * s
			hand.CFrame = cf * CFrame.new(0, -len / 2 * s - 0.15 * s, 0)
		end
	end
	limb(
		p.armL,
		p.handL,
		torso * CFrame.new(-1.45 * s, 0.85 * s, 0),
		pose.armL + armSwing,
		-(pose.armLOut or 0),
		2,
		Vector3.new(0.9, 2, 0.9)
	)
	limb(
		p.armR,
		p.handR,
		torso * CFrame.new(1.45 * s, 0.85 * s, 0),
		pose.armR - armSwing,
		pose.armROut or 0,
		2,
		Vector3.new(0.9, 2, 0.9)
	)
	limb(p.legL, nil, hips * CFrame.new(-0.5 * s, 0, 0), pose.legL - legSwing, 0, 2, Vector3.new(0.95, 2, 0.95))
	limb(p.legR, nil, hips * CFrame.new(0.5 * s, 0, 0), pose.legR + legSwing, 0, 2, Vector3.new(0.95, 2, 0.95))
	if p.robe then
		p.robe.Size = Vector3.new(2.3, 2.1, 1.5) * s
		p.robe.CFrame = hips * CFrame.new(0, -1 * s, 0)
	end
	if p.coat then
		p.coat.Size = Vector3.new(2.15, 2.6, 1.15) * s
		p.coat.CFrame = torso * CFrame.new(0, -0.45 * s, 0.02 * s)
	end
	local headCf = p.head.CFrame
	if p.hood then
		p.hood.Size = Vector3.new(1.5, 1.45, 1.45) * s
		p.hood.CFrame = headCf * CFrame.new(0, 0.12 * s, 0.14 * s)
	end
	if p.hat then
		p.hat.Size = Vector3.new(0.15, 2.2, 2.2) * s
		p.hat.CFrame = headCf * CFrame.new(0, 0.62 * s, 0) * CFrame.Angles(0, 0, math.pi / 2)
		local top = p.hatTop :: BasePart
		top.Size = Vector3.new(1, 1.2, 1.2) * s
		top.CFrame = headCf * CFrame.new(0, 1.15 * s, 0) * CFrame.Angles(0, 0, math.pi / 2)
	end
	if p.hair then
		p.hair.Size = Vector3.new(1.3, 0.45, 1.3) * s
		p.hair.CFrame = headCf * CFrame.new(0, 0.55 * s, 0.05 * s)
	end
	if p.mask then
		p.mask.Size = Vector3.new(1.05, 1.15, 0.2) * s
		p.mask.CFrame = headCf * CFrame.new(0, 0, -0.62 * s)
	end
	if p.glasses then
		p.glasses.Size = Vector3.new(1.0, 0.22, 0.1) * s
		p.glasses.CFrame = headCf * CFrame.new(0, 0.12 * s, -0.62 * s)
	end
	local eyeZ = if p.mask then -0.73 else -0.61
	p.eyeL.CFrame = headCf * CFrame.new(-0.24 * s, 0.12 * s, eyeZ * s)
	p.eyeR.CFrame = headCf * CFrame.new(0.24 * s, 0.12 * s, eyeZ * s)
	if s > 1.05 then
		p.eyeL.Size = Vector3.new(0.24, 0.16, 0.06) * s
		p.eyeR.Size = p.eyeL.Size
	end
	if p.mouth then
		local monster = p.teeth ~= nil
		p.mouth.Size = (if monster then Vector3.new(0.52, 0.22, 0.05) else Vector3.new(0.3, 0.05, 0.05)) * s
		p.mouth.CFrame = headCf * CFrame.new(0, -0.26 * s, eyeZ * s)
		if monster then
			p.teeth.Size = Vector3.new(0.42, 0.05, 0.07) * s
			p.teeth.CFrame = headCf * CFrame.new(0, -0.2 * s, eyeZ * s)
		end
	end
end

------------------------------------------------------------------------------------------------ player avatars

local MOTOR_NAMES = {
	armL = { "LeftShoulder", "Left Shoulder" },
	armR = { "RightShoulder", "Right Shoulder" },
	legL = { "LeftHip", "Left Hip" },
	legR = { "RightHip", "Right Hip" },
	neck = { "Neck" },
	waist = { "Waist" },
}

local function cloneAvatar(player: Player?): Model?
	local character = player and player.Character
	if character == nil then
		return nil
	end
	local was = character.Archivable
	character.Archivable = true
	local ok, copy = pcall(function()
		return character:Clone()
	end)
	character.Archivable = was
	if not ok or copy == nil then
		return nil
	end
	local m = copy :: Model
	for _, d in m:GetDescendants() do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ForceField") or d:IsA("BillboardGui") or d:IsA("Tool") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.LocalTransparencyModifier = 0
		end
	end
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.PlatformStand = true
		local animator = hum:FindFirstChildOfClass("Animator")
		if animator then
			animator:Destroy()
		end
	end
	local root = m:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = true
		root.Transparency = 1
		m.PrimaryPart = root
	end
	m.Name = "Actor_" .. (player :: Player).Name
	return m
end

local function placeAvatar(self: Actor, now: number)
	local walkPos, swing = walkState(self, now)
	local base = self.root
	if walkPos then
		local to = self.walkTo :: Vector3
		local flat = Vector3.new(to.X - walkPos.X, 0, to.Z - walkPos.Z)
		base = if flat.Magnitude > 0.05
			then CFrame.lookAt(walkPos, walkPos + flat)
			else CFrame.new(walkPos) * base.Rotation
	end
	local pose = currentPose(self, now)
	local hum = self.model:FindFirstChildOfClass("Humanoid")
	local hipHeight = if hum then hum.HipHeight else 2
	local rootPart = self.model.PrimaryPart
	if rootPart == nil then
		return
	end
	local rootSize = rootPart.Size.Y
	local lift = (if hum and hum.RigType == Enum.HumanoidRigType.R15 then hipHeight + rootSize / 2 else 3)
	local cf: CFrame
	if pose.lie then
		cf = base * CFrame.new(0, 0.6, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
	else
		cf = base * CFrame.new(0, lift - pose.drop, 0) * CFrame.Angles(-pose.lean, 0, 0)
	end
	rootPart.CFrame = cf
	local legSwing = if walkPos then swing * 0.6 else 0
	local armSwing = if walkPos and self.pose ~= "aim" then swing * 0.5 else 0
	local m = self.motors
	local r15 = hum ~= nil and hum.RigType == Enum.HumanoidRigType.R15
	-- R15 motors rotate about X for forward swing; R6 shoulders / hips face sideways (rotate about Z)
	local function swingMotor(motor: Motor6D?, angle: number, out: number, sideSign: number)
		if motor == nil then
			return
		end
		if r15 then
			motor.Transform = CFrame.Angles(angle, 0, out * sideSign)
		else
			motor.Transform = CFrame.Angles(0, 0, angle * sideSign)
		end
	end
	swingMotor(m.armL, pose.armL + armSwing, -(pose.armLOut or 0), 1)
	swingMotor(m.armR, pose.armR - armSwing, pose.armROut or 0, -1)
	swingMotor(m.legL, pose.legL - legSwing, 0, 1)
	swingMotor(m.legR, pose.legR + legSwing, 0, -1)
	if m.neck then
		m.neck.Transform = if r15 then CFrame.Angles(-pose.head, 0, 0) else CFrame.Angles(pose.head, 0, 0)
	end
end

------------------------------------------------------------------------------------------------ props

local function buildProp(rig: string, def: any): (Model, { [string]: BasePart })
	local m = Instance.new("Model")
	m.Name = "Prop_" .. rig
	local parts: { [string]: BasePart } = {}
	if rig == "heart" or rig == "heart_half" then
		local half = rig == "heart_half"
		local core = mk(m, "Core", Vector3.new(1.4, 1.6, 1.3), rgb(def.skin), Enum.Material.Neon, Enum.PartType.Ball)
		if half then
			core.Size = Vector3.new(0.9, 1.4, 1.1)
		end
		local vein = mk(m, "Vein", Vector3.new(0.3, 0.8, 0.3), Color3.fromRGB(80, 0, 6), Enum.Material.SmoothPlastic)
		parts.core, parts.vein = core, vein
		local l = Instance.new("PointLight")
		l.Color = rgb(def.shirt)
		l.Range = 14
		l.Brightness = 2.5
		l.Parent = core
		local motes = Instance.new("ParticleEmitter")
		motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		motes.Color = ColorSequence.new(Color3.fromRGB(255, 50, 40))
		motes.LightEmission = 1
		motes.Rate = 10
		motes.Lifetime = NumberRange.new(0.6, 1.2)
		motes.Speed = NumberRange.new(0.5, 1.5)
		motes.Size = NumberSequence.new(0.25, 0)
		motes.SpreadAngle = Vector2.new(180, 180)
		motes.Parent = core
	elseif rig == "screen" then
		parts.core = mk(m, "Screen", Vector3.new(1.6, 1, 0.12), rgb(def.skin), Enum.Material.Glass)
		parts.vein = mk(m, "Glow", Vector3.new(1.4, 0.85, 0.02), rgb(def.shirt), Enum.Material.Neon)
		local l = Instance.new("PointLight")
		l.Color = rgb(def.shirt)
		l.Range = 8
		l.Brightness = 1.5
		l.Parent = parts.vein
	elseif rig == "train" then
		local body = Color3.fromRGB(40, 38, 36)
		parts.core = mk(m, "Engine", Vector3.new(22, 9, 7), body, Enum.Material.Metal)
		parts.cab = mk(m, "Cab", Vector3.new(7, 4, 7.2), Color3.fromRGB(60, 20, 18), Enum.Material.Metal)
		parts.stack = mk(m, "Stack", Vector3.new(3, 2, 2), body, Enum.Material.Metal, Enum.PartType.Cylinder)
		parts.lamp =
			mk(m, "Lamp", Vector3.new(0.4, 1.4, 1.4), rgb(def.shirt), Enum.Material.Neon, Enum.PartType.Cylinder)
		parts.car = mk(m, "Car", Vector3.new(26, 8, 7), Color3.fromRGB(70, 36, 26), Enum.Material.Metal)
		local beam = Instance.new("SpotLight")
		beam.Color = rgb(def.shirt)
		beam.Range = 60
		beam.Angle = 50
		beam.Brightness = 4
		beam.Face = Enum.NormalId.Right
		beam.Parent = parts.lamp
		local smoke = Instance.new("Smoke")
		smoke.Color = Color3.fromRGB(60, 56, 54)
		smoke.Size = 6
		smoke.RiseVelocity = 8
		smoke.Opacity = 0.25
		smoke.Parent = parts.stack
	end
	return m, parts
end

local function placeProp(self: Actor, now: number)
	local walkPos = walkState(self, now)
	local cf = if walkPos then CFrame.new(walkPos) * self.root.Rotation else self.root
	local p = self.parts
	local kind = self.propKind
	if kind == "heart" or kind == "heart_half" then
		-- a double beat every 1.2 s
		local ph = (now % 1.2) / 1.2
		local beat = if ph < 0.1
			then ph / 0.1
			elseif ph < 0.2 then 1 - (ph - 0.1) / 0.1
			elseif ph < 0.3 then (ph - 0.2) / 0.1 * 0.6
			elseif ph < 0.4 then 0.6 - (ph - 0.3) / 0.1 * 0.6
			else 0
		local k = 1 + beat * 0.18
		local size = if kind == "heart" then Vector3.new(1.4, 1.6, 1.3) else Vector3.new(0.9, 1.4, 1.1)
		p.core.Size = size * k
		p.core.CFrame = cf * CFrame.Angles(0, now * 0.4, 0.2)
		p.vein.CFrame = p.core.CFrame * CFrame.new(0.2, 0.5 * k, -0.3)
		local l = p.core:FindFirstChildOfClass("PointLight")
		if l then
			l.Brightness = 1.6 + beat * 3
		end
	elseif kind == "screen" then
		p.core.CFrame = cf
		p.vein.CFrame = cf * CFrame.new(0, 0, -0.07)
		p.vein.Transparency = if math.random() < 0.04 then 0.6 else 0
	elseif kind == "train" then
		p.core.CFrame = cf * CFrame.new(0, 5, 0)
		p.cab.CFrame = cf * CFrame.new(-8, 11.5, 0)
		p.stack.CFrame = cf * CFrame.new(6, 10.5, 0) * CFrame.Angles(0, 0, math.pi / 2)
		p.lamp.CFrame = cf * CFrame.new(11.2, 6, 0)
		p.car.CFrame = cf * CFrame.new(-26, 4.5, 0)
	end
end

------------------------------------------------------------------------------------------------ public

local function update(self: Actor, now: number)
	if self.hidden then
		return
	end
	if self.kind == "avatar" then
		placeAvatar(self, now)
	elseif self.kind == "prop" then
		placeProp(self, now)
	else
		placeRig(self, now)
	end
end

-- rigDef: CutsceneConfig.RIGS entry (or nil for "squad"); squadIndex picks the player for "squad".
function ActorRig.new(rigId: string, rigDef: any, squadIndex: number?, fallback: any): Actor
	local model: Model
	local parts: { [string]: BasePart } = {}
	local motors: { [string]: Motor6D } = {}
	local kind = "rig"
	local scale = 1
	if rigId == "squad" then
		local list = Players:GetPlayers()
		table.sort(list, function(a, b)
			return a.UserId < b.UserId
		end)
		local avatar = cloneAvatar(list[squadIndex or 1])
		if avatar then
			model = avatar
			kind = "avatar"
			for key, names in MOTOR_NAMES do
				for _, n in names do
					local mo = avatar:FindFirstChild(n, true)
					if mo and mo:IsA("Motor6D") then
						motors[key] = mo
						break
					end
				end
			end
		else
			model, parts = buildRig(fallback)
		end
	elseif rigDef and rigDef.prop then
		model, parts = buildProp(rigId, rigDef)
		kind = "prop"
	else
		model, parts = buildRig(rigDef)
		scale = rigDef.scale or 1
	end
	local self: Actor = {
		model = model,
		root = CFrame.new(),
		pose = "idle",
		poseFrom = "idle",
		poseAt = -100,
		walkFrom = nil,
		walkTo = nil,
		walkStart = math.random() * 10,
		walkTime = 1,
		glow = false,
		hidden = false,
		kind = kind,
		parts = parts,
		motors = motors,
		scale = scale,
		propKind = if kind == "prop" then rigId else nil,
		update = update,
	}
	if kind == "rig" and rigDef and rigDef.eyes then
		setGlow(self, rgb(rigDef.eyes))
		self.glow = true
	end
	return self
end

function ActorRig.place(self: Actor, at: Vector3, yawDeg: number)
	self.root = CFrame.new(at) * CFrame.Angles(0, math.rad(-yawDeg), 0)
end

function ActorRig.setPose(self: Actor, pose: string, now: number)
	if POSES[pose] == nil or pose == self.pose then
		return
	end
	self.poseFrom = self.pose
	self.pose = pose
	self.poseAt = now
end

function ActorRig.walk(self: Actor, to: Vector3, time: number, now: number)
	local from = if self.walkFrom and self.walkTo
		then (self.walkFrom :: Vector3):Lerp(
			self.walkTo :: Vector3,
			math.clamp((now - self.walkStart) / self.walkTime, 0, 1)
		)
		else self.root.Position
	self.walkFrom = from
	self.walkTo = to
	self.walkStart = now
	self.walkTime = math.max(time, 0.05)
end

function ActorRig.face(self: Actor, yawDeg: number)
	self.root = CFrame.new(self.root.Position) * CFrame.Angles(0, math.rad(-yawDeg), 0)
end

function ActorRig.glow(self: Actor)
	if self.glow then
		return
	end
	self.glow = true
	if self.kind == "rig" then
		setGlow(self, Color3.fromRGB(255, 40, 30))
	elseif self.kind == "avatar" then
		local head = self.model:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			local l = Instance.new("PointLight")
			l.Color = Color3.fromRGB(255, 40, 30)
			l.Range = 6
			l.Parent = head
		end
	end
end

function ActorRig.setHidden(self: Actor, hidden: boolean)
	self.hidden = hidden
	for _, d in self.model:GetDescendants() do
		if d:IsA("BasePart") then
			local keep = d:GetAttribute("BaseT")
			if keep == nil then
				d:SetAttribute("BaseT", d.Transparency)
				keep = d.Transparency
			end
			d.Transparency = if hidden then 1 else keep :: number
		elseif d:IsA("Light") then
			d.Enabled = not hidden
		elseif d:IsA("ParticleEmitter") or d:IsA("Smoke") or d:IsA("Decal") then
			if d:IsA("Decal") then
				d.Transparency = if hidden then 1 else 0
			else
				(d :: any).Enabled = not hidden
			end
		end
	end
end

-- A small object in the right hand: lantern, flashlight, gun or phone (part-built rigs and avatars).
function ActorRig.giveProp(self: Actor, prop: string)
	local hand: BasePart? = self.parts.handR
	if hand == nil then
		local h = self.model:FindFirstChild("RightHand") or self.model:FindFirstChild("Right Arm")
		hand = if h and h:IsA("BasePart") then h else nil
	end
	if hand == nil then
		return
	end
	local p = Instance.new("Part")
	p.Name = "HandProp"
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Anchored = false
	if prop == "lantern" then
		p.Size = Vector3.new(0.6, 0.9, 0.6)
		p.Color = Color3.fromRGB(255, 190, 100)
		p.Material = Enum.Material.Neon
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 180, 100)
		l.Range = 14
		l.Brightness = 1.6
		l.Parent = p
	elseif prop == "gun" then
		-- D-130: a rifle along the arm (the hand's -Y points where the arm points)
		p.Size = Vector3.new(0.32, 2.4, 0.5)
		p.Color = Color3.fromRGB(34, 34, 38)
		p.Material = Enum.Material.Metal
		local stock = p:Clone()
		stock.Name = "HandPropStock"
		stock.Size = Vector3.new(0.28, 0.9, 0.7)
		stock.Color = Color3.fromRGB(70, 48, 32)
		stock.Material = Enum.Material.Wood
		stock.CFrame = hand.CFrame * CFrame.new(0, 0.5, 0.15)
		local sw = Instance.new("WeldConstraint")
		sw.Part0 = hand
		sw.Part1 = stock
		sw.Parent = stock
		stock.Parent = self.model
		p.CFrame = hand.CFrame * CFrame.new(0, -1, 0)
	else
		p.Size = Vector3.new(0.3, 0.3, 1.2)
		p.Color = Color3.fromRGB(30, 30, 32)
		p.Material = Enum.Material.Metal
	end
	if prop ~= "gun" then
		p.CFrame = hand.CFrame * CFrame.new(0, -0.6, 0)
	end
	local w = Instance.new("WeldConstraint")
	w.Part0 = hand
	w.Part1 = p
	w.Parent = p
	p.Parent = self.model
end

-- D-130: where this actor is now (chest height), and where its gun points from.
function ActorRig.chest(self: Actor): Vector3
	local t = self.parts.torso or self.parts.core or self.model.PrimaryPart
	return if t then t.Position else self.root.Position + Vector3.new(0, 3, 0)
end

function ActorRig.muzzle(self: Actor): CFrame
	local g = self.model:FindFirstChild("HandProp")
	if g and g:IsA("BasePart") then
		return g.CFrame * CFrame.new(0, -1.4, 0)
	end
	return self.root * CFrame.new(1, 4, -3)
end

return ActorRig
