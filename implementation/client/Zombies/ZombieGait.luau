--!strict
-- ZombieGait (client, owner request 2026-12-04 "zombie model with its animation"): turns the stock human R6 walk into a
-- zombie shamble without any animation asset. Each living zombie gets a posture written into its joint C0s (local to this
-- client, never replicated): arms reaching forward at uneven heights, torso hunched, head tilted. The stock walk / run
-- animation (NPCService, Motor6D.Transform) still plays on top, so the raised arms bob and the legs walk. The pose is
-- seeded from ZombieId, so every zombie looks a little different and a pooled model gets a new pose each life.
-- Hit reactions and limps capture the current C0 as their base, so they keep working on top of the pose.
-- Bosses (attribute Boss) are skipped: BossFx animates their arms. All angles [ROBLOX] HYPOTHESIS feel.

local ZombieGait = {}

-- degrees
local ARM_RAISE_MIN, ARM_RAISE_MAX = 55, 95 -- forward reach (0 = hanging, 90 = straight ahead)
local ARM_DROP_CHANCE = 0.25 -- one arm hangs lower (dragged arm)
local ARM_DROP_RAISE = 15
local ARM_SPREAD = 8 -- arms slightly outwards
local HUNCH_MIN, HUNCH_MAX = 8, 18 -- torso forward lean
local HEAD_ROLL = 18 -- head tilt to one side
local HEAD_PITCH = 10 -- head hangs forward a little

-- base (template) C0 per joint, so a pose is always applied to the original value, never on top of an older pose
local baseC0: { [Motor6D]: CFrame } = {}
-- the C0 we last wrote on each zombie's right shoulder (detects a server reset of the joints, e.g. pool reuse)
local expected: { [Motor6D]: CFrame } = {} -- strong tables: weak Instance keys can be emptied by Roblox while the joint lives

-- Rotation about the parent part's axes, around the joint point (keeps the joint where it is).
local function rotateInParent(c0: CFrame, rx: number, ry: number, rz: number): CFrame
	return CFrame.new(c0.Position) * CFrame.Angles(rx, ry, rz) * c0.Rotation
end

local function motor(parent: Instance?, name: string): Motor6D?
	local m = parent and parent:FindFirstChild(name)
	return if m and m:IsA("Motor6D") then m else nil
end

local function base(m: Motor6D): CFrame
	local b = baseC0[m]
	if b == nil then
		b = m.C0
		baseC0[m] = b
	end
	return b
end

-- Applies (or re-applies, for a new life) the posture. Safe to call often.
function ZombieGait.apply(model: Model)
	if model:GetAttribute("Boss") == true then
		return
	end
	local torso = model:FindFirstChild("Torso")
	local root = model:FindFirstChild("HumanoidRootPart")
	if torso == nil or root == nil then
		return -- R15 or still streaming: nothing to do
	end
	if model:GetAttribute("Human") == true then
		-- D-139: a person holding a gun: both arms level, back straight
		for side, sign in { Right = 1, Left = -1 } do
			local m = motor(torso, side .. " Shoulder")
			if m then
				m.C0 = rotateInParent(base(m), math.rad(88), 0, math.rad(if sign > 0 then -4 else 24))
				if sign > 0 then
					expected[m] = m.C0
				end
			end
		end
		return
	end
	local id = model:GetAttribute("ZombieId")
	local rng = Random.new(if type(id) == "number" then id * 7919 else 1)

	local rightRaise = rng:NextNumber(ARM_RAISE_MIN, ARM_RAISE_MAX)
	local leftRaise = rng:NextNumber(ARM_RAISE_MIN, ARM_RAISE_MAX)
	if rng:NextNumber() < ARM_DROP_CHANCE then
		if rng:NextNumber() < 0.5 then
			rightRaise = ARM_DROP_RAISE
		else
			leftRaise = ARM_DROP_RAISE
		end
	end
	local rs = motor(torso, "Right Shoulder")
	if rs then
		rs.C0 = rotateInParent(base(rs), math.rad(rightRaise), 0, math.rad(ARM_SPREAD))
		expected[rs] = rs.C0
	end
	local ls = motor(torso, "Left Shoulder")
	if ls then
		ls.C0 = rotateInParent(base(ls), math.rad(leftRaise), 0, math.rad(-ARM_SPREAD))
	end
	local rj = motor(root, "RootJoint")
	if rj then
		rj.C0 = rotateInParent(base(rj), math.rad(-rng:NextNumber(HUNCH_MIN, HUNCH_MAX)), 0, 0)
	end
	local neck = motor(torso, "Neck")
	if neck then
		local roll = math.rad(rng:NextNumber(-HEAD_ROLL, HEAD_ROLL))
		neck.C0 = rotateInParent(base(neck), math.rad(-HEAD_PITCH), 0, roll)
	end
end

-- D-138: a zombie without legs. Each arm reaches out, digs in and drags the body after it, in turns; the body rolls
-- with the pull and the head is held up at you. Absolute joint values (the same base the server wrote in
-- NPCService.makeCrawler), so nothing is ever added on top of an old pose. Faster when it moves faster.
local crawlPhase: { [Model]: number } = {}
local RunService = game:GetService("RunService")
local function crawl(model: Model, dt: number)
	local torso = model:FindFirstChild("Torso")
	local root = model:FindFirstChild("HumanoidRootPart")
	local rj, neck = motor(root, "RootJoint"), motor(torso, "Neck")
	if rj == nil or root == nil or not root:IsA("BasePart") then
		return
	end
	local speed = math.min(root.AssemblyLinearVelocity.Magnitude, 14)
	local t = (crawlPhase[model] or math.random() * 6) + dt * (0.6 + speed * 0.75)
	crawlPhase[model] = t
	local pull = math.sin(t)
	rj.C0 = CFrame.new(pull * 0.12, -0.95 + math.abs(pull) * 0.12, -0.5)
		* CFrame.Angles(math.rad(-72), math.rad(pull * 10), math.rad(pull * 7))
		* rj.C1.Rotation
	for side, sign in { Right = 1, Left = -1 } do
		local shoulder = motor(torso, side .. " Shoulder")
		if shoulder then
			local reach = 0.5 + 0.5 * sign * math.cos(t) -- 1 = stretched out ahead, 0 = pulled back to the chest
			shoulder.C0 = CFrame.new(shoulder.C0.Position)
				* CFrame.Angles(math.rad(105 + 65 * reach), 0, math.rad(sign * (20 - 14 * reach)))
				* CFrame.Angles(0, math.rad(90 * sign), 0)
		end
	end
	if neck then
		neck.C0 = rotateInParent(base(neck), math.rad(48), math.rad(pull * 8), 0)
	end
end

local crawlers: { [Model]: boolean } = {}
RunService.PreRender:Connect(function(dt: number)
	for m in crawlers do
		if m.Parent == nil or m:GetAttribute("Crawler") ~= true or m:GetAttribute("Dead") == true then
			crawlers[m] = nil
			crawlPhase[m] = nil
		else
			crawl(m, dt)
		end
	end
end)

-- Re-applies the pose if the joints were reset since we posed them (the server writes template joint values when it
-- spawns / reuses a zombie, which replicates over our local pose). Cheap: one CFrame compare per zombie.
function ZombieGait.ensure(model: Model)
	if model:GetAttribute("Crawler") == true then
		if model:GetAttribute("Dead") ~= true then
			crawlers[model] = true
		end
		return
	end
	local torso = model:FindFirstChild("Torso")
	local rs = motor(torso, "Right Shoulder")
	if rs == nil or model:GetAttribute("Boss") == true then
		return
	end
	if expected[rs] ~= rs.C0 then
		-- the server wrote fresh joint values (maybe a resized special zombie): they are the new base
		local root = model:FindFirstChild("HumanoidRootPart")
		for _, m in { rs, motor(torso, "Left Shoulder"), motor(root, "RootJoint"), motor(torso, "Neck") } do
			if m then
				baseC0[m] = m.C0
			end
		end
		ZombieGait.apply(model)
	end
end

-- Drops the stored joint values (model removed). Keeps the strong tables from growing.
function ZombieGait.forget(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			baseC0[d] = nil
			expected[d] = nil
		end
	end
end

return ZombieGait
